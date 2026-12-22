# -*- coding: utf-8 -*-
"""El paisaje, vigilado: cada FORMATO vive en UN sitio (su nombrador, su
lanzador) y no se compone a mano en otro (CLAUDE.md, "un solo nombrador" y
"buscar por formato, no por nombre de funcion").

Por que existe (David, 6-oct-2026): los revisores miran el DIFF, y las cinco
llamadas a paclient que test-connection, get-sdk y add-profile construian a
mano entraron en releases distintas, cada una sola y correcta: ninguna
revision las vio juntas, y vivieron muchas versiones. "Lo que nos falto fue
un revisor inicial del codigo previo al revisor": esta bateria es ese
revisor, y su primera pasada fue la auditoria. Corre en cada run_all: una
copia nueva cae el dia que entra.

Recorre las fuentes del grupo (src/, sin UnitTests: una prueba del nombrador
calcula lo esperado POR SU CUENTA, a proposito) sin comentarios, y para cada
regla busca su formato FUERA de su casa (fichero y funcion). Cada regla lleva
su MUTANTE dentro: una copia plantada en un fragmento de Pascal que el
mismo buscador tiene que cazar (si no la caza, la regla no mide nada).

Deuda declarada (listas negras): ShellArgDenied (metacaracteres) y BorradoDenegado (lugares
protegidos tras su lista blanca de desechables). HazardScan dejo de serlo en la 1.21.2: la puerta
del build es una LISTA BLANCA de elementos (ElementoNoAdmitido) y DANGER_TASKS queda de segunda
barrera y para nombrar el porque de una tarea conocida.
La config local/worktree de Git y los hosts de todos sus remotos son listas blancas.

Uso:  python tests/test_paisaje.py
"""
import hashlib, os, re, glob
import mcp_cliente as mc
from mcp_cliente import check

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, 'src')
# UnitTests y Pruebas (la bateria manual de src/Render): una prueba calcula lo
# esperado POR SU CUENTA, y la de los renderizadores compone su orden a mano
FUERA = ('__delphi-patch', '__history', '__recovery', 'Compiled', 'UnitTests', 'Pruebas')
# CreateProcess\w*: tambien los lanzadores con nombre propio (CreateProcessConHandles,
# CreateProcessEnContenedor), que desde la 1.11.3 la regla no veia (revisor de
# baterias, 18-oct-2026: cuatro llamadas sin casa)
LANZA = r'\b(?:RunCaptured(?:In|EnContenedor)?|RunDetached|CreateProcess\w*|ShellExecute\w*)\s*\('


def textos_y_mas():
    """Los textos de Lsp.Texts que son el "y N mas" de una lista con tope (llevan 'and %d more'): la familia
    la dice el catalogo, no una lista de esta bateria (K3 del paisaje de la 1.32.0)."""
    texto = open(os.path.join(SRC, 'Server', 'Lsp.Texts.pas'), encoding='utf-8-sig', errors='replace').read()
    return sorted({m.group(1) for m in
                   re.finditer(r"(?m)^\s+(S[A-Z]_\w+)\s*=((?:\s*'(?:[^']|'')*'\s*\+?)+)\s*;", texto)
                   if 'and %d more' in m.group(2)})


Y_MAS = textos_y_mas()

# (nombre, formato, casas: [(fichero, funcion o '*' = todo el fichero)], por que)
REGLAS = [
    # seccion 6 de la 1.25, revisor del paisaje del 31-oct: formatos que estaban a mano en dos o mas sitios
    ('un fichero que nace acabado en salto a mano', r"\.EndsWith\(\s*(?:CRLF|#10|#13#10)\s*\)",
     [('Lsp.Lineas.pas', 'TieneSaltoFinal'),
      # otra pregunta: anadir a una nota del vault, no nacer
      ('Mcp.Tools.Vault.pas', 'TVaultAppendTool.ExecuteWithParams')],
     'TextoQueNace (Lsp.Lineas, V215): delphi_create y el create de un changeset'),
    # ...y el texto del catalogo puesto a mano tras un "si esta vacio" (cuatro sitios, dos de ellos nuevos en el cierre
    # de la 1.26 con DijoOtraVersion: revisor del paisaje del cierre)
    ('una lista vacia dicha a mano', r"'\(none\)'|MsgText\(\s*SF_NINGUNO\s*\)", [], 'ONinguno (Lsp.Texts)'),
    # revisores del paisaje de la 1.30: once fechas para el agente con el separador de hora (y de fecha) de la
    # region, y un DateTimeToStr con su orden; el nodo escribia "scale 1,25" en un Fedora en espanol
    ('una fecha con los separadores de la region',
     r"\bFormatDateTime\(\s*'[^']*[:/]|\b(?:DateTimeToStr|DateToStr|TimeToStr)\(",
     [('Mcp.Tools.Db.pas', 'ValorDeCampo'),  # los cita entre comillas: "hh":"nn"
      ('MCPServer.Logger.pas', 'TLogger.DoWriteLog')],  # vendor: el suyo, con TFormatSettings.Invariant
     'FechaParaAgente (Lsp.Texts, 1.30): separadores fijos'),
    ('un numero con la coma de la region', r"\bFormatFloat\(\s*'[^']*'\s*,\s*[^,()]+\)", [],
     'FormatFloat con TFormatSettings.Invariant; en el nodo, NumeroEnTexto (Mld.Textos, 1.30)'),
    # un contenedor creado y borrado a mano: el principio y el final de una corrida en un contenedor son AbreEtapa y
    # CierraEtapa (C13 del cierre de la 1.26); ninguna regla miraba el par y el siguiente lo copiaria (revisor del
    # paisaje del cierre)
    # (DaSusClasesAlContenedor pregunta DENTRO de la caja de paquetes: sin carpeta de etapa que abrir ni recuperar)
    ('un contenedor creado o borrado a mano', r"\b(?:CreaContenedor|BorraContenedor)\s*\(",
     [('Lsp.Sandbox.pas', '*'), ('Lsp.FormRender.pas', 'DaSusClasesAlContenedor')],
     'AbreEtapa / CierraEtapa (Lsp.Sandbox): el principio y el final de una corrida en un contenedor'),
    # revisor del paisaje de la 1.25: a mano en once sitios, y a dos se les olvido la columna
    ('una posicion escrita a mano', r"AddPair\(\s*'line0'\s*,\s*TJSONNumber", [('Lsp.Listas.pas', 'PonPosicion')],
     'PonPosicion (Lsp.Listas): line, line0 y character0 de una respuesta'),
    ('lo que ya estaba, comparado a mano', r"\bEstaban\s*:=|\bEstaban\.Add", [('Lsp.Styles.pas', 'TLoQueTraeLaEdicion.Filtra')],
     'TLoQueTraeLaEdicion.Filtra (Lsp.Styles): de una nota tras una edicion, solo lo que ella trae'),
    ('los comandos de consulta de git, en otra lista', r"\['status',\s*'diff',\s*'log'", [('Lsp.Args.pas', 'ConsultasDeGit'),
      # otra pregunta: todos los comandos que existen, los que escriben tambien
      ('Mcp.Tools.Git.pas', 'TDelphiGitTool.ExecuteWithParams')],
     'ConsultasDeGit (Lsp.Args): los que anuncia tools/list y los que deja pasar la puerta'),
    ('una linea de respuesta a mano', r"IfThen\(\s*\w+\s*<>\s*''\s*,\s*#10\s*(?:,\s*''\s*)?\)", [],
     'AnadeLinea y AnadeLineaDeRuta (Lsp.Texts, V220)'),
    ('los alias de siempre copiados', r"WinTypes=|Generics\.Collections=", [],
     'los dice el UnitAliases de CodeGear.Common.Targets (AliasDelProyecto, V160i)'),
    ('los numeros del SDK de Android a mano', r"SdkVersion=\d", [('Lsp.BuildRunner.pas', 'SdkDeAndroidDelIde')],
     'los dice el paquete de Android del IDE (SdkDeAndroidDelIde, V220)'),
    ('una unit vacia compuesta a mano', r"'unit %s;'#",
     [('Lsp.Lineas.pas', 'EsqueletoDeUnit')], 'EsqueletoDeUnit (Lsp.Lineas, P9)'),
    ('la carpeta bin del IDE a mano', r"(?:\+\s*|,\s*)'\\?bin(?:\\[^']*)?'",
     [('Lsp.Rutas.pas', 'BinDelIde'),
      # el ayudante del render no compila Lsp.Rutas; el bin del apk es otra carpeta
      ('FormRender.Fmx.pas', 'AplicaEstilo'), ('Lsp.Dproj.pas', 'PaqueteDeAndroid')],
     'BinDelIde (Lsp.Rutas, P25)'),
    ('donde vive la libc de un sysroot a mano', r"lib\\x86_64-linux-gnu|'libc\.so\.6'",
     # (las carpetas de biblioteca del .sdk iban escritas en GetSdk: desde E1 de la 1.29 las
     # dice el Linux64.defaultsdkpaths del IDE, BibliotecasDelSdk)
     [('Lsp.Discovery.pas', '*'), ('Mcp.Tools.PAServer.pas', 'VersionDeGlibc')],
     'CarpetasDeLibc y SysrootMezclado (Lsp.Discovery, P8)'),
    ('LocalSystem por el nombre de la cuenta', r"'\\?SYSTEM'|(?i:systemprofile)",
     [], 'SidDeEstaCuenta = SID_DE_LOCALSYSTEM (Lsp.Sandbox, P11): el juez es el SID'),
    ('una lista de units de quien llama cortada a mano', r"\.Split\(\s*\[\s*';'\s*,\s*','",
     [('Lsp.ClausulaUses.pas', 'NombresDeUnidades')],
     'NombresDeUnidades (Lsp.ClausulaUses, P13)'),
    ('el prefijo de la configuracion a mano', r"'DELPHI_MCP_'",
     [('Lsp.Sandbox.pas', 'VariableQueVeElBuild')],
     'VariableQueVeElBuild y EntornoSinConfiguracion (Lsp.Sandbox, P5): lo que msbuild ve del entorno'),
    ('los comandos de adb con dispositivo en otra lista', r"'install'\s*,\s*'run'\s*,\s*'stop'", [],
     'ADB_CAMPOS (Lsp.JuecesDeArgumentos, P6): la tabla de la tool y de la puerta'),
    ('una linea del pintado del ayudante a mano',
     r"\bResponde\(\s*FR_(?:ROOT|PACKAGES|RECT|SIZE|MS|COMPONENTS|NONVISUALS|FIDELITY|CAPTURE|BOX|PHASE)\b",
     [('FormRender.Comun.pas', 'RespondeRaiz'), ('FormRender.Comun.pas', 'RespondePaquetes'),
      ('FormRender.Comun.pas', 'RespondeRect'), ('FormRender.Comun.pas', 'RespondeTamano'),
      ('FormRender.Comun.pas', 'RespondeMs'), ('FormRender.Comun.pas', 'RespondeLoCargado'),
      ('FormRender.Comun.pas', 'RespondeElPintado'),
      # la caja de un control (BOX=) y la fase en la que esta el ayudante (PHASE=), que la regla no veia (C11 del
      # cierre de la 1.26): sus escritores
      ('FormRender.Comun.pas', 'RespondeCaja'), ('FormRender.Comun.pas', 'CargaPaquetesDelIde')],
     'RespondeRaiz, RespondePaquetes, RespondeRect, RespondeTamano, RespondeMs, RespondeLoCargado, '
     'RespondeElPintado y RespondeCaja (FormRender.Comun, P7), y las fases en CargaPaquetesDelIde'),
    ('una medida del ayudante a mano', r"%d,%d,%d,%d",
     # (MedidasEnTexto ya no la escribe a mano: las une por FR_LISTA_SEP, el separador del protocolo; WHEN
     # SEEN de F1 de la 1.29) lo que se le contesta al agente, no el protocolo del ayudante
     # (y la region de una captura recortada de desktop y adb, la inversa de ParseRegion: la escribia a mano
     # AnotaRecorte (1.30); desde la 1.33 la escribe RegionComoTexto, su UN nombrador, para la anotacion de un
     # recorte y para CAPT-018 - la misma deuda declarada, en un sitio; el servidor no compila FormRender.Comun)
     [('Mcp.Tools.Designer.pas', 'PreviewDeForm'), ('Lsp.InlineImages.pas', 'RegionComoTexto')],
     'MedidasEnTexto (FormRender.Comun), y su inversa LeeCuatroEnteros (Lsp.FormRender)'),
    # V60 de la 1.25: la identidad y la version de una peticion moderna las lee UNO, el de
    # los dos transportes; un segundo lector es una segunda puerta a quien eres
    ('el _meta del protocolo moderno leido a mano', r'\bMETA_MCP_(?:VERSION|CLIENTE|CAPACIDADES)\b',
     [('MCPServer.Types.pas', '*'), ('MCPServer.JsonRpcProcessor.pas', 'LeeModerna'),
      ('MCPServer.JsonRpcProcessor.pas', 'ProcessRequest')],
     'UN lector del _meta de 2026-07-28 (TMCPJsonRpcProcessor.LeeModerna), para HTTP y stdio'),
    ('la identidad propia compuesta a mano', r'\bSESION_SIN_NOMBRE\s*\+',
     [('Lsp.Identidad.pas', 'IdentidadPropia')],
     'quien no da un nombre que valga tiene la suya, nunca la del operador (V111, V159, V60): una casa'),
    ('lanzar paclient', LANZA + r'.*(?i:pa_?client|\bA?Pc\b)',
     [('Lsp.RemoteRun.pas', 'Paclient')],
     'UN helper para todo lo que habla con un PAServer (1.16.0: cinco a mano)'),
    ('lanzar un programa', LANZA,
     # (RunCapturedIn no es casa: delega en RunCore y no lanza nada por su cuenta)
     [('Lsp.BuildRunner.pas', 'RunCaptured'),
      ('Lsp.BuildRunner.pas', 'RunMsBuild'), ('Lsp.BuildRunner.pas', 'RunDetached'),
      ('Lsp.ProcessLaunch.pas', '*'), ('Lsp.RemoteRun.pas', 'Paclient'),
      # brcc32 del build de estilos, DENTRO del AppContainer (2al de la 1.18.2):
      # el lanzado se movio aqui desde BuildStyles (antes compilaba el .rc directo)
      ('Mcp.Tools.Styles.pas', 'CompilaRcEnContenedor'),
      ('Lsp.TestRunner.pas', 'CorreEnContenedor'), ('Mcp.Tools.Adb.pas', 'RunAdb'),
      ('Mcp.Tools.Git.pas', 'GitCorre'),
      # un ayudante de la caja en su contenedor (los renderizadores, su pregunta de
      # las clases COM y el conversor de estilos): eran tres a mano, R5 de la 1.27
      ('Lsp.FormRender.pas', 'CorreAyudante'),
      # ...y el que sigue vivo entre peticiones (el juez vivo, P3 de la 1.32.0): tuberias en
      # los dos sentidos, en su contenedor y su Job, con el entorno de un hijo
      ('Lsp.BuildRunner.pas', 'TProcesoVivo.Create'),
      # los que la regla no veia hasta el 18-oct-2026: el nucleo de RunCaptured*
      # (con y sin contenedor), el lanzador del AppContainer, el del motor LSP
      # (DelphiLSP.exe) y el ayudante de remote-run que arranca lo pedido
      ('Lsp.BuildRunner.pas', 'RunCore'), ('Lsp.Sandbox.pas', 'CreateProcessEnContenedor'),
      ('Lsp.Transport.Process.pas', 'TLspProcessTransport.Start'), ('McpRunJob.dpr', 'Arrancar'),
      # reg.exe export: la copia de una clave del IDE antes de tocarla (V10 de la 1.23)
      ('Lsp.RegistroDelIde.pas', 'ExportaClaveDelIde')],
     'cada programa externo se lanza desde UN sitio conocido; uno nuevo se revisa aqui'),
    # (y la orden con el conversor de la caja, que va a su contenedor: 1.26, forma 6)
    ('lanzar el conversor de estilos', '(?:' + LANZA + r""".*ComillasSinEscape\(A?Exe\))|ComillasSinEscape\([^;]*StyleConverterExe""",
     [('Lsp.Styles.pas', 'CorreStyleConvert')],
     'CorreStyleConvert (1.16.0: defaults y tobin componian la orden a mano; 1.26: corre en su contenedor)'),
    # forma 20 de la 1.26: <raiz>\lib\<plat>\release a mano en los ajustes del motor y el mapa de
    # paquetes; msbuild y el Library Path del IDE dicen $(BDSLIB), que el operador puede redefinir
    ('la carpeta de la biblioteca del IDE a mano', r"'\\lib\\'\s*\+|lib\\Win(?:32|64)\\release|\\release'",
     [('Lsp.Discovery.pas', 'LibDelIde')],
     'LibDelIde (Lsp.Discovery): $(BDSLIB)\\<plat>\\release por la tabla de macros del IDE'),
    ('nombre de un .profile', r"\+\s*'\.profile'",
     [('Lsp.Discovery.pas', 'RutaDePerfil')], 'RutaDePerfil, y NombreDePerfil su inversa (1.16.0)'),
    ('listar los perfiles a mano', r"(?:GetFiles|FicherosDePerfilesDelIde)\s*\([^)]*'\*\.profile'",
     [('Lsp.Discovery.pas', 'PerfilesDelIde')],
     'PerfilesDelIde: LA lista de perfiles del IDE, y PerfilDelIde elige de ella (2an de la 1.18.2: '
     'cuatro listados a mano en set-profile, profiles, add-profile y reseat; el build pasaba a msbuild '
     'el perfil del .dproj sin juez)'),
    ('listar los SDK a mano', r"(?:GetFiles|FicherosDePerfilesDelIde)\s*\([^)]*'\*\.sdk'",
     [('Lsp.Discovery.pas', 'SdksDelIde')],
     'SdksDelIde: LA lista de los .sdk del IDE (punto 4 de la 1.18.2: seis GetFiles a mano en el '
     'build, adb, profiles, seat-sdk, HasProfileFor y los sysroots de la puerta; HasProfileFor '
     'buscaba el nombre de la plataforma en todo el texto en vez de su Profile_platform)'),
    ('listar la carpeta de perfiles del IDE a mano', r"GetFiles\s*\(\s*IdeProfilesDir\s*\(",
     [('Lsp.Discovery.pas', 'FicherosDePerfilesDelIde')],
     'FicherosDePerfilesDelIde: LA lista de esa carpeta, por mascara (PerfilesDelIde y SdksDelIde eran '
     'el mismo cuerpo dos veces: W2 del 16-oct, V34 de la 1.23)'),
    ('leer un designer binario a mano', r"(?<!function )DesignerFileToText\s*\(",
     [('Lsp.Puertas.pas', 'TextoDeDesigner')],
     'TextoDeDesigner: EL texto de un designer, binario o de texto, por la puerta de leer (W4 del '
     'revisor de cierre de la 1.18.2: cinco sitios lo hacian a mano y el juicio de lo escrito leia un '
     'binario como texto y no juzgaba nada)'),
    ('la nota de codificacion de un form a mano', r"(?<!function )\b(?:NotaDeFormAncho|NotaDeUtf8SinBomDe)\s*\(",
     [('Lsp.JuicioDeForms.pas', 'NotaDeCodificacionDeForm')],
     'NotaDeCodificacionDeForm: LA nota de codificacion de un form (ancho, DSGN-121, o UTF-8 sin BOM, '
     'READ-009) para lint, los escritores del disenador, preview y el lint de delphi_edit/tanda/changeset '
     '(W9 del revisor de cierre de la 1.18.2: tres emisores, dos sin READ-009)'),
    ('listar una carpeta sin saber si se dejo', r"TDirectory\.GetFileSystemEntries\s*\(",
     [('Mld.Sesion.pas', 'PrimerSocketPropio')],
     'EntradasDeCarpeta (desde la 1.35, la proyeccion de EntradasConDatos, que pregunta a Windows sin la RTL: '
     'P2 de los revisores): la RTL da por VACIA una carpeta que Windows no deja listar (FindFirst falla y '
     'WalkThroughDirectory no dice nada): la puerta de los metadatos la pasaba, la copia la copiaba vacia '
     'contestando COPIED y la purga borraba a medias (2g de la 1.18.x). El nodo de Linux, aparte: alli no '
     'hay FindFirstFile y su uso tolera el vacio (el otro, el diagnostico de los ojos, se fue el 5-nov-2026: la '
     'autorizacion de X la dice el juez de la sesion, Mld.Sesion)'),
    ('listar ficheros o carpetas sin saber si se dejo', r"TDirectory\.(?:GetFiles|GetDirectories)\s*\(",
     [(u, '*') for u in ('Lsp.BuildRunner.pas', 'Lsp.Casa.pas', 'Lsp.DesignerMetaGen.pas',
                         'Lsp.Discovery.pas', 'Lsp.Guard.pas', 'Lsp.LogSink.pas', 'Lsp.Mudanzas.pas',
                         'Lsp.PackageMap.pas',
                         'Lsp.Session.pas', 'Lsp.Styles.pas',
                         'Mcp.Tools.Messages.pas', 'Mcp.Tools.PAServer.pas',
                         'Mcp.Tools.Report.pas', 'Mcp.Tools.Styles.pas', 'Mcp.Tools.Vault.pas',
                         'Mcp.Tools.Workspace.pas', 'Mcp.Vault.Seed.pas', 'Mld.Sesion.pas',
                         'FormRender.Comun.pas')],
     'GetFiles y GetDirectories pasan por el MISMO WalkThroughDirectory que GetFileSystemEntries (VACIO si '
     'Windows no deja listar): unos 50 sitios en 24 unidades el 14-oct-2026, todos detras del recorrido '
     'cerrado de la puerta o fuera de la jaula (B2 del cierre de la 1.19.0, medido por el revisor). La lista '
     'SOLO ENCOGE: un sitio nuevo lista por EntradasDeCarpeta o recorre con el guard (RecorreSinEnlaces, '
     'WalkFiles)'),
    ('nombre de un .sdk', r"\+\s*'\.sdk'",
     [('Lsp.Discovery.pas', 'NombreDeSdk')],
     'NombreDeSdk (fichero, clave del IDE, SDKName, sysroot: el mismo nombre; 1.16.0: 16 a mano)'),
    ('un campo de conexion de un perfil',
     r"TagValue\s*\(.*'Profile_(?:host|port|platform|password)'",
     [('Lsp.Discovery.pas', 'CamposDePerfil')],
     'CamposDePerfil: UN lector del host, el puerto, la plataforma y la contrasena de un perfil '
     '(2.4 de la 1.18.0: doce a mano en tres unidades)'),
    ('.sdk leido a mano', r"EndsWith\('\.sdk'\)",
     [('Lsp.Discovery.pas', 'NombreDeSdk'), ('Lsp.Discovery.pas', 'NombreSinSdk')],
     'NombreSinSdk es la inversa; "es un .sdk" se pregunta al nombrador'),
    # sin la comilla de cierre: 'Default_Linux64' entero (el ESCRITOR de get-sdk) no lo cazaba la forma
    # con la comilla pegada, y se quedo fuera del nombrador (Fable, revision de la 1.22.2)
    # (el mismo nombre de valor es el del perfil por defecto en RemoteProfiles: 24-oct-2026)
    ('el SDK por defecto del IDE a mano', r"^(?!\s*PREFIJO_POR_DEFECTO\s*=).*'Default_",
     [],
     'ValorPorDefectoDePlataforma y PlataformaDeValorPorDefecto (Lsp.Discovery, 1.22.2): el nombre del '
     'valor de lo que el IDE tiene por defecto para una plataforma (PlatformSDKs, RemoteProfiles) se '
     'componia en el build y se leia con otro StartsWith en paserver (P7 de Opus 5.5)'),
    # las subclaves de una clave del registro: la del IDE por SU lector; la enumeracion de las versiones
    # (una vista de cada colmena) y los contenedores de delphi_test (otra clave, no del IDE), aparte
    ('las subclaves de una clave a mano', r'\.GetKeyNames\s*\(',
     [('Lsp.Discovery.pas', 'IdeSubclaves'), ('Lsp.Discovery.pas', 'CollectRoot'),
      ('Lsp.Sandbox.pas', 'PurgaContenedoresHuerfanos')],
     'IdeSubclaves (Lsp.Discovery, 1.22.2): las plataformas de la biblioteca, los SDK asentados y los '
     'perfiles remotos se leian a mano en cuatro sitios de dos unidades (Fable)'),
    # la lista de raices de una negativa: LA de GUARD-002 y WS-022 (RaicesDisponibles: las que se alcanzan,
    # las de solo lectura marcadas). GUARD-021 y GUARD-039 la componian con un Join de todas las de
    # escritura (Fable, revision de la 1.22.2)
    ('la lista de raices de una negativa a mano', r'MsgFmt\s*\(.*\bJoin\s*\([^)]*Roots',
     [],
     'RaicesDisponibles (Lsp.Guard): un mensaje nombra las raices por ella'),
    # el comodin de una lista blanca del operador: '*', 'all' o '0.0.0.0', UNO para las cuatro listas
    # (RemoteHosts y RemoteRunProjects lo admitian, cada una el suyo; GitRemotes y AdbAllowedDevices no)
    ('el comodin de una lista blanca a mano', r"'0\.0\.0\.0'|SameText\([^)]*'all'\)",
     [('Lsp.Settings.pas', 'EsComodinDeLista')],
     'EsComodinDeLista (Lsp.Settings, 1.22.2; censo de Fable R18, David: "comodin para todas")'),
    ('el manifiesto de despliegue a mano', r"'\.deployproj'",
     [('Lsp.Extensiones.pas', '*')],
     'EXT_MANIFIESTO, EsManifiesto y ManifiestoDe (Lsp.Extensiones, 1.22.2): tres compositores y tres '
     'reconocedores lo escribian a mano en el build, la mudanza y config'),
    # tambien con la barra delante ('\__delphi-temp\', la forma de los saltos de Lsp.References): esa no la
    # veia y una tercera copia asi entraba sin que nadie la viera (P10 de la revision de Opus 5.5). Sin
    # excepciones desde la forma 9 de la 1.26: los saltos de Lsp.References componen con los nombradores
    ('__delphi-temp', r"'\\?__delphi-temp",
     [('Lsp.Casa.pas', 'TempFolderName')], 'la casa del servidor tiene UN nombrador'),
    # las copias muertas del IDE por su nombre: tres formas a mano en la puerta de escribir, la segunda
    # barrera de delphi_edit y el buscador de fuentes (A10 de la 1.23); los nombres viven en Lsp.Guard
    ('las copias muertas del IDE por su nombre',
     r"^(?!\s*CARPETA_(?:HISTORIA|RECUPERACION)_DEL_IDE\s*=).*'\\?__(?:history|recovery)", [],
     'EnCopiaDelIde y CARPETA_HISTORIA_DEL_IDE / CARPETA_RECUPERACION_DEL_IDE (Lsp.Guard)'),
    # las barras de una ruta cambiadas a mano: ExtractFileDir, StartsWith('\\') y una clave solo ven la
    # '\', y cada sitio decidia por su cuenta si normalizar (A40 de la 1.23, medido: 'C:/x/__history/U.pas'
    # no era una copia del IDE ni '//h/s/x' un UNC; eran 42 sitios a mano). Partir por las dos barras
    # (Split(['\', '/'])) no es esto
    ('las barras de una ruta cambiadas a mano',
     r"Replace\(\s*'/'\s*,\s*(?:'\\'|PathDelim)\s*\)|Replace\(\s*(?:'\\'|PathDelim)\s*,\s*'/'\s*\)",
     [('Lsp.NetDrives.pas', 'ConBarrasDeWindows'), ('Lsp.NetDrives.pas', 'ConBarrasNormales')],
     'ConBarrasDeWindows / ConBarrasNormales (Lsp.NetDrives, A40 de la 1.23)'),
    # una subida por carpetas a mano: su marca es la parada en la raiz ("el padre es el mismo"), que cada
    # bucle escribia a su modo - once, con tres topes distintos para la misma busqueda y ExtractFileDir en
    # unos (que de \\host\recurso sube a \\host) y GetDirectoryName en otros (A11 de la 1.23)
    ('una subida por carpetas a mano',
     r"SameText\(\s*(?:Padre|Parent)\s*,|GetDirectoryName\((\w+)\)\s*(?:<>|=)\s*\1\b|"
     r"\b(\w+)\s*(?:<>|=)\s*(?:TPath\.GetDirectoryName|ExtractFileDir)\(\s*\2\s*\)|"
     r"ExtractFileDir\((\w+)\)\s*(?:<>|=)\s*\3\b",
     [('Lsp.Rutas.pas', 'Ancestros')],
     'Ancestros y NIVELES_DE_SUBIDA (Lsp.Rutas, A11 de la 1.23): la subida es una y cada uno para donde '
     'su juez diga'),
    # el marco de un designer por su extension: un .dfm de un modulo de datos de FMX (su CLASSGROUP) es FMX, y
    # layout lo media con la VCL (A13 de la 1.23)
    ('el marco de un designer por su extension', r"(?:EndsWith|SameText|MatchText|MatchStr)\([^;]*'\.(?:dfm|fmx)'",
     # (el filtro de ficheros del lint de estilos fue casa hasta C5 del cierre de la 1.26: TieneExtension)
     [('Lsp.DesignerForma.pas', 'EsDesignerFmx'), ('Lsp.DesignerForma.pas', 'EsDesignerVcl')],
     'EsDesignerFmx / EsDesignerVcl (Lsp.DesignerForma, A13 de la 1.23)'),
    # la negativa de un nombre que no es una plataforma: cinco textos y cinco codigos para el mismo hecho
    # (delphi_config cuatro, la puerta del build uno; A14 de la 1.23)
    ('la negativa de una plataforma compuesta a mano',
     r"^(?!\s*SR_PLATAFORMA_NO_VALIDA_FMT\s*=).*SR_PLATAFORMA_NO_VALIDA_FMT",
     [('Lsp.Dproj.pas', 'NegativaDePlataforma')],
     'NegativaDePlataforma (Lsp.Dproj, A14 de la 1.23)'),
    # una linea comparada con un ancla a mano: eran cinco comparaciones con tres reglas (el ancla de
    # una linea de Pascal contaba el final exacto, la de texto y los bloques lo recortaban: la misma
    # linea casaba en un bloque y sola no; A15 de la 1.23)
    ('una linea comparada con un ancla a mano',
     r"(?i)(?:\.Trim|\bTrim\([^()]*\))\s*(?:<>|=)\s*(?:Trim\(\s*)?\w*(?:Old|Ancla|Anchor)\w*",
     [('Lsp.Patch.pas', 'LineaEsLaDelAncla')],
     'LineaEsLaDelAncla (Lsp.Patch, A15 de la 1.23): los blancos de los dos extremos no cuentan'),
    # la negativa de un ancla repetida, o de un atline que no es ninguna: delphi_textedit decia lo mismo
    # con otros dos codigos (TEXT-009 y TEXT-002; A15 de la 1.23)
    ('la negativa de un ancla repetida compuesta a mano',
     r"(?i)^(?!\s*SR_EDIT_(?:ANCLA_NO_UNICA|LINEA_ESTA_ESE_ANCLA)_FMT\s*=)"
     r".*SR_EDIT_(?:ANCLA_NO_UNICA|LINEA_ESTA_ESE_ANCLA)_FMT",
     # (y su LECTOR, que la reconoce sin componerla: la tanda lo pregunta para decir que la
     # otra copia la escribio una entrada anterior; informes de Fable, 27-nov-2026)
     [('Lsp.Patch.pas', 'LineaElegida'), ('Lsp.Patch.pas', 'EsAnclaQueNoEsUnica')],
     'LineaElegida (Lsp.Patch, A15 de la 1.23); EsAnclaQueNoEsUnica la reconoce'),
    # el componente que no esta en un form: get tenia su negativa (DSGN-017, sin los nombres) y los comandos
    # que escriben otra (DSGN-078); A16 de la 1.23
    ('la negativa de un componente que no esta compuesta a mano',
     r"^(?!\s*SR_DESIGNER_COMPONENTE_NO_ESTA_FMT\s*=).*SR_DESIGNER_COMPONENTE_NO_ESTA_FMT",
     [('Lsp.DesignerEdit.pas', 'ComponenteQueNoEsta')],
     'ComponenteQueNoEsta (Lsp.DesignerEdit, A16 de la 1.23)'),
    # el anuncio de una captura: cada tool lo componia, con su tamano en 'size' (adb) o en 'screenshotBytes'
    # (desktop, designer); A20 de la 1.23
    ('el anuncio de una captura compuesto a mano', r"AddPair\(\s*'screenshot(?:Bytes)?'",
     [('Lsp.InlineImages.pas', 'DeliverCapture')],
     'DeliverCapture (Lsp.InlineImages, A20 de la 1.23): la ruta solo si es del agente, y screenshotBytes'),
    # el valor de un enumerado o de un conjunto juzgado dos veces, con pistas distintas (S19, A32 de la 1.23)
    ('el juicio de un enumerado o un conjunto a mano',
     r"^(?!\s*SF_DSGN_(?:NO_ES_VALOR|ES_UN_SET|NO_ES_ELEMENTO)_FMT\s*=)"
     r".*SF_DSGN_(?:NO_ES_VALOR|ES_UN_SET|NO_ES_ELEMENTO)_FMT",
     [('Lsp.DesignerMeta.pas', 'JuzgaMiembros')],
     'JuzgaMiembros (Lsp.DesignerMeta, A32 de la 1.23)'),
    # un booleano que lee msbuild comparado con 'true' a mano: msbuild toma tambien on, yes, !false... (A33 de
    # la 1.23). El <Platform> activo es del IDE, no de msbuild: su lector es su casa
    ('un booleano de msbuild comparado a mano',
     r"(?i)SameText\(\s*(?:EffectiveProperty|ValorDeTramo)\([^;]*,\s*'(?:true|false)'\s*\)",
     [('Lsp.Dproj.pas', 'PlataformasDelBloque')],
     'EsVerdadDeMsbuild (Lsp.Dproj, A33 de la 1.23)'),
    # la palabra que devuelve un valor a lo de por defecto: none/default en set-sdk y set-profile,
    # default/reset en set-output (S31, A37 de la 1.23)
    ('la palabra que quita un valor a mano',
     r"(?i)(?:SameText|MatchText)\([^;]*'none'[^;]*'default'|(?:SameText|MatchText)\([^;]*'default'[^;]*'reset'",
     [('Mcp.Tools.Config.pas', 'EsPalabraQueQuita')],
     'EsPalabraQueQuita (Mcp.Tools.Config, A37 de la 1.23)'),
    # la codificacion de un fichero nuevo elegida a mano: tres reglas (delphi_create, el create de un
    # changeset - que escribia un .dproj SIN BOM - y los de las dos tools de edicion); A21 de la 1.23. (La
    # respuesta de delphi_create la nombraba; desde el cierre de la 1.34 la MIDE del disco, EtiquetaEnDisco,
    # y su casa salio de la fila: la deuda encoge)
    ('la codificacion de un fichero nuevo elegida a mano', r"\bNewFileEncName\b",
     [('Lsp.Deteccion.pas', 'EncDeFicheroNuevo')],
     'EncDeFicheroNuevo (Lsp.Deteccion, A21 de la 1.23)'),
    # (P8 del cierre de la 1.34: once sitios componian a mano la clase de la raiz de un designer)
    ('la clase de la raiz de un designer a mano', r"(['\"])T\1\s*\+\s*A?\w",
     [('Lsp.Pascal.pas', 'ClaseDeRaiz')],
     'ClaseDeRaiz y su inversa NameDeClaseDeRaiz (Lsp.Pascal, P8 del cierre de la 1.34)'),
    # (B6 del revisor de baterias de la 1.34) el arnes (mc.mientras_se_genera) repite una llamada mientras
    # DSGN-051 la ABRA, lo que solo es seguro si la tool no escribio: la negativa de la tabla se LEE solo donde
    # se decide ANTES de escribir. Una tool que la devolviera tras escribir escribiria dos veces en cada bateria
    ('la negativa de la tabla del disenador leida', r"\bA?Falta\.Negativa\b(?!\s*:=)",
     [('Lsp.DesignerEdit.pas', 'PonTabla'), ('Mcp.Tools.Designer.pas', 'MetaClassInfo'),
      ('Mcp.Tools.Designer.pas', 'PropInfo'), ('Mcp.Tools.Designer.pas', 'LintForm')],
     'PonTabla, MetaClassInfo, PropInfo y LintForm: antes de escribir (el arnes repite lo que abre DSGN-051)'),
    # el nombre de una codificacion escrito a mano: V208 de la 1.23, que nunca paso a una lista; el repaso del vault
    # del 6-nov lo hallo en siete sitios ('utf8' o 'utf8-bom' compuestos a mano, y uno pasado al lector para sacar
    # la clase que ya era ekUtf8Bom)
    ('el nombre de una codificacion escrito a mano', r"'utf(?:8(?:-bom)?|16-[lb]e|32-[lb]e)'",
     [('Lsp.Codificacion.pas', 'EncName'), ('Lsp.Codificacion.pas', 'EncKindOf')],
     'EncName y su inversa EncKindOf (Lsp.Codificacion)'),
    # el salto que pide el agente traducido a mano: cinco SameText(..., 'lf') en los dos create (S1, A38)
    ('el salto que pide el agente traducido a mano', r"(?i)SameText\([^;]*Eol[^;]*'lf'\s*\)",
     [('Lsp.Lineas.pas', 'SaltoPedido')],
     'SaltoPedido junto a EolDesconocido (Lsp.Lineas, A38 de la 1.23)'),
    # la carpeta que nombra quien llama y es un fichero: list y package lo decian a mano con el nombre de
    # list, y projects contestaba que no existia (W1, A17 de la 1.23)
    ('la carpeta que es un fichero dicha a mano', r"\bSR_LIST_IS_FILE_FMT\b",
     [('Mcp.Tools.Workspace.pas', 'CarpetaQueNoEs')],
     'CarpetaQueNoEs (Mcp.Tools.Workspace, A17 de la 1.23)'),
    # "es un paquete" por la extension: dcc decide por la cabecera (un .dpr que empieza por package da un
    # .bpl, medido el 24-oct-2026); tres sitios miraban '.dpk' y un programa .dpk recibia un requires (A30)
    ('un paquete juzgado por su extension', r"(?i)SameText\([^;]*GetExtension\([^;]*\)\s*,\s*'\.dpk'\s*\)",
     [],
     'EsFuenteDePaquete (Lsp.Pascal, A30 de la 1.23)'),
    # una extension comparada con el LOCALE (MatchText, IndexText, AnsiSameText): daba por '.pas' un 'nota.pa' +
    # U+02E2 y por proyecto un 'x.dpr' + U+1D3C + 'j', y delphi_textedit los negaba (123 caracteres asi, medido el
    # 2-nov-2026, forma 25 de la 1.26). SameText contra una extension ASCII dice lo mismo que NTFS (medido)
    # las ordenes de red de delphi_git como lista a mano: estaban en cuatro sitios, y la de la puerta del remoto
    # (RemotoDenegado) es la que decide que orden se juzga por su remoto: una orden de red nueva sin apuntar ahi
    # saldria sin la lista blanca (forma 2 de la 1.26). La de GitLinea es otra pregunta (las que aceptan
    # --no-recurse-submodules)
    ('las ordenes de red de git a mano',
     r"(?:MatchText|IndexText|AnsiMatchText)\s*\(\s*[\w.()]+\s*,\s*\[\s*'(?:clone|pull|fetch|push|ls-remote)'\s*,"
     r"\s*'(?:clone|pull|fetch|push|ls-remote)'",
     [('Lsp.Args.pas', 'EsOrdenDeRed'), ('Mcp.Tools.Git.pas', 'GitLinea')],
     'EsOrdenDeRed (Lsp.Args, forma 2 de la 1.26)'),
    # la clausula uses NUEVA compuesta a mano ('uses', salto, dos espacios, entradas): la escribian los dos llamadores
    # de EstrenaClausula, que la inserta (forma 3 de la 1.26). Las plantillas de Lsp.Scaffold son esqueletos enteros
    # ...y su forma en linea (' uses A, B;' pegada a la palabra de una unit de una linea), que se quedo a mano al
    # lado de su llamada y la regex no veia: blancos dentro del literal (C3 del revisor del cierre de la 1.26)
    # (y las de un paquete, contains y requires, que tambien componian a mano sus dos escritores: D9 del revisor
    # del paisaje de la 1.28)
    ('una clausula uses nueva compuesta a mano',
     r"'(?:uses|contains|requires)'\s*\+\s*\w+\s*\+\s*'  '|'\s+uses\s+'\s*\+",
     [('Lsp.ClausulaUses.pas', 'EstrenaClausula')],
     'EstrenaClausula (Lsp.ClausulaUses): el escritor de una clausula uses nueva y su forma, la del IDE'),
    ('una extension juzgada con el locale',
     # (y las otras dos formas de juzgar el final de un nombre con el locale: EndsWith con IgnoreCase y
     # EndsText, CompareString del usuario; las vio el revisor del cierre de la 1.26, C5)
     r"\b(?:(?:Ansi)?(?:MatchText|IndexText)|AnsiSameText|AnsiCompareText)\s*\(\s*(?:TPath\.GetExtension|ExtractFileExt)\b|"
     # (y una constante EXT_ de la casa: EsManifiesto y el lector de la cache de estilos se le escapaban,
     # A6 del revisor del paisaje de la 1.28)
     r"\.EndsWith\(\s*(?:'\.\w+'|EXT_\w+|\w*_EXT\b)\s*,\s*True\s*\)|\bEndsText\(\s*(?:'\.|\w*_EXT\b|EXT_\w+)",
     # los nombres de DENTRO de un .chm (ITSS): no son del disco, y su juez es el del archivo
     [('Lsp.Docs.pas', '*')],
     'TieneExtension (Lsp.Rutas, forma 25 de la 1.26): la extension como la compara NTFS (RutaEnLista)'),
    # un perfil o un SDK del IDE (ficheros .profile y .sdk de su carpeta) elegido con el locale: la lista sale
    # de TListaDeRutas, el juez de NTFS, y el elector la recorria con MatchText/IndexText (C5 del cierre de la 1.26)
    ('un perfil o un SDK del IDE elegido con el locale',
     r"\b(?:MatchText|IndexText|AnsiSameText|AnsiIndexText)\(\s*[^;]*?(?:Sdk|Perfil|Profile)", [],
     'IndiceDeRuta / RutaEnLista (Lsp.Rutas): el nombre de un fichero del IDE como lo compara NTFS'),
    # un nombre que juzga WINDOWS (un fichero de gobierno del vault, un dispositivo reservado) comparado con
    # el locale: en un Windows turco 'vault-instructions.md' no era VAULT-INSTRUCTIONS.md para el juez y si
    # para el disco, y un agente reescribia las instrucciones del servidor (revisor del paisaje de la 1.28, J7)
    # el temporal de una sustitucion escrito fuera de su nucleo: AtomicWrite, el escritor de casi toda la
    # jaula, lo dejaba suelto si la escritura fallaba (disco lleno) y su gemelo EscribeBytes lo borraba
    # (revisor del paisaje de la 1.28, J8). Coloca escribe el suyo con su finally
    ('un temporal de sustitucion escrito fuera de su nucleo', r"WriteAllBytes\(\s*Tmp\b",
     [('Lsp.Puertas.pas', 'SustituyePorBytes'), ('Lsp.Puertas.pas', 'Coloca')],
     'SustituyePorBytes (Lsp.Puertas): temporal, escritura y renombre, y a medias no se queda'),
    ('un nombre de Windows juzgado con el locale',
     r"\b(?:Ansi)?(?:MatchText|IndexText|SameText)\s*\([^;]*(?:\bVAULT_(?:REGLAS|INDICE|GUIA_ESCRITURA|INSTRUCCIONES)\b"
     r"|'CONIN\$')", [],
     'RutaEnLista (Lsp.Rutas): el nombre como lo compara NTFS'),
    # LA gramatica de los condicionales de Pascal (que nombre abre, cambia de rama o cierra): estaba en las
    # constantes de Lsp.ProjectUnits y en linea en el evaluador de Lsp.Preproceso (forma 4 de la 1.26). No hay juez
    # (ni dcc ni el motor dicen que nombres abren un condicional): gramatica PROPIA, UNA. TextoActivoEn distingue
    # IFDEF de IFNDEF porque EVALUA la condicion que abre
    ('los nombres de los condicionales de Pascal a mano', r"'(?:IF|ELSE|IFDEF|IFNDEF|IFOPT|ELSEIF|ENDIF|IFEND)'",
     [('Lsp.Pascal.pas', 'CondicionalDe'), ('Lsp.Preproceso.pas', 'TextoActivoEn')],
     'CondicionalDe (Lsp.Pascal, forma 4 de la 1.26): que hace con su bloque cada directiva condicional'),
    # ...y su gemela de las directivas de FICHERO (I, R, L): la tenian a mano la mudanza y la puerta del build, el
    # evaluador de ramas y las vistas de un form (C12 del cierre de la 1.26). Los nombres de una letra no se buscan
    # (son de todo); quien copia la lista copia los largos
    ('los nombres de las directivas de fichero a mano', r"'(?:INCLUDE|RESOURCE|LINK)'",
     [('Lsp.Pascal.pas', 'DirectivaDeFicheroDe')],
     'DirectivaDeFicheroDe (Lsp.Pascal): que fichero nombra una directiva de fichero'),
    # LA gramatica de las secciones de una clase (C7 del cierre de la 1.32.0): que palabra es una visibilidad, como
    # se escribe y en que orden van. No hay juez (el compilador no se pregunta): gramatica PROPIA, UNA. La tenian el
    # lector de clases (EsVisibilidad, con 'strict' aparte) y el insert de un metodo ('published' a mano)
    ('las palabras de visibilidad de una clase a mano',
     r"'(?:strict\s+)?(?:private|protected|public|published|automated)'",
     [('Lsp.PascalDecl.pas', 'VisibilidadDePalabra'), ('Lsp.PascalDecl.pas', 'PalabraDeVisibilidad'),
      # otra palabra: el cacheScope del protocolo MCP, no una seccion de una clase
      ('MCPServer.JsonRpcProcessor.pas', 'TMCPJsonRpcProcessor.AnotaModerno')],
     'VisibilidadDePalabra, su inversa PalabraDeVisibilidad y RangoDeSeccion (Lsp.PascalDecl): la palabra de '
     'una seccion, como la escribe el IDE y donde va'),
    # LA gramatica de una cadena que NOMBRA codigo (RENAME-020, 1.33): que literal es un nombre que el codigo
    # busca al ejecutar (FindComponent('X'), FindType('Unidad.TX'), una lista 'A;B') y cual es prosa que lo
    # nombra. No hay juez (ni dcc ni el IDE saben que cadena se busca por nombre): gramatica PROPIA, UNA
    ('la forma de una cadena que nombra codigo, a mano', r"Split\(\[\s*',',\s*';',\s*'\|'\s*\]\)",
     [('Lsp.Pascal.pas', 'CadenaQueNombra')],
     'CadenaQueNombra (Lsp.Pascal, 1.33): una cadena que ES un nombre de codigo frente a la prosa que lo nombra'),
    # LO QUE COMPILA un proyecto es su <MainSource>, no el fuente de su nombre: cinco lectores preguntaban a DprDe
    # (el NOMBRE del .dproj) y un .dproj con <MainSource>Otro.dpk</MainSource> sin AppType dejaba su .bpl y su .dcp
    # en las carpetas globales del IDE (R1 de los revisores de la 1.33, medido con dcc64). DprDe es el respaldo de
    # FuentesDelProyecto, y el del motor para un MainSource que resuelve fuera de las raices (V160c de la 1.23.1)
    # "eso no es un proyecto" (CFG-033): de una CARPETA, lo que lleva dentro. Lo decian a mano cuatro puertas y una
    # carpeta no nombraba su .dproj (D12 de los revisores de la 1.33)
    ('la negativa de que no es un proyecto a mano', r"\bSR_UNIT_PROJECT_EXT_FMT\b",
     [('Lsp.Guard.pas', 'NoEsProyecto')],
     'NoEsProyecto (Lsp.Guard, 1.33): de una carpeta, el LSP-016 que nombra sus .dproj'),
    # deshacer las comillas dobles de un literal Pascal: estaba en cuatro sitios (D11 de los revisores de la 1.33)
    ('las comillas dobles de un literal Pascal a mano', r"''''''\s*,\s*''''",
     [('Lsp.Pascal.pas', 'DeshazComillasDobles')],
     'ContenidoDeCadena / DeshazComillasDobles (Lsp.Pascal, 1.33): el literal como lo lee el compilador'),
    # las lineas del juez del orden y de lo leido, cada una con UN escritor (F9 de los revisores de la 1.33: ORDER=
    # tenia tres y el recorrido de ORDER= y ALIGNED= estaba dos veces con su prefijo a mano)
    ('una linea del juez del orden del ayudante a mano',
     r"\bResponde\(\s*FR_(?:SCALE|ALIGNED|ORDER|UNSTORED|BYCODE|PARENT_OF|REQUIRES|NOT_ASKED|WRITTEN|READ|IGNORED"
     r"|SUBSTITUTED|PARTIAL|UNAPPLIED|LINE|NOT_LOADED)\b",
     [('FormRender.Comun.pas', 'RespondeEscala'), ('FormRender.Comun.pas', 'RespondeAlineados'),
      ('FormRender.Comun.pas', 'RespondeOrden'), ('FormRender.Comun.pas', 'EscribeComoElIde'),
      ('FormRender.Comun.pas', 'RespondeLoLeido'), ('FormRender.Comun.pas', 'ConvierteComoElIde'),
      ('FormRender.Comun.pas', 'RespondeFallo')],
     'RespondeEscala, RespondeAlineados, RespondeOrden, EscribeComoElIde, RespondeLoLeido, ConvierteComoElIde y '
     'RespondeFallo (FormRender.Comun, F9 de la 1.33)'),
    # ...y las del conversor de estilos (SC_), las que lee Lsp.Styles
    ('una linea del conversor de estilos a mano', r"\bSC_(?:SHADOWED|IGNORED)\s*\+",
     [('DelphiStyleConvert.dpr', 'Pisados'), ('DelphiStyleConvert.dpr', 'Check')],
     'Pisados y Check (DelphiStyleConvert, F9 de la 1.33)'),
    # 'Clase: mensaje' de una excepcion compuesto a mano: en el servidor viaja la clase en su campo
    # (TFalloDePeticion.Clase) y la compone MsgExcepcion; en el ayudante, RespondeExcepcion (F2 de los revisores
    # de la 1.33: delphi_api lo partia por ': ' y el ayudante lo escribia en tres sitios)
    ('una excepcion como texto Clase: mensaje a mano', r"ClassName\s*\+\s*': '",
     [('FormRender.Comun.pas', 'RespondeExcepcion')],
     'MsgExcepcion (Lsp.Texts) y RespondeExcepcion (FormRender.Comun, 1.33)'),
    # el texto de un fuente con los lugares del motor, leido a mano: su casa es TLspClient.LoadSourceText (P3 de
    # los revisores de la 1.33: delphi_definition lo leia en tres sitios). El generador de la tabla del disenador
    # lee las fuentes de la biblioteca del IDE y no es del motor
    ('el texto de un fuente del motor leido a mano', r"\bLeeTexto\([^;]*\bLUGARES_DEL_MOTOR\b",
     [('Lsp.DesignerMetaGen.pas', 'TGenerador.LeeFuente')],
     'TLspClient.LoadSourceText / LoadSourceCode (Lsp.Client)'),
    # el borde de un identificador entero escrito a mano (P6 de los revisores de la 1.33: references, delphi_search
    # y el uses de un .dpr)
    ('el borde de un identificador entero a mano',
     r"\(\s*\w+\s*=\s*1\s*\)\s*or\s+not\s+EsCaracterDeIdent\(|or\s+not\s+EsCaracterDeIdent\(\w+\[\w+\s*\+\s*\w+",
     [('Lsp.Pascal.pas', 'EsIdentificadorEnteroEn')],
     'EsIdentificadorEnteroEn (Lsp.Pascal, 1.33)'),
    # el nombre de un componente comparado con el pliegue de A-Z (F6 de los revisores de la 1.33)
    ('el nombre de un componente comparado con SameText',
     r"\bSameText\(\s*\w+\.(?:Ruta|Componente)\b(?!\[)|\bSameText\([^;)]*,\s*\w+\.(?:Ruta|Componente)\s*\)", [],
     'MismoIdentificador (Lsp.Pascal): como compara Pascal sus nombres'),
    # la etiqueta charset= de un texto leida a mano (F8 de los revisores de la 1.33: delphi_api y la ayuda)
    ('una etiqueta charset leida a mano', r"'charset=?'",
     [('Lsp.Codificacion.pas', 'SiguienteCharset')],
     'SiguienteCharset (Lsp.Codificacion, 1.33)'),
    # el nombre de quien llama por HTTP, nunca el vacio del operador: estaba tres veces (J5 de los revisores de la 1.33)
    ('una identidad que podria ser la del operador, a mano', r":=\s*IdentidadPropia\b",
     [('Lsp.Identidad.pas', 'NuncaElOperador')],
     'NuncaElOperador (Lsp.Identidad, 1.33): el suyo o su identidad propia, nunca el vacio'),
    # el tamano 'WxH': su pareja vivia privada en delphi_desktop y tres lo componian a mano (J6 de la 1.33)
    ('un tamano WxH a mano', r"'%dx%d'",
     [('Lsp.InlineImages.pas', 'TamanoEnTexto')],
     'TamanoEnTexto / LeeTamanoEnTexto (Lsp.InlineImages, 1.33)'),
    ('lo que compila un proyecto, por su nombre a mano', r"(?<!function )\bDprDe\(",
     [('Lsp.Dproj.pas', 'FuentesDelProyecto'), ('Lsp.ConfigFabricator.pas', 'FabricateSettings')],
     'FuentesDelProyecto / FuentePrincipalDe (Lsp.Dproj, 1.33): su <MainSource>, como lo compila msbuild'),
    # ...y lo que ABRE una directiva, llave-dolar o parentesis-asterisco-dolar: lo de ClasesPascal, que la mudanza de
    # un uses volvia a mirar a mano tras un comentario (C12 del cierre de la 1.26)
    # (AbreDirectiva compone la apertura con su marca desde el revisor del paisaje del cierre, que hallo el lector de
    # directivas mirandola por indices: la casa ya no tiene el literal)
    ('lo que abre una directiva de Pascal a mano', r"'(?:\{|\(\*)\$'",
     [],
     'AbreDirectiva (Lsp.Pascal): LA forma de abrir una directiva, la del clasificador ClasesPascal'),
    # el trozo unico de la casa (FragmentoUnico) es un INGREDIENTE: cada formato que lo lleva tiene su nombrador,
    # y esas son sus casas. La carpeta nueva de una operacion estaba escrita a mano en cuatro sitios (la etapa de
    # delphi_test y la del .rc de estilos, la bajada del os-release de un target y la del sello de remote-run;
    # forma 11 de la 1.26). Por el nombre y no por '+ FragmentoUnico': dos de ellos partian la suma en dos lineas
    ('el trozo unico de la casa fuera de su nombrador', r'\bFragmentoUnico\b',
     [('Lsp.Casa.pas', 'SelloUnico'), ('Lsp.Casa.pas', 'CarpetaUnica'),
      ('Lsp.Args.pas', 'NombreDeMensajeGit'),         # el fichero -F de un commit
      ('Lsp.Changeset.pas', 'ChangesetBegin'),        # la cola del id, que es la capacidad
      ('Lsp.Identidad.pas', 'IdentidadPropia'),       # la identidad de una sesion sin nombre
      ('Lsp.Puertas.pas', 'TemporalDeSustitucion'),     # el intermedio de una escritura atomica
      ('Lsp.FormRender.pas', 'CajaDePaquetes')],      # la caja que se llena al lado y entra de un renombre
     'CarpetaUnica (Lsp.Casa, forma 11 de la 1.26): la carpeta nueva de una operacion, ADentroDe\\<prefijo><8 hex>'),
    # el "es mio" a mano: el agente de la llamada comparado con un dueno de la papelera o con la carpeta bajo una
    # raiz. Lo escribian tres sitios de la purga y el confinamiento (forma 15 de la 1.26); sin identidad (el
    # operador) nada es de otro, y la raiz misma (un nombre vacio) no es la carpeta de nadie
    ('el agente de la llamada comparado a mano',
     # (C11 del cierre de la 1.26: tambien a la derecha, con <> y en otra variable, Who)
     r"\b(?:SameText|AnsiSameText|CompareText|SameStr)\s*\([^)]*\b(?:Me|Who|CurrentAgent|TCurrentAgent)\b|"
     r"\b(?:CurrentAgent|TCurrentAgent)\s*(?:=|<>)\s*[A-Za-z]|[A-Za-z]\w*\s*(?:=|<>)\s*(?:CurrentAgent|TCurrentAgent)\b",
     [('Lsp.Identidad.pas', 'EsDelAgente')],
     'EsDelAgente y EsDeOtroAgente (Lsp.Identidad, forma 15 de la 1.26): el agente de la llamada por su nombre'),
    # las PALABRAS del protocolo del nodo a mano: las ordenes que el servidor le da (Mcp.Tools.Desktop) y que leen
    # sus dos escritorios (Windows y Linux, McpDesktopNode), y la sesion del lanzador en su linea ___ENV (la escribe
    # McpRunJob, la leia Lsp.RemoteRun con un Substring(4)). Viven en NodeProtocolo.inc, que esta regla no recorre:
    # sin casa (forma 17 de la 1.26)
    ('las palabras del protocolo del nodo a mano', r"'(?:(?:ventanas|escribe|texto|tecla|altab)'|win:)", [],
     'NodeProtocolo.inc (src\\DesktopNode): NODO_ORDEN_* y JOB_ENV_WIN, la orden y la sesion por su nombre'),
    # la vista de CODIGO de un fuente que ve el motor, compuesta a mano: la leian asi la herencia y tres sitios de
    # references (forma 24 de la 1.26). Quien necesita ademas el texto entero lo lee y lo pasa por CodigoPascal
    ('la vista de codigo de un fuente del motor a mano', r'\bCodigoPascal\(\s*(?:TLspClient\.)?LoadSourceText\(',
     [('Lsp.Client.pas', 'TLspClient.LoadSourceCode')],
     'TLspClient.LoadSourceCode (Lsp.Client, forma 24 de la 1.26): el fuente por la puerta del motor, sin comentarios'),
    # la negativa de escribir un fichero de PROYECTO por una tool de texto: estaba a mano en las tres puertas
    # (delphi_edit, delphi_textedit, delphi_changeset) y la del changeset solo negaba editar: un create de un
    # .dproj se escribia (C4 del revisor del paisaje del cierre de la 1.26)
    ('la negativa de un fichero de proyecto a mano', r'\bSR_EDIT_FICHERO_DE_PROYECTO_FMT\b',
     [('Lsp.Extensiones.pas', 'ProyectoDenegado')],
     'ProyectoDenegado (Lsp.Extensiones): EL juez de las tres puertas que escriben texto'),
    # los nombres de gobierno del vault a mano: estaban en cuatro sitios y la puerta de escritura conocia
    # tres - VAULT-INSTRUCTIONS.md, las instrucciones de TODOS los clientes, lo creaba un agente (V191)
    ('un fichero de gobierno del vault nombrado a mano',
     r"'(?:AGENTS-VAULT|AGENTS-VAULT-WRITE|MEMORY|VAULT-INSTRUCTIONS)\.md'",
     [('Mcp.Vault.Seed.pas', '*')],
     'VAULT_REGLAS / EsFicheroDeGobierno (Mcp.Vault.Seed, V191 de la 1.23.1)'),
    # cualquier carpeta de copias por su nombre, no solo la nuestra: Lsp.References escondia como papelera
    # una segunda, de una tool que no es del servidor, y para todo lo demas era una carpeta (forma 9 de la
    # 1.26). La papelera es UNA, y quien la reconoce por el nombre pregunta a EsNombreDePapelera o EnPapelera
    ('__delphi-patch', r"'\\?__[\w-]*-patch",
     [('Lsp.Casa.pas', '*')], 'BACKUP_SUB / TrashFolderName (Lsp.Casa desde el 8-oct-2026)'),
    # el NOMBRE de una entrada comparado a mano con el de la papelera o la temporal: tres jueces distintos
    # (SameText, SameFileName, MatchText) en cuatro sitios, y MatchText con el locale no copiaba a la caja de
    # delphi_test una carpeta que NTFS separa de __delphi-temp (U+FE63 por el guion; forma 9 de la 1.26)
    ('el nombre de una carpeta del servidor juzgado a mano',
     r"\b(?:Same(?:Text|FileName)|AnsiSameText|(?:Ansi)?MatchText|(?:Ansi)?IndexText|RutaEnLista)\s*\("
     r"[^;]*\b(?:TrashFolderName|TempFolderName|CarpetasDesechables|BACKUP_SUB)\b",
     [('Lsp.Casa.pas', 'EsNombreDePapelera'), ('Lsp.Guard.pas', 'EsCarpetaDesechable')],
     'EsNombreDePapelera (Lsp.Casa) y EsCarpetaDesechable (Lsp.Guard), por el juez de NTFS (forma 9 de la '
     '1.26)'),
    ('StyleName o StyleLookup leidos con una regex', r"'Style(?:Name|Lookup)\\s",
     # la asignacion de un .pas (StyleLookup := ...;), que no es una linea de form
     [('Mcp.Tools.Styles.pas', 'LintStyles')],
     'LineaDePropiedad + LeeLiteralDeForm (2.2 de la 1.18.0: con una regex propia un '
     '\'card\'#115\'tyle\' se leia \'card\', el lint lo daba por estilo que falta)'),
    # gramaticas de la casa DECLARADAS (CLAUDE.md, punto 6: donde no hay juez, UNA, con nombre y vigilada)
    # LA gramatica de una linea de ordenes de cmd (W37 de la 1.35): que nombre de msbuild cae en el programa, en un
    # argumento suelto o entre comillas (NombresDeUnaOrden), y que caracteres no pueden ir en cada uno. cmd no
    # expone su lector: gramatica PROPIA, UNA
    ('los caracteres que cmd lee como orden, a mano', r"'&'\s*,\s*'\|'\s*,\s*'<'\s*,\s*'>'",
     [('Lsp.Dproj.pas', 'OrdenDelBuildDenegada')],
     'NombresDeUnaOrden y OrdenDelBuildDenegada (Lsp.Dproj, W37 de la 1.35): donde cae cada nombre en una linea '
     'de cmd y que no puede llevar alli'),
    # ...y que parametro de una tarea es el PROGRAMA que corre (ToolExe, ToolPath, ...Location): lo sabe el codigo
    # .NET de cada tarea, al que no se puede preguntar. Cuando corre una orden NO es propia: lo dice la Condition
    # de su target, por EvaluaCondicion (el interruptor del servicio Android estuvo a mano unas horas; David, 19-dic:
    # "cuidado con los hardcodeos, busca jueces")
    ('los parametros que nombran el programa de una tarea, a mano',
     r"'Tool(?:Exe|Path)'|'InstallPackages'|EndsStr\(\s*'Location'",
     [('Lsp.Dproj.pas', 'NombresQueLleganAUnaOrden')],
     'NombresQueLleganAUnaOrden (Lsp.Dproj, W37 de la 1.35): las semillas de PROGRAMA de los targets'),
    # ...los parametros de una tarea que ESCRIBEN o BORRAN una ruta (W40): el juez es el codigo de cada tarea
    ('los parametros que escriben o borran una ruta, a mano', r"'StampFileName'|'MapFileName'",
     [('Lsp.Dproj.pas', 'EsRutaQueEscribe')],
     'EsRutaQueEscribe (Lsp.Dproj, W40 de la 1.35): las semillas de las escrituras de los targets'),
    # ...los metadatos bien conocidos de msbuild que son una ruta (W40): gramatica de msbuild, documentada
    ('los metadatos de ruta de msbuild, a mano', r"'relativedir'|'definingprojectdirectory'",
     [('Lsp.Dproj.pas', 'NombresEnUnaRuta')],
     'NombresEnUnaRuta (Lsp.Dproj, W40 de la 1.35): donde cae cada nombre en una ruta que componen los targets'),
    # ...y las tareas que COMPONEN la linea de su programa con sus atributos, con los que pasan tal cual (W44,
    # medido en la linea de dcc del log del build: -DA B parte en dos)
    # ...y las carpetas donde dcc busca un {$R} relativo (W42/H8: el ResourcePath que compone CodeGear.Delphi.Targets
    # 139-145 con BRCC_OutputDir, DCC_ResourcePath y DCC_TranslatedResourcePath, o redefinido tras los Import)
    ('las carpetas de recursos de dcc, a mano', r"'DCC_TranslatedResourcePath'",
     [('Lsp.BuildRunner.pas', 'LecturasDelBuildDenegadas')],
     'LecturasDelBuildDenegadas (Lsp.BuildRunner, W42 de la 1.35): Recursos, las carpetas del {$R}'),
    ('las tareas que componen la linea de su programa, a mano', r"'dcc'\s*,\s*'brcc32'",
     [('Lsp.Dproj.pas', 'NombresQueLleganAUnaOrden')],
     'NombresQueLleganAUnaOrden (Lsp.Dproj, W44 de la 1.35): QUE tareas se juzgan asi (DCC y BRCC32, las que '
     'corren en todo build); COMO va cada argumento lo dice su juez, el TaskMetadata (ronda 6: la lista a '
     'mano de los crudos ya no esta)'),
    ('una mascara de fichero juzgada a mano', r'\bHasValidFileNameChars\s*\(',
     [('Lsp.Guard.pas', 'EsMascaraValida')],
     'EsMascaraValida (Lsp.Guard): imita CheckGetFilesParameters, privado de la RTL; estaba en el recorredor y '
     'en el lector del pattern de list y search (P1 de los revisores de la 1.35)'),
    ('las extensiones que se leen en ANSI sin BOM', r"'\.rc'\s*,\s*'\.ini'|'\.ini'\s*,\s*'\.rc'",
     [('Lsp.Extensiones.pas', 'EsDeLectorAnsi')],
     'EsDeLectorAnsi (Lsp.Extensiones): brcc32 y GetPrivateProfileString, medidos (Z2#8 de la 1.35); '
     'una segunda lista se olvidaria la extension que la primera aprenda'),
    ('la linea de un item de una coleccion leida a mano', r"'\^item",
     [('Lsp.DesignerBin.pas', '*')],
     'PATRON_LINEA_DE_ITEM (Lsp.DesignerBin): LA regla de la linea que abre un item, la de LineasDeForm '
     '(revisores de la 1.35)'),
    # (FormatDateTime no distingue mayusculas: 'YYYYMMDD' es el mismo formato)
    ('el nombre de la carpeta de un dia', r"(?i)'yyyymmdd'",
     [('Lsp.Casa.pas', 'NombreDeDia')],
     'NombreDeDia: la carpeta del dia de la papelera y el limite de su purga (2.1f de la 1.18.0: a mano '
     'en TrashDayDir y en PurgeOldBackups)'),
    ('reconocer la carpeta de un dia', r'\\d\{8\}',
     [('Lsp.Casa.pas', 'EsCarpetaDeDia')],
     'EsCarpetaDeDia, el lector de NombreDeDia (2.1f de la 1.18.0: la purga y el restore la '
     'reconocian cada uno con su regex)'),
    ('la carpeta del servidor',
     r'\b(?:ExtractFileDir|ExtractFilePath|TPath\.GetDirectoryName)\s*\(\s*ParamStr\s*\(\s*0\s*\)',
     [('Lsp.Casa.pas', 'ServerDir'),
      # otro programa: la carpeta del NODO, no la del servidor
      ('McpDesktopNode.dpr', '*'),
      # otro programa: el ayudante mira a su lado, en la caja de paquetes
      ('FormRender.Fmx.pas', 'AplicaEstilo')],
     'ServerDir: la casa tiene UN compositor (2.7 de la 1.18.0: LugaresProtegidos la escribia a mano)'),
    ('la carpeta de los informes o del correo sin el workspace', r'\bCarpetaDe(?:Informes|Mensajes)\b',
     [('Lsp.Casa.pas', '*')],
     'BuzonDeInformes / BuzonDeMensajes: la carpeta del workspace la pone el token (8.5 de la 1.18.0, '
     'David: "la misma estructura separada por workspace"); quien usa la raiz ve lo de todos'),
    # (y por Combine sobre la casa: V47 de la 1.23, la forma que no veia)
    ('la raiz de los informes o del correo compuesta a mano',
     r"ServerDir\(\s*'(?:reports|messages)'|Combine\(\s*ServerDir\b[^;]*'(?:reports|messages)'",
     [('Lsp.Casa.pas', 'CarpetaDeMensajes'), ('Lsp.Casa.pas', 'CarpetaDeInformes')],
     'CarpetaDeInformes / CarpetaDeMensajes, y por encima el buzon del workspace'),
    # (tambien como mascara, '*.by': MascaraDeMarcas; revisor de 9a9c4cc)
    ('la extension de la marca de dueno', r"'\*?\.by'",
     [('Lsp.Casa.pas', '*')],
     'MARCA_DUENO_EXT: MarcaDeDueno la escribe, CopiaDeLaMarca la deshace y EsMarcaDeDueno la '
     'reconoce, los tres en Lsp.Casa con su formato (David, 8-oct-2026: viajan juntos o ninguno)'),
    ("la forma 'srvX:'", r"'srv'",
     [('Lsp.Mascara.pas', 'VirtualUnitOf'), ('Lsp.Mascara.pas', 'EmpiezaPorUnidadVirtual')],
     'VirtualUnitOf la escribe y EmpiezaPorUnidadVirtual la prueba: nadie la compone ni la prueba a mano'),
    ('el host virtual srvhost', r"'(?:\\\\)?srvhost",
     [('Lsp.Mascara.pas', '*')],
     'HOST_VIRTUAL: MaskDriveText lo escribe y ExpandDriveValue lo lee de vuelta, con la misma '
     'constante (2.10 de la 1.18.0: un literal suelto a cada lado)'),
    # un MOVIMIENTO que puede copiar: entre unidades MoveFile a secas y TFile.Move copian y
    # borran un fichero (medido el 3-nov-2026, J4 del revisor del paisaje de la 1.27)
    # (RenameFile en Windows ES MoveFile: System.SysUtils de la 37.0, revisor de baterias)
    ('un movimiento que puede copiar',
     r'\bMoveFile[AW]?\s*\(|\bRenameFile\s*\(|MoveFileWithProgress|TFile\.Move\s*\(|MOVEFILE_COPY_ALLOWED',
     [# la rotacion de nuestro log, en su misma carpeta
      ('Lsp.LogSink.pas', 'CierraBloque'),
      # un temporal NUESTRO a su destino, que puede estar en otro volumen
      ('Lsp.Puertas.pas', 'Coloca')],
     'RenombraConReintentos (Lsp.Guard) con 0: renombra o falla, nunca copia. El comentario de '
     'MueveArbol daba por hecho que MoveFile a secas no copia, y es verdad de una carpeta; MezclaArbol, '
     'la papelera y delphi_move mueven ficheros'),
    # donde EMPIEZA una ruta en un texto: el caracter de antes y la opcion pegada se
    # preguntan solo en Lsp.Lugares; el enmascarador y la casa preguntan su regla
    ('donde empieza una ruta en un texto, preguntado a mano', r'\b(?:CaracterPrevio|OpcionPegada)\s*\(',
     [('Lsp.Lugares.pas', 'OpcionPegada'), ('Lsp.Lugares.pas', 'InicioDeRuta'),
      ('Lsp.Lugares.pas', 'DelimitadorDeRed'),
      # DECLARADA: la casa de red de CasaEn no empieza detras de \ / ni : (la mitad de
      # una doblada, https://) y si detras de lo demas, donde DelimitadorDeRed no ve
      # una ruta (. - _ @): enmascara DE MAS, y de mas nunca ensena la casa. Era la
      # casa '*' de la fila, que la tapaba (revisor de baterias de la 1.27)
      ('Lsp.Lugares.pas', 'CambiaPrefijosEnTexto')],
     'InicioDeRuta (una letra o la casa) y DelimitadorDeRed (la red), en Lsp.Lugares junto a '
     'CaracterPrevio y OpcionPegada: el barrido de las letras del enmascarador (MaskDriveText) y la casa '
     '(CambiaPrefijosEnTexto) lo escribian cada uno (P8 del revisor del paisaje de la 1.27)'),
    # LA REGLA de la expansion de ida (B-9, 10-oct-2026; escrita una vez en
    # Lsp.Attributes, ContenidoAttribute): lo que se escribe dentro de un fichero es
    # contenido y no se expande; value, props y state del disenador son la excepcion
    # declarada; lo que no es ruta ni contenido se expande y da igual. Sus casas:
    ('la expansion de ida de una unidad virtual', r'\bExpandDriveValue\s*\(',
     [('Lsp.Mascara.pas', 'ExpandVirtualDrives'),  # la puerta: todo menos [Contenido]
      ('Lsp.Files.pas', 'ServeFile'),              # la ruta de /files, que no es un tools/call
      ('Lsp.DesignerEdit.pas', 'CadenaComoLaEscribeElIde'),  # LA EXCEPCION: value y props, valor a valor
      ('Mcp.Tools.Designer.pas', 'PreviewDeForm'),   # ...y el state de preview
      ('Mcp.Tools.Db.pas', 'ValorParaCampo'),        # delphi_db: el texto de cada valor de un campo (CH7 de la 1.29)
      ('Mcp.Tools.Db.pas', 'ClausulaDeFiltros'),     # ...y el de un filtro de texto (contains, starts_with, words)
      # la ruta del "from" de una entrada de lote: va dentro de edits, que es [Contenido] (lleva codigo), y
      # la lee la puerta de leer desde ahi (informes de Fable, 1.30)
      ('Lsp.Patch.pas', 'ResuelveFrom')],
     'la puerta expande lo que no lleva [Contenido] y el disenador el TEXTO de cada valor: una '
     'expansion en otro sitio es una excepcion sin declarar (era una lista de nombres, '
     'PARAMS_CON_CONTENIDO, y un value entre comillas llegaba como srvX: al .dfm)'),
    ('la expansion de ida de una llamada con otro predicado', r'\bExpandVirtualDrives\s*\(',
     [('Lsp.PuertaDeLaLlamada.pas', 'ExpandeUnidadesVirtuales')],
     'la puerta expande cada llamada UNA vez, preguntando a las marcas [Contenido]: otra llamada con '
     'otro predicado seria una excepcion sin declarar (revisor de B-9, 10-oct-2026)'),
    ('un paseo del arbol por cada mascara',
     r"for\s+(?:var\s+)?\w+\s+in\s+(?:MascarasDe\(|TArray<string>\.Create\(\s*'\*\.|\[\s*'\*\.)", [],
     'WalkFiles toma VARIAS mascaras y recorre una vez (cada fichero una vez, una purga de la '
     'papelera al pasar): references paseaba tres veces, rename dos y delphi_projects dos (8.3 de la '
     '1.18.0, 10-oct-2026)'),
    # (y la tool en minusculas delante del '|', con la normalizacion que sea: la
    # deriva probable es otra normalizacion, no la misma; revisor de B-9)
    ('la clave tool|parametro de las marcas',
     r"'\|'\s*\+\s*TMCPSerializer\.NormalizeKey|\bLowerCase\([^)]*\)\s*\+\s*'\|'",
     [('Lsp.PuertaDeLaLlamada.pas', 'ClaveDeParam')],
     'ClaveDeParam: la clave de las marcas [RutaDelServidor] y [Contenido], con la normalizacion del '
     'binder; estaba a mano en cuatro sitios de Lsp.Guard (B-9, 10-oct-2026)'),
    ('GetTempPath suelto', r'\bGetTempPath\w*\s*\(', [],
     'lo temporal del servidor va en su casa (ServerTempDir), nunca en el %TEMP% del sistema'),
    ('el .dproj de un .dpr', r"(?:ChangeExtension|ChangeFileExt)\s*\([^;]*'\.dproj'\)",
     [('Lsp.Dproj.pas', 'DprojDe')],
     'DprojDe (1.17.0: diez a mano, y delphi_build rechazaba el .dpr que delphi_config resolvia)'),
    ('de que marco es un designer',
     r"(?i)(?:EndsWith\s*\(\s*'\.fmx'|(?:GetExtension|ExtractFileExt)\s*\([^)]*\)\s*,\s*'\.fmx')",
     # (el filtro de ficheros del lint de estilos fue casa hasta C5 del cierre de la 1.26: TieneExtension)
     [('Lsp.DesignerForma.pas', 'EsDesignerFmx')],
     'EsDesignerFmx (2.3 de la 1.18.0: siete a mano, de tres formas)'),
    ('la sangria de un nivel de un designer', r"StringOfChar\s*\(\s*' '\s*,.*\*\s*2\s*\)",
     [('Lsp.DesignerBin.pas', 'SangriaDeNivel')],
     'SangriaDeNivel: dos espacios por nivel, como el IDE (2.3 de la 1.18.0: cuatro a mano)'),
    ('el .dpr de un .dproj', r"(?:ChangeExtension|ChangeFileExt)\s*\([^;]*'\.dp[rk]'\)",
     [('Lsp.Dproj.pas', 'DprDe')],
     'DprDe, la inversa de DprojDe (2.2 de la 1.18.0: a mano en el build, delphi_test y el scaffold; '
     'y el .dpk de un paquete, que solo sabia ResolveProjectPair: P9)'),
    ('el juez del nombre de un perfil', r"(?i)(?:IsMatch|CharInSet)\s*\(\s*\w*(?:prof|perfil)\w*\s*,", [],
     'Lsp.JuecesDeArgumentos.BadProfileName, la regla de la puerta (2.3 de la 1.18.0: set-profile y remove-profile '
     'tenian una regex propia que dejaba pasar el punto)'),
    # las casas del lector de forms de la revision de la 1.17.0 que no tenian
    # regla (punto 10 del revisor de las pruebas; 2.3 de la 1.18.0)
    ('la gramatica de las lineas de un form', r"EndsWith\(\s*'= <'|Contains\(\s*'= \{'|'\(\?i\)\^end\\b", [],
     'LineasDeForm (Lsp.DesignerBin): la leian cuatro lectores, cada uno con su parte de la gramatica '
     '(revision de la 1.17.0)'),
    # quien lee o escribe un form o un estilo POR SUS LINEAS (LineasDeForm) pregunta
    # antes al parser del IDE si las lee igual: un form que el IDE carga, con el '>'
    # de una coleccion en su propia linea, y set escribia un Left nuevo encima (3b
    # del censo de jueces, 18-oct-2026). Las casas que abren sin Lee lo juzgan aparte
    ('un documento de lineas abierto sin su juez', r'\bTStyleDoc\.Create\s*\(',
     [('Lsp.Styles.pas', 'TStyleDoc.Lee'),                    # EL abridor: lee y juzga
      # el form de una peticion de render: la propuesta del juez por su lugar, o el del preview; lo piden
      # la puerta del preview (con su fichero) y lo que dijo el lector de uno que no cargo (B1 de la 1.32.0)
      ('Lsp.FormRender.pas', 'DocDelFormDeLaPeticion'),
      ('Mcp.Tools.Styles.pas', 'LintStyles')],                # el lint dice cual no tiene la forma
     'TStyleDoc.Lee (y FormaDistinta): el parser del IDE, con su SourceLine, dice si las lineas se leen '
     'como las lee LineasDeForm (Lsp.DesignerBin.LineaQueElParserLeeDistinta, DSGN-160)'),
    # el .rc lo leian dos regex de linea (RcPathsDenied y el lint de estilos), cada una
    # con su parte: 'X RCDATA DISCARDABLE "f"' no lo veia ninguna (3c del censo, 18-oct-2026)
    # las listas de Register* (la paleta y, desde el hecho R, el registro al ejecutar)
    # las leia cada lector con su regex: dos gemelas (18-oct-2026, David: "no dupliques reglas")
    # la propiedad que elige las PARTES de un componente ('...ClassName') es gramatica nuestra
    # sin juez (lo decide el setter con GetClass): UNA, declarada (revisor de la 1.20.2)
    # la forma de los atomos del RTL (Vcl.Controls, Vcl.Dialogs, FMX.Platform.Win) que un proceso
    # muerto sin finalizar deja en la tabla global de la sesion: Windows no sabe de quien es un
    # atomo, asi que es gramatica nuestra con UNA casa (la maquina se cayo el 18-oct-2026)
    # la notificacion de cambio de una clave del registro (RegNotifyChangeKeyValue): EL juez de
    # "cambio la configuracion del IDE" para lo que se cachea de ella (la zona de biblioteca,
    # 1.21.4); otra llamada seria otro vigia con otro rearme
    # la clave del IDE en el registro (SOFTWARE\Embarcadero\BDS\<ver>\...) se componia a mano
    # unas 18 veces en cuatro unidades con dos grafias, y dio un bug medido el 9-oct-2026
    # (SysrootsRegistrados); D9 de la auditoria de duplicados, cerrado en la 1.21.4
    ('la clave del IDE en el registro', r'Embarcadero\\+BDS',
     [('Lsp.Discovery.pas', 'ClaveDelIde')],
     'ClaveDelIde (Lsp.Discovery): la raiz, la de una version o una subclave; quien la quiera '
     'absoluta le pone la barra delante'),
    # el numero que adb pone a un nombre mDNS repetido: adb no tiene una orden que lo diga, asi
    # que es gramatica nuestra, UNA; la puerta y la lista del workspace preguntan lo mismo (V223)
    # lo que FMX pinta de un control: FMX no lo da hecho (su UpdateRect es lo que REPINTA, y un TShape lo
    # agranda por su trazo), asi que la regla de su pintado - quien recorta a sus hijos y por su ClipRect -
    # es gramatica nuestra copiada de la suya, UNA (B11 de la 1.28)
    ('quien recorta lo que pinta FMX', r'\bClipChildren\s+or\b[^;]*SmallSizeControl',
     [('FormRender.Fmx.pas', 'LoQuePinta')],
     'LoQuePinta (FormRender.Fmx): la regla de TControl.PaintAndClipChild, con lo que dicen los controles vivos'),
    # las plantillas de la wiki que la ayuda de la 13.2 trae sin resolver ({{#multireplace:...}}): no
    # hay juez que las resuelva aqui (ni el IDE ni el visor de Windows, medido el 8-nov-2026), asi
    # que es gramatica nuestra, UNA, medida contra la 13.1 (25 831 franjas iguales)
    ('las plantillas de la wiki de la ayuda leidas a mano', r"\{\{#",
     [('Lsp.Docs.pas', 'SinPlantillasDeWiki')],
     'SinPlantillasDeWiki (Lsp.Docs): la llama DecodificaEntidades, la puerta del texto de la ayuda'),
    # el codigo de un mensaje de dcc (E2003, F2613, W1036, H2164) en sus DOS formas, las dos del juez: la de
    # msbuild ("error E2003:") y la de dcc cuando msbuild no la clasifico porque dcc corto el principio de
    # la linea ("Error: E2003 "; C3 de la 1.29.2, medido el 13-nov-2026). Nadie las da ya separadas en
    # campos, asi que es gramatica nuestra, UNA: sus lectores preguntan a PosicionDelCodigo
    ('el codigo de un mensaje de dcc leido a mano', r"\[[EFHW]{1,4}\]\\d",
     [('Lsp.BuildRunner.pas', 'PosicionDelCodigo')],
     'PosicionDelCodigo (Lsp.BuildRunner): CodigoDelCompilador, CitaTrasElCodigo y EsMensajeSinClasificar '
     'le preguntan a ella'),
    # que operaciones son LARGAS (las que se apuntan en el registro de las operaciones en curso): cuanto
    # tarda algo no lo dice nadie antes de hacerlo, asi que es gramatica nuestra, UNA (R3 de A22, 1.29.1)
    ('una lista de las operaciones largas', r"'delphi_move',\s*'delphi_delete'",
     [('Lsp.EnCurso.pas', '*')],
     'OPERACIONES_LARGAS (Lsp.EnCurso): la pregunta EmpiezaLlamada, al pasar la puerta'),
    # las propiedades del paquete de Android (APK_*) son de los targets del IDE y ningun proyecto escribe una (0 en
    # ~800 .dproj/.deployproj/.optset, 2-dic-2026): no hay juez de "que propiedad es un destino", asi que la regla
    # es de la casa, UNA, por su prefijo (revisores de la 1.30.1: un <APK_RootDir> vaciaba una carpeta de solo
    # lectura con el Deploy de Android)
    ('el prefijo de las propiedades del paquete de Android a mano', r"(?i)'apk_'",
     [('Lsp.Dproj.pas', '*')],
     'PREFIJO_DEL_PAQUETE_DE_ANDROID y EsDelPaqueteDeAndroid (Lsp.Dproj): HazardScan y set-property le preguntan'),
    # la forma de una ruta de la instalacion del IDE ($(BDS)\..., sin otra macro, sin .. ni escapes): el IDE no
    # dice cual de sus imports es suyo, asi que es gramatica nuestra, UNA. Eran dos (la de los imports en los que se
    # confia y la del recorrido de los targets del IDE), y la segunda no sabia de escapes (revisores de la 1.30.1)
    ('la forma de una ruta de la instalacion del IDE a mano', r"Pos\(\s*'\$\('\s*,\s*\w+\s*,\s*2\s*\)",
     [('Lsp.Dproj.pas', 'EsRutaDeLaInstalacion')],
     'EsRutaDeLaInstalacion (Lsp.Dproj): la preguntan IsStockImport y RecorreTargetsDelIde'),
    # el fuente del IDE que el agente QUISO decir con una ruta que no existe (WS-025): lo que quiso decir no tiene
    # juez, asi que es gramatica nuestra, UNA (el nombre; la carpeta como espacio de nombres; las unidades de la
    # biblioteca que acaban igual). Su forma propia es la carpeta leida como espacio de nombres (revisor del
    # paisaje de la 1.31.1: estaba declarada en su comentario y sin fila)
    ('el fuente que el agente quiso decir, adivinado a mano',
     r"(?:ExtractFileName|TPath\.GetFileName)\(\s*(?:ExtractFileDir|TPath\.GetDirectoryName)\([^;]*\)\)\s*\+\s*'\.'",
     [('Lsp.DesignerMetaGen.pas', 'FuenteDelIdeParecida')],
     'FuenteDelIdeParecida (Lsp.DesignerMetaGen): la preguntan NotaDeFuenteParecida y NoExisteConFuenteParecida, '
     'el "no existe" de las tools que leen'),
    # que tools ya se ponen en fila SOLAS (comparten la fila de msbuild y el test corre en su
    # contenedor): dos de ellas sobre el mismo proyecto esperan su turno, no se niegan (R3, 1.29.1)
    ('una lista de las que se ponen en fila solas', r"'delphi_build',\s*'delphi_test'",
     [('Lsp.EnCurso.pas', '*')],
     'EN_LA_FILA_DEL_BUILD (Lsp.EnCurso): la pregunta EmpiezaLlamada antes de negar con SYS-043'),
    ('el numero de un nombre mDNS de adb leido a mano', r"Pos\(\s*'\)\.'",
     [('Lsp.Settings.pas', 'DispositivoSinNumeroMdns')],
     'DispositivoSinNumeroMdns (Lsp.Settings): lo leen BadDeviceName y AdbTargetAllowed'),
    # lo que Windows contesta no se lee del entorno: con uno recortado, la proteccion desaparecia
    ('una carpeta del sistema leida del entorno',
     r"GetEnvironmentVariable\(\s*'(?:WINDIR|SystemRoot|ProgramFiles[^']*|LOCALAPPDATA|APPDATA)'", [],
     'CarpetasDelSistema, PerfilDelUsuario y DatosDelUsuario (Lsp.Rutas): su API; el entorno, solo en lo que el operador cambia'),
    # una linea de orden con comillas a mano: dos analizadores, dos compositores. EnComillas para
    # el CRT (git, adb, msbuild), ComillasSinEscape para lo que lee la RTL de Delphi y para el
    # programa (V115). Y las operaciones de paclient, cada una con su compositor (V222)
    ('una linea de orden con comillas a mano',
     # (y Arrancar, el del lanzador de remote-run: la linea de su vigia iba a mano; forma 17 de la 1.26)
     r"(?:RunCaptured\w*|RunDetached|RunAdb|CorreStyleConvert|Arrancar)\(.*'[^']*\"|:=\s*'-s\s+\"",
     # el -fo"r.res" de brcc32: una constante, la que siempre se le dio
     [('Mcp.Tools.Styles.pas', 'CompilaRcEnContenedor')],
     'Lsp.ProcessLaunch: EnComillas (CRT) y ComillasSinEscape (RTL de Delphi, y el programa)'),
    # el '--put="?' de Lsp.BuildRunner lee la salida de msbuild: no compone nada
    # (y el plazo, --timeout=: a mano en cuatro sitios de Mcp.Tools.PAServer; forma 18 de la 1.26)
    ('una operacion de paclient compuesta a mano', r"--(?:get|put|Remove|password|timeout)=(?!\"\?)",
     [('Lsp.RemoteRun.pas', 'PaclientGet'), ('Lsp.RemoteRun.pas', 'PaclientPut'),
      ('Lsp.RemoteRun.pas', 'PaclientRemove'), ('Lsp.RemoteRun.pas', 'PaclientPerfilNuevo'),
      ('Lsp.RemoteRun.pas', 'PaclientPlazo')],
     'Lsp.RemoteRun: PaclientGet, PaclientPut, PaclientRemove, PaclientPerfilNuevo y PaclientPlazo'),
    # tres decisiones de jaula sobre el mismo texto, cada una con su lector hasta la 1.24: la raiz
    # mas honda (V174), el juez de un nombre suelto (V178) y una unidad virtual bajo su letra (V171)
    ('la raiz mas honda escrita a mano', r'RutaDentroDe\([^;]*Length\(', [],
     'RaizMasHonda (Lsp.Rutas): la jaula, el confinamiento y RaizQueContiene, cada uno con su forma'),
    ('un nombre suelto juzgado a mano', r'(?:GetFileName|ExtractFileName)\(\s*(\w+)\s*\)\s*<>\s*\1\b', [],
     'EsNombreSueltoEn (Lsp.Pascal): el juez es Windows, y una vista de unidad y una captura lo preguntan'),
    ('una unidad virtual bajo su letra compuesta a mano', r"Copy\(\s*\w+,\s*(?:5|Pos\(':',\s*\w+\)),\s*MaxInt\)",
     [('Lsp.Mascara.pas', 'RutaBajoSuLetra')],
     'RutaBajoSuLetra (Lsp.Mascara): la inversa del enmascarado'),
    # el esquema de una direccion de git: git no tiene una orden que diga como la lee sin
    # conectarse, asi que es gramatica nuestra, UNA y calcada de la suya (url.c is_urlschemechar;
    # el '://' en cualquier sitio, como el strstr de connect.c). La leian dos lectores, uno que
    # pedia letra al principio, y los tres quitaban comillas y blancos que git si recibe (V168)
    ('el esquema de una direccion de git leido a mano', r"Pos\(\s*'://'|\['\+', '-', '\.'\]",
     [('Lsp.Args.pas', 'GitUrlHost'), ('Lsp.Args.pas', 'EsquemaDeDireccion'),
      ('Lsp.Args.pas', 'LargoDeEsquemaGit')],
     'Lsp.Args: LargoDeEsquemaGit (la gramatica), EsquemaDeDireccion y HelperDeDireccion (lo que '
     'git lee de ella) y GitUrlHost (la autoridad, detras del primer :// como git)'),
    # la rama ABSOLUTA de una entrada de sitio (la unidad a secas o la ruta -> GetFullPath, letra,
    # barra final, o rechazada) la tenian ParseRootsList y ParseReadOnlyList cada una (D5 de la
    # auditoria de duplicados, 1.21.4): configuracion + jaula = UN lector. Lsp.Rutas canonicaliza
    # rutas con la misma forma (otra pregunta: no una entrada declarada), y VaultNormalizado es la
    # del VaultPath, que no es un sitio de la jaula. Desde A7 de la 1.35 los tres y otros ~20 que la
    # escribian sin la unidad a secas piden LA forma completa de una ruta (Lsp.NetDrives.RutaPlena)
    ('la rama absoluta de una entrada de sitio', r'GetFullPath\(\s*RaizSiUnidad\(',
     [('Lsp.NetDrives.pas', 'RutaPlena'), ('Lsp.Rutas.pas', '*')],
     'RutaPlena (Lsp.NetDrives), la que piden EntradaAbsolutaDeSitio (Lsp.Settings), VaultNormalizado y '
     'RealPathHasta: la forma con la que la jaula compara se mantiene en UN sitio, no a mano en cada lista'),
    # el significado de old/new (old dado = ancla; con new vacio = linea en blanco) estaba en los dos
    # gemelos y en sus dos tandas, donde ya vivio el bug de occurrence (D7 de la auditoria, 1.21.4)
    ('el significado de old/new', r'HasNew\s*:=\s*\(',
     [('Lsp.Patch.pas', 'SignificadoDeOldNew')],
     'SignificadoDeOldNew (Lsp.Patch): UNA regla para delphi_edit, delphi_textedit y sus tandas'),
    # ...y la escalera de lo que choca con fragment (old, delete, toline, los modos propios), que
    # estaba en ExecutePatch, en TextEditNucleo y en la tanda (D7)
    ('lo que choca con fragment', r"then\s+\w+\s*:=\s*'old'",
     [('Lsp.Patch.pas', 'OtroModoConFragmento')],
     'OtroModoConFragmento (Lsp.Patch): la escalera, con los modos propios de quien llama ya decididos'),
    # la cadena de ancestros por el motor la recorrian tres bucles con su cuenta y su tope (8 o 20):
    # el disenador (NombresHeredados, ClaseDeJuezDeRaiz) y references (D2 de la auditoria, 1.21.4)
    ('la cadena de ancestros por el motor', r'\bAncestroDe\s*\(',
     [('Lsp.Herencia.pas', 'TCadenaPorElMotor.Siguiente')],
     'TCadenaPorElMotor.Siguiente (Lsp.Herencia): EL recorredor, con TOPE_SALTOS; quien recorre decide '
     'que hacer en cada salto, no cuantos dar'),
    # la puerta de escritura del vault (hay vault, se deja escribir, resuelve dentro, no es de
    # gobierno) estaba a mano en append, create y patch (D6 de la auditoria de duplicados, 1.21.4)
    ('la puerta de escritura del vault', r'\bVaultGovernance\s*\(',
     [('Mcp.Tools.Vault.pas', 'VaultEscrituraDenegada')],
     'VaultEscrituraDenegada (Mcp.Tools.Vault): la EscrituraDenegada del vault; la cuarta tool que '
     'escriba la llama, no copia los cuatro pasos'),
    ('vigilar una clave del registro', r'\bRegNotifyChangeKeyValue\s*\(',
     [('Lsp.Discovery.pas', 'ArmaVigia')],
     'ArmaVigia (Lsp.Discovery): VigilaClave abre y arma, CambioLaClave pregunta y rearma; quien cachea '
     'algo del registro del IDE pregunta a su vigia, ni relee por llamada ni cachea para siempre'),
    # los asientos de SDKs y perfiles se pisaban y se borraban sin copia, cada uno con su
    # TRegistry de escribir en Mcp.Tools.PAServer (V10 de la 1.23, 24-oct-2026)
    # un TRegistry.Create sin acceso abre con KEY_ALL_ACCESS (el de la RTL): tambien escribe (H13 de
    # la revision del paisaje de Fable, 26-oct-2026)
    ('escribir el registro', r'\bTRegistry\.Create\s*\([^)]*KEY_(?:WRITE|ALL_ACCESS)|\bTRegistry\.Create\s*(?:;|\(\s*\))|'
                             r'\.DeleteKey\s*\(|'
                             r'\bReg(?:SetValue|DeleteKey|DeleteValue|CreateKey)\w*\s*\(',
     [('Lsp.RegistroDelIde.pas', 'EscribeClaveDelIde'), ('Lsp.RegistroDelIde.pas', 'BorraClaveDelIde'),
      # la clave del propio servicio al instalarlo (la del operador, con permisos de admin)
      ('Lsp.Service.pas', 'TDelphiLspMcpService.ServiceAfterInstall')],
     'EscribeClaveDelIde y BorraClaveDelIde (Lsp.RegistroDelIde): LA puerta del registro del IDE, que exporta '
     'antes lo que pisa o borra (reg.exe) y no reescribe lo que ya dice lo mismo'),
    # el SHA-256 vive en UNA casa, Lsp.ShaCache: Lsp.RemoteRun y Lsp.Changeset montaban su
    # propio THashSHA2, uno leyendo el binario a mano (V84 de la 1.23.1)
    ('el SHA-256 fuera de su casa', r'\bTHashSHA2\b',
     [('Lsp.ShaCache.pas', '*')],
     'Lsp.ShaCache: CachedFileSha256 (el de un fichero, con su cache por fecha y tamano) y Sha256DeBytes '
     '(el de unos bytes, para quien no puede fiarse de esa cache): un THashSHA2 montado a mano es otro '
     'formato de huella y otro lector del disco'),
    # la huella de un fichero en disco (tamano y fecha) se LEE en Lsp.ShaCache y se escribe en UN texto:
    # eran dos lectores de la misma llamada con el enlace al reves (Lsp.TodoONada y DiskStamp) y cinco
    # textos a mano - la caja de paquetes, la cache del estilo, la foto de la carpeta de un test (C30 de
    # la 1.28, 5-nov-2026)
    ('la huella de un fichero fuera de su casa', r'\bGetFileAttributesEx\b',
     [('Lsp.ShaCache.pas', '*'),
      # la fecha de CREACION de lo que se sustituye, para devolversela tras el renombre: no es una huella
      ('Lsp.Puertas.pas', 'SustituyePorRenombre')],
     'Lsp.ShaCache: HuellaDeFichero (tamano y fecha sin abrir el fichero; de un enlace, lo suyo o lo de '
     'detras) y DiskStamp (su texto, el unico: para comparar con otra, o para un nombre con '
     'HuellaParaNombre); otra lectura es otro formato de huella'),
    # LEER la clave del IDE vive en sus lectores (Lsp.Discovery: IdeConfigValue, IdeSubclaves...);
    # Mcp.Tools.PAServer abria la clave a mano dos veces (V83 de la 1.23.1). La fila de
    # escribir el registro, arriba, solo mira escrituras
    ('la clave del IDE leida sin su lector', r'\bClaveDelIde\(',
     [('Lsp.Discovery.pas', '*'),
      # los dos escritores, que componen la clave que exportan antes de tocarla
      ('Lsp.RegistroDelIde.pas', 'EscribeClaveDelIde'), ('Lsp.RegistroDelIde.pas', 'BorraClaveDelIde')],
     'Lsp.Discovery compone la clave del IDE (ClaveDelIde) y la lee (IdeConfigValue, IdeSubclaves, '
     'IdeValoresDeClave...): un TRegistry abierto a mano sobre ella es otro lector, sin el except de un '
     'valor que no es texto'),
    # partir un texto en lineas vive en Lsp.Lineas: habia ~30 troceos a mano con cinco semanticas,
    # casi todos de la SALIDA de un proceso (V87 de la 1.23.1). Los que se quedan, con su porque
    ('partir en lineas a mano', r'\.Split\(\s*\[\s*(?:#13#10|#10|#13|sLineBreak|CRLF)\b',
     [('Lsp.Lineas.pas', 'SplitToLines'),
      # el inverso exacto de su Join(#10) de lineas sin CR: una ultima en blanco es una linea
      ('Lsp.Patch.pas', 'DoEdit'),
      # las lineas como las cuenta TParser, el juez de un form: solo un LF parte
      ('Lsp.DesignerBin.pas', 'ParserDeForm'),
      # transforman texto y lo vuelven a unir byte a byte; el enmascarador parte igual sus dos mitades
      ('Lsp.Docs.pas', 'HtmlATexto'), ('Lsp.Mascara.pas', 'EnmascaraLineas'),
      ('Lsp.Mascara.pas', 'ContenidoTalCual'),
      # la pagina de una salida de git conserva el CR de un diff CRLF: sin el, un cambio de solo
      # finales de linea pareceria vacio
      ('Mcp.Tools.Git.pas', 'PaginaDeSalidaGit'),
      # cuenta las lineas NO vacias de un log (ExcludeEmpty): otra pregunta
      ('Mcp.Tools.Git.pas', 'TDelphiGitTool.ExecuteWithParams'),
      # la cabecera del protocolo LSP: CRLF por su especificacion
      ('Lsp.Transport.Process.pas', 'TLspProcessTransport.ReaderLoop')],
     'LineasDelTexto (las de delphi_read: CRLF, LF y CR suelto son un salto, y el final cierra la ultima) '
     'y SplitToLines (con la fantasma, para volver a unir): un Split a mano por salto es otra semantica - '
     'el CR de un CRLF pegado a la linea, un CR de progreso, una ultima vacia de mas'),
    # escribir la seguridad de un fichero vive en UNA casa, ReclamaDaclHeredada: le da -como UN
    # objeto, SIN propagar (SetFileSecurity, no SetNamedSecurityInfo, que recorreria el arbol)- una
    # DACL protegida con una sola ACE para el dueno; el barrido de la casa la borra (V9 de la 1.23)
    # (la familia entera, tambien la que recorre el arbol -Tree*- y la de los objetos de USER y del
    # nucleo: H13 de la revision del paisaje de Fable, 26-oct-2026)
    ('escribir la seguridad de un objeto',
     r'\b(?:SetFileSecurity|SetNamedSecurityInfo|SetKernelObjectSecurity|SetSecurityInfo|'
     r'TreeSetNamedSecurityInfo|TreeResetNamedSecurityInfo|SetUserObjectSecurity|'
     r'SetPrivateObjectSecurity|NtSetSecurityObject)\w*\s*\(',
     [('Lsp.Guard.pas', 'ReclamaDaclHeredada'),
      # el SDDL del contenedor de delphi_test, otro escritor de seguridad conocido (ya existia)
      ('Lsp.Sandbox.pas', 'PonDescriptor'),
      # el permiso del contenedor sobre la estacion y el escritorio (USER), al lanzarlo
      ('Lsp.Sandbox.pas', 'ActualizaPermisoDeVentanas')],
     'ReclamaDaclHeredada (Lsp.Guard, V9): el reclamo de una carpeta nacida cerrada en la casa, UNA '
     'ACE para el dueno, SIN propagar (SetFileSecurity, no SetNamedSecurityInfo, que recorre el arbol). '
     'Y en Lsp.Sandbox, PonDescriptor (el SDDL del contenedor de delphi_test) y ActualizaPermisoDeVentanas '
     '(su permiso sobre la estacion y el escritorio). Son los tres unicos sitios que escriben la '
     'seguridad de un objeto; uno nuevo se revisa aqui'),
    # H1 (revision del paisaje de Fable, 26-oct-2026): comparar rutas como el
    # SISTEMA DE FICHEROS -ordinal, CompareStringOrdinal/AnsiCompareFileName- vive
    # en UN sitio, RutaDentroDe. StartsText/SameText linguisticos daban por dentro
    # o iguales lo que NTFS distingue (la eszett y "ss", las tres grafias de la
    # "dz") y se leia y escribia fuera de la jaula (medido contra r1222ci)
    ('comparar rutas como el sistema de ficheros',
     r'\b(?:AnsiCompareFileName|CompareStringOrdinal)\w*\s*\(',
     [('Lsp.Rutas.pas', 'RutaDentroDe'), ('Lsp.Rutas.pas', 'TListaDeRutas.CompareStrings')],
     'RutaDentroDe (Lsp.Rutas, H1): el "dentro de o es" de dos rutas por la '
     'comparacion ORDINAL del sistema de ficheros (AnsiCompareFileName con '
     'CheckVolumeCase=False = CompareStringOrdinal, el motor de SameFileName). '
     'La IGUALDAD de rutas es SameFileName (RTL) y contra una lista RutaEnLista, '
     'las dos por el mismo motor; el prefijo, aqui. StartsText/SameText pliegan '
     'con el locale y daban por dentro o iguales lo que NTFS separa: se leia y '
     'escribia fuera de la jaula (medido contra r1222ci). Y el ORDEN de una lista '
     'de rutas, TListaDeRutas: un TStringList ordenado comparaba con el locale y '
     'juntaba dos rutas que el disco separa (2-nov-2026, R15)'),
    # V118 (28-oct-2026): el valor de las macros RESERVADAS de msbuild que
    # dependen del proyecto y del fichero lo da UN lector,
    # MacrosReservadasDeMsbuild ('Nombre=valor'). Tres tablas las imitaban por
    # separado (ResolveImportPath, ExpandOutputMacros y la tabla de BuildRunner)
    # y derivaron: $(ProjectDir) en un Import importaba fuera de la jaula y
    # $(MSBuildThisFileDirectory) de un .targets de otra carpeta leia fuera (A y
    # D, medido contra V154); $(ProjectDir) NO entra (no reservada, no verificable)
    ('las macros reservadas de msbuild, en un lector',
     r"'(?:MSBuildProjectDirectory|MSBuildThisFileDirectory|MSBuildProjectName|SanitizedProjectName)='",
     [('Lsp.Dproj.pas', 'MacrosReservadasDeMsbuild')],
     'MacrosReservadasDeMsbuild (Lsp.Dproj, V118): EL lector del valor de las '
     'macros reservadas de msbuild, constantes en la cadena de Import salvo '
     'MSBuildThisFileDirectory, que sigue al fichero del valor. Lo usan '
     'ResolveImportPath, ExpandOutputMacros y la tabla de Lsp.BuildRunner; nadie '
     'arma esas parejas a mano. $(ProjectDir) NO entra: no es reservada y es no '
     'verificable (V118, medido el 28-oct-2026)'),
    # ...y su forma ESCRITA a mano, la que esa fila no veia (V81 de la 1.23.1): dos
    # rutas pasadas a minusculas y comparadas por prefijo. ToLower lleva el signo
    # Kelvin (U+212A) a 'k' y NTFS no: IncludeFor escribia 'U.pas' de una unidad de
    # otra carpeta y RelToRoot quitaba una raiz que no era la suya (medido). Un
    # prefijo de TEXTO contra un literal ('file:///') no es esto
    ('un "dentro de" de dos rutas por texto',
     r'\.ToLower\.StartsWith\(\s*[\w.\[\]()]+\.ToLower\s*\)|LowerCase\([^)]*\)\.StartsWith\(\s*LowerCase\(|'
     r'\.ToUpper\.StartsWith\(\s*[\w.]+\.ToUpper|\bSinMayusculas\([^)]*\)\.StartsWith\(\s*SinMayusculas\(',
     [],
     'RutaDentroDe (Lsp.Rutas): el "dentro de" de dos rutas es el del sistema de ficheros; '
     'IncludeFor y RelToRoot lo hacian con .ToLower.StartsWith (V81 de la 1.23.1)'),
    # ...y el TROZO de una ruta bajo una carpeta, cortado a mano por el largo de la carpeta (V106
    # de la 1.23.1): diecinueve cortes en trece unidades, y dos juzgaban en la forma larga y
    # cortaban la cruda. Por la forma (el envoltorio de la barra) y por los nombres de carpeta de
    # la casa; el nombre de un COMPONENTE bajo su raiz (ARaiz.Name) no es una ruta
    ('el trozo de una ruta bajo una carpeta a mano',
     r'(?:\.Substring\(|\bCopy\(\s*[\w.\[\]]+\s*,)\s*Length\(\s*(?:'
     r'(?:IncludeTrailingPathDelimiter|SinBarraFinal|PrefijoSinBarra)\s*\(|'
     r'(?:A?Base|A?Root|A?Raiz\w*|A?Dir|Folder|Origen|A?Viejos?(?:\[\w+\])?|A?Nuevos?(?:\[\w+\])?|'
     r'MejorReal|Shared|Carpeta)\s*\))',
     [],
     'TrozoBajo y RutaTrasladada (Lsp.Rutas): el juez y el corte del MISMO texto. Con un valor en 8.3, '
     'MOVE-021 decia que la lib movida estaba en su carpeta, sin el \\lib (medido)'),
    # ...y el filtro de lo que no es codigo, a mano detras de un paseo (V114 de la 1.23.1): nueve
    # lectores recorrian el arbol y filtraban despues con SkipBajoLaRaiz, y dos lo olvidaron - el
    # proyecto de una unidad era la copia del dia de la papelera, y discover juzgaba la ruta
    # ABSOLUTA (SkipIdeArtifacts(F)): un antepasado llamado Release lo escondia todo. Casas: el
    # paseo de codigo, quien CUENTA lo escondido (delphi_projects) y quien juzga UN fichero (upload)
    ('el filtro de lo que no es codigo de un paseo a mano',
     r'\bSkipBajoLaRaiz\(|\bSkipIdeArtifacts\(\s*\w+\s*\)',
     [('Lsp.References.pas', 'WalkBajoLaRaiz'),
      ('Mcp.Tools.Workspace.pas', 'TDelphiProjectsTool.ExecuteWithParams'),
      ('Mcp.Tools.Workspace.pas', 'SubirNucleo')],
     'WalkBajoLaRaiz (Lsp.References): WalkFiles sin ENTRAR en lo que SkipBajoLaRaiz salta bajo la raiz; '
     'tras un remove-unit, el proyecto de una unidad era la copia del dia de la papelera (V114, medido)'),
    # ...y los StyleLookup de un form (V123 de la 1.23.1): la nota del disenador y delphi_styles lint
    # los leian cada uno por su lado y solo la nota sabia de un StyleBook: el lint daba por falta un
    # lookup del StyleBook del form, y la nota decia "the form has no StyleBook" de uno con
    # StyleBook = DM.StyleBook1 (medido)
    ('un StyleLookup de un form leido a mano', r"\bSameText\(\s*\w+\s*,\s*'StyleLookup'\s*\)",
     # PistaDeEstilo (D8 de la 1.29.3) no lee ningun form: compara el NOMBRE de la propiedad que pide el agente
     # (set, insert, la linea del lint) para decir como seguir cuando no existe. Es el tema de la pista, no un
     # juez que imitar: generalizarla a 'lo que publica un TStyledControl' la daria tambien de Text, falsa
     [('Lsp.Styles.pas', 'LookupsDeForm'), ('Lsp.DesignerMeta.pas', 'PistaDeEstilo')],
     'LookupsDeForm (Lsp.Styles): los StyleLookup con valor de un form, y si toma sus estilos de un StyleBook '
     'que no se lee (el suyo, el de otro form, el de su ancestro); lo juzgan la nota DSGN-175 y el lint'),
    # ...y la CLAVE de una ruta real escrita a mano (V82 de la 1.23.1): los tres recorredores de
    # Lsp.Guard guardaban LowerCase(RealPath(..)) en un TStringList sin mayusculas, que compara con
    # el locale y daba ss y la eszett por la misma: WalkFiles se saltaba la segunda carpeta y
    # CopiaArbol no la copiaba (medido). La clave es ClaveDeRuta, en un TDictionary
    ('la clave de una ruta real a mano',
     r'\b(?:(?:Ansi)?(?:Lower|Upper)Case|SinMayusculas)\(\s*(?:SinBarraFinal\(\s*)?RealPath\(|'
     r'\bRealPath\([^()]*\)\)?\.To(?:Lower|Upper)\b',
     [],
     'ClaveDeRuta (Lsp.Rutas): la clave que junta lo que junta el disco (las mayusculas invariantes), '
     'comparada exacta; un LowerCase separa la ene de su mayuscula y un TStringList sin mayusculas junta '
     'ss y la eszett (V82 de la 1.23.1)'),
    # ...y la de una UNIDAD de la biblioteca (V98 de la 1.23.1): el escritor (UnidadesDeLaBiblioteca)
    # las guardaba con LowerCase y cuatro lectores las buscaban con .ToLower, que lleva el casing del
    # idioma: con el turco, IOUtils no casaba con System.IOUtils y volvia el E2004 de V79
    ('buscar en la lista de la biblioteca a mano', r'\bBinarySearch<string>\(\s*\w*(?:Unidades|Biblioteca)\b',
     [('Lsp.Discovery.pas', 'EnLaBiblioteca')],
     'EnLaBiblioteca (Lsp.Discovery): busca por la MISMA clave con la que UnidadesDeLaBiblioteca escribe '
     '(ClaveDeIdentificador, sin el idioma del usuario); una busqueda a mano monta otra clave'),
    # la peticion al ayudante de render vive en su nombrador (V102 de la 1.23.1): el conversor de V71
    # la componia a mano y salia sin la version del IDE
    ('una peticion de render compuesta a mano', r'\bDefault\(\s*TPeticionRender\s*\)',
     # DaSusClasesAlContenedor: la pregunta de la caja no lleva form ni IDE, no hay nada comun que poner
     [('Lsp.FormRender.pas', 'PeticionDeRender'), ('Lsp.FormRender.pas', 'DaSusClasesAlContenedor')],
     'PeticionDeRender (Lsp.FormRender): lo comun de una peticion al ayudante - framework, ruta, la version '
     'del IDE, la raiz -; quien la usa anade lo suyo (Salida, Convierte...)'),
    # que es una unidad en una carpeta que dcc mira: la biblioteca y, desde V107 de la 1.23.1, la
    # carpeta y el search path del proyecto (el juez de V79 no los miraba y adduses decia que
    # Graphics era Vcl.Graphics con un Graphics.pas al lado del .dpr)
    # ...y TODA ruta con el pliegue del idioma (V105 de la 1.23.1, la clase de V82 ampliada): unos 100
    # sitios guardaban o comparaban rutas con .ToLower (LCMAP_LINGUISTIC_CASING: en turco la I es la i
    # sin punto y __DELPHI-PATCH no era la papelera; en es-ES la I con punto es la i y el signo Kelvin
    # la k, que NTFS separa), AnsiLowerCase, MatchText/IndexText o AnsiSameText. Gramatica PROPIA y
    # declarada (no hay juez de "esta variable es una ruta"): por el NOMBRE de lo que se pliega. Las
    # casas son las que se quedan a proposito, cada una con su razon en el fuente
    ('una ruta con el pliegue del idioma',
     r'\bAnsi(?:Lower|Upper)Case\(|\b\w*(?:Path|Ruta|Dir|Carpeta|Fichero|File|Full|Dproj)\w*(?:\.Trim)?\.ToLower\b|'
     r'\bSinMayusculas\(\s*\w*(?:Path|Ruta|Dir|Carpeta|Fichero|File|Full|Dproj)\w*(?:\.Trim)?\s*\)|'
     r'\b(?:MatchText|IndexText|AnsiSameText)\(\s*\w*(?:Path|Ruta|Dir|Carpeta|Fichero|Full)\w*\s*,',
     [('Lsp.Casa.pas', 'ClaveDeCarpeta'),         # nombra el mutex y la marca de los contenedores
      ('Lsp.Casa.pas', 'NombreSinChoques'),       # un NOMBRE (workspace, perfil) en un fichero: era CarpetaDeWorkspace
      ('Lsp.DesignerMeta.pas', 'MetaTable'),      # nuestros ficheros de tablas, releidos por su nombre
      ('Lsp.DesignerMetaGen.pas', 'HuellaDeCarpetas')],  # una huella, no una comparacion
     'los jueces del disco (Lsp.Rutas): SameFileName la igualdad, RutaEnLista una lista, RutaDentroDe el '
     '"dentro de" y ClaveDeRuta la clave de un diccionario o de un hash (V105 de la 1.23.1)'),
    # ...y la forma de esa clave, escrita en un sitio mas a proposito: Lsp.ShaCache la comparten los
    # renderizadores, que no llevan Lsp.Rutas ni lo que arrastra (V105)
    ('la clave de una ruta del disco a mano', r'\.ToUpperInvariant\b',
     [('Lsp.Rutas.pas', 'ClaveDeRuta'), ('Lsp.ShaCache.pas', 'CachedFileSha256')],
     'ClaveDeRuta (Lsp.Rutas): las mayusculas invariantes son la clave de una ruta; escrita a mano en otro '
     'sitio se separa de la que leen los demas'),
    # ...y lo que NO es una ruta (V108 de la 1.23.1): .ToLower y .ToUpper llevan el casing del idioma del
    # usuario (medido con LCMapStringEx: en turco INIT no era init, una busqueda de items no encontraba
    # Items y TEdit.ToUpper era TED<I con punto>T). Ni uno en src: lo que no es una ruta va por
    # SinMayusculas (Lsp.Pascal), una ruta por ClaveDeRuta, y un nombre ASCII por LowerCase/UpperCase
    ('el pliegue del idioma a mano', r'\.To(?:Lower|Upper)\b', [],
     'SinMayusculas (Lsp.Pascal) para lo que no es una ruta, ClaveDeRuta (Lsp.Rutas) para una ruta: .ToLower '
     'y .ToUpper llevan el casing del idioma del usuario (V108 de la 1.23.1)'),
    ('el pliegue invariante a mano', r'\.ToLowerInvariant\b',
     [('Lsp.Pascal.pas', 'SinMayusculas'),
      ('Lsp.Styles.pas', 'ClaveDeEstilo')],  # el de FMX.Types, que indexa StyleName.ToLowerInvariant
     'SinMayusculas (Lsp.Pascal): EL pliegue de lo que no es una ruta; escrito a mano en otro sitio se '
     'separa de el en cuanto uno de los dos cambie'),
    ('las unidades de una carpeta a mano', r"'\.dcu'.*'\.pas'|'\.pas'.*'\.dcu'",
     [('Lsp.Discovery.pas', 'UnidadesEnCarpetas')],
     'UnidadesEnCarpetas (Lsp.Discovery): los .dcu y .pas de una carpeta, por la clave con que se buscan '
     '(ClaveDeIdentificador), sin bajar a subcarpetas: lo que dcc encuentra por su nombre'),
    # la linea "  Could not capture: <motivo>" del nodo estaba a mano en cinco sitios y la sexta
    # salida (NODE-028, sin bus de sesion) no la llevaba: el servidor decia DESK-018 "el nodo no
    # dijo por que" (C13 de los revisores de la 1.19.0; V26 de la 1.23, 24-oct-2026)
    ('la linea de fallo del nodo', r'\bNODO_NO_PUDE\b',
     [('McpDesktopNode.dpr', 'NoPude'),            # EL escritor
      ('Lsp.RemoteRun.pas', 'MotivoDelNodo')],     # EL lector
     'NoPude (McpDesktopNode): toda salida del nodo que no pudo escribe su motivo con la marca que lee '
     'MotivoDelNodo; la que no la lleve, el servidor la cuenta como un nodo que no dijo por que'),
    # ...y su codigo de Windows detras (V85 de la 1.23.1; fila desde V106): UN escritor y UN lector
    ('el codigo de Windows del nodo', r'\bNODO_CODIGO_WIN\b',
     [('McpDesktopNode.dpr', 'NoPude'),            # EL escritor
      ('Lsp.RemoteRun.pas', 'CapturaDenegada')],   # EL lector
     'NoPude (McpDesktopNode) lo escribe detras del motivo y CapturaDenegada lo juzga'),
    # una linea de la salida del nodo leida a mano (V106 de la 1.23.1): cada lector la leia a su
    # manera (Trim, TrimLeft, Contains) y la cabecera de las ventanas se buscaba con Contains, que
    # tomaba por ella una ventana con la marca en su titulo
    ('una linea del nodo leida a mano',
     r'\.(?:StartsWith|EndsWith|Contains)\(\s*NODO_(?:NO_PUDE|CODIGO_WIN|CAPTURA|VENTANAS|VENTANA)\b',
     [('Lsp.RemoteRun.pas', 'EsCabeceraDeVentanas')],
     'LineaDelNodo y EsCabeceraDeVentanas (Lsp.RemoteRun): la marca y su valor, sin blancos'),
    ('la forma de los atomos del RTL', r"'(?:ControlOfs|WndProcPtr|FIREMONKEY%|Delphi%\.8X)'",
     [('Lsp.AtomosRtl.pas', '*')],
     'Lsp.AtomosRtl: los atomos globales que deja un proceso VCL/FMX muerto sin finalizar (llena la tabla, '
     'Windows no arranca ningun proceso: 0xC0000142); lo que matamos, lo limpiamos ahi'),
    ('la propiedad que elige las partes de un componente', r"EndsWith\('ClassName'",
     [('Lsp.FormRender.pas', 'PartesDeClaseNoInstalada')],
     'PartesDeClaseNoInstalada (Lsp.FormRender): lo saltado bajo las partes de una clase que la tabla '
     'no tiene no se confirma (DSGN-154/163)'),
    ('el argumento de una llamada a Register* leido a mano', r"\\s\*\\\(\(\.\*\?\)\\\)\\s\*;",
     [('Lsp.DesignerMetaGen.pas', 'NombresRegistrados')],
     'NombresRegistrados (Lsp.DesignerMetaGen): EL lector del argumento de una llamada Register* '
     '(RegistradosEnPaleta y RegistradasAlEjecutar solo le dan el nombre de la rutina)'),
    ('un .rc leido a mano', r"'[^']*(?i:rcdata|rcinclude|#include)[^']*'",
     # (y el tipo por defecto de un recurso de add-resource, el que pone el IDE en Resources and Images,
     # medido el 18-dic-2026: un literal, en su nucleo; W24 de la 1.35)
     [('Lsp.Styles.pas', 'LeeRc'), ('Lsp.ProjectUnits.pas', 'AddProjectResourceNucleo')],
     'LeeRc (Lsp.Styles): EL lector del .rc, por tokens como brcc32; la segunda barrera y el lint le '
     'preguntan (la puerta es brcc32 en su contenedor)'),
    ('el recorrido del parser con sus lineas', r'\.SourceLine\b',
     [('Lsp.DesignerBin.pas', 'LineaQueElParserLeeDistinta')],
     'LineaQueElParserLeeDistinta: EL juez de la forma de las lineas de un form, el recorrido de '
     'ObjectTextToBinary con el TParser del IDE; otro recorrido seria otro juez'),
    ('un literal de form leido a mano',
     r"Trim\(\s*\[\s*''''\s*\]\s*\)|StartsWith\(\s*''''\s*\)\s*and\s*[\w.]+\.EndsWith\(\s*''''\s*\)", [],
     'LeeLiteralDeForm / NombreDeValor (Lsp.DesignerBin): .Trim([\'\'\'\']) en los estilos y las comillas '
     'quitadas a mano en el renombrado no leian ni #N ni trozos (revision de la 1.17.0; P5)'),
    # sin casa desde el 18-oct-2026: la regex de EsNumeroDeForm / EsEnteroDeForm (la de
    # ValidStyleValue y la del entero del juez eran copias, y aceptaron -$FF; segunda
    # revision de la 1.17.0) no veia los sufijos con que el IDE escribe un TDate, un Single o
    # un Currency (DSGN-092 en un 41500.5d que se escribe por codigo; lote 3 del censo)
    ('la gramatica de un numero de un form', r"\\d\+\(\?:\\\.\\d\+\)\?|\\\$\[0-9A-Fa-f\]\+", [],
     'TipoDeValorDeForm (Lsp.DesignerBin): el parser del IDE y el tipo con que deja el valor; '
     'EsNumeroDeForm, EsEnteroDeForm y EsNumeroDeFloat le preguntan'),
    ('una linea de propiedad de un form compuesta a mano',
     r"'\s+[A-Za-z_][\w.]*\s+=\s+'\s*\+|\b\w*Prop\w*\s*\+\s*' = '\s*\+", [],
     'LineasDePropiedad (Lsp.DesignerBin): Prop = valor, y sus trozos en las lineas de debajo como el IDE '
     '(revision de la 1.17.0; la plantilla del frame FMX, 2.3 de la 1.18.0)'),
    # (con el juego en cualquier orden: uno que empezaba por la comilla se le escapaba, C1-3 de la 1.28)
    # (F6 del cierre de la 1.34: P.Valor[1] se le escapaba - \w no ve el punto - en Lsp.Styles)
    ('un valor de bloque preguntado a mano', r"CharInSet\(\s*[\w.]+\[1\]\s*,\s*\[[^\]]*'[(<{]'",
     [('Lsp.DesignerBin.pas', 'EsValorDeBloque')],
     'EsValorDeBloque: una lista, un bloque binario o una coleccion (2.3 de la 1.18.0: tres a mano)'),
    ('la regex de una linea de propiedad', r"PATRON_IDENT_PUNTOS\s*\+\s*'\)\\s\*=",
     [('Lsp.DesignerBin.pas', 'RegexDeLineaDePropiedad'),
      # la linea de un EVENTO: otra pregunta (su valor es un identificador, o nada), sobre lineas que el
      # recorrido ya dio por propiedades; con puntos desde la 1.37 (EditLabel.OnClick, B1)
      ('Lsp.DesignerBinding.pas', '*')],
     'RegexDeLineaDePropiedad (de LineaDePropiedad): PropRaw de layout tenia su copia literal y tomaba un '
     'item de una coleccion por una propiedad del objeto (P2 de la segunda revision de la 1.17.0); desde la '
     '1.35 el literal vive en la fabrica que la compila (LineasDeForm la compila una vez por recorrido)'),
    ('binario por el primer byte', r"\[\s*0\s*\]\s*=\s*\$FF\b",
     [('Lsp.DesignerForma.pas', 'DesignerShapeOf'),
      # el BOM de UTF-16 LE (FF FE): la otra pregunta, la de la codificacion
      ('Lsp.Codificacion.pas', 'KindDeBom')],
     'DesignerShapeOf: solo $FF tambien es el BOM de un texto UTF-16 LE; IsBinaryStyle era la quinta copia '
     'del fallo del 24-sep (P3 de la segunda revision de la 1.17.0)'),
    ('la distancia de edicion', r"Min\s*\(\s*Min\s*\(", [('Lsp.Pascal.pas', 'EditDistance')],
     'EditDistance (Lsp.Pascal): vivia dentro de delphi_help (1.17.0)'),
    ('el mas parecido', r"\bEditDistance\s*\(",
     [('Lsp.Pascal.pas', 'ElMasParecido'),
      # OTRA pregunta: la lista de los nombres a dos letras o menos
      ('Mcp.Tools.Help.pas', 'OneTool')],
     'ElMasParecido (Lsp.Pascal): el UNICO a la menor distancia; delphi_help tenia su copia (revision de '
     'la 1.17.0)'),
    ('convertir un designer con la RTL',
     r"\b(?:Object(?:Resource|Binary)ToText|ObjectTextTo(?:Resource|Binary))\s*\(|\.ReadResHeader\b",
     [('Lsp.DesignerForma.pas', 'DesignerAFlujo'), ('Lsp.DesignerForma.pas', 'DesignerBinarioATexto'),
      ('Lsp.DesignerForma.pas', 'DesignerTextoARecurso')],
     'DesignerAFlujo / DesignerBinarioATexto / DesignerTextoARecurso (Lsp.DesignerForma): el servidor y el '
     'renderizador convertian cada uno con su llamada a la RTL (P10 de la segunda revision de la 1.17.0)'),
    # ...y ese conversor lo corre SOLO un proceso de 32 bits, el ayudante: el
    # servidor se lo pide (V71 de la 1.23.1)
    ('el conversor de forms fuera del ayudante de 32 bits',
     r"\bDesignerBinarioATexto\s*\(|\bDesignerTextoARecurso\s*\(",
     [('FormRender.Comun.pas', 'Cabecera'), ('FormRender.Comun.pas', 'EscribeComoElIde'),
      ('FormRender.Comun.pas', 'ConvierteComoElIde')],
     'ConversionDelIde (Lsp.FormRender): en el servidor, Win64, Extended es Double y un flotante convertido '
     'salia con otras cifras - to-text con 17 decimales, to-binary con otros bytes (V71, medido con '
     'convert.exe el 27-oct-2026)'),
    ('la clave del nombre de un estilo',
     r"\.StyleName\.ToLower|\bSinMayusculas\(\s*[\w.\[\]]*\.StyleName\s*\)|SameText\(\s*[\w.\[\]]*\.StyleName\b", [],
     'ClaveDeEstilo (Lsp.Styles), la de FMX: ToLowerInvariant (P7 de la segunda revision de la 1.17.0: '
     'SameText en FindStyle y Child, ToLower en el lint)'),
    ('la cadena de clases de la tabla', r"\bPadres\.TryGetValue\s*\(",
     [('Lsp.DesignerMeta.pas', 'TMetaTable.CadenaDe'),
      # OTRO Padres: los hijos de cada clase, en el generador
      ('Lsp.DesignerMetaGen.pas', 'TGenerador.ResuelveAyudantes')],
     'TMetaTable.CadenaDe: la cadena de una clase hasta su raiz, con su tope (revision de la 1.17.0: '
     'cada pregunta de la tabla la recorria a mano)'),
    ('el designer de una unidad', r"(?:ChangeExtension|ChangeFileExt)\s*\([^;]*'\.(?:dfm|fmx)'\)", [],
     'DesignersDeUnidad (Lsp.JuicioDeForms), la inversa de UnidadDeDesigner (2.2 de la 1.18.0: cinco a mano), '
     'y DesignerDeUnidad, el de un marco por ExtDelDesigner (B19 de la 1.35: Lsp.Scaffold, unas quince)'),
    ('las extensiones de un proyecto a mano', r"\[\s*'\.dp(?:r|k|roj)'(?:\s*,\s*'\.dp(?:r|k|roj)')+\s*\]",
     [('Lsp.Dproj.pas', 'EsFuentePrincipal')],
     'EsFuentePrincipal (.dpr/.dpk) y EsProyectoOSuFuente (.dproj o su fuente principal), junto a '
     'DprojDe/DprDe: eran seis listas de \"proyecto\" y cinco de \"fuente principal\" a mano, y la de delphi_test dejaba fuera el '
     '.dpk mientras su negativa lo daba por bueno (R1 de Fable, depuracion de la 1.23)'),
    ('el binario de Android en el apk compuesto a mano', r"'lib'\s*\+[^;]*'\.so'",
     # el enlazador busca el nombre de DESARROLLO de una libreria (-lz -> libz.so): otra regla, la de ld
     [('Lsp.Dproj.pas', 'LibreriaDelApk'), ('Lsp.BuildRunner.pas', 'CompletaEnlacesDev')],
     'LibreriaDelApk, lib<proyecto>.so como los targets ($(DllPlatformPrefix)$(MSBuildProjectName).so); lo '
     'que deja el build es NombreDelBinario (con OutputExt, lib<p>.<ext>, medido). Lo componian a mano el '
     'manifiesto de Android y ResolveBuildOutput (R11 de Fable, depuracion de la 1.23)'),
    ('el .dproj compuesto a mano', r"\+\s*'\.dproj'", [],
     'DprojDe tambien para el que se crea (revision de la 1.17.0: Scaffold y ResolveProjectPair lo '
     'componian con + \'.dproj\')'),
    ('la unidad de un form', r"(?:ChangeExtension|ChangeFileExt)\s*\([^;]*'\.?pas'\s*\)",
     [('Lsp.DesignerForma.pas', 'UnidadDeDesigner')],
     'UnidadDeDesigner (revision de la 1.17.0: cuatro a mano, uno en el renderizador)'),
    ('la forma de un designer', r'\bTestStreamFormat\s*\(',
     # SI es el juez de otra pregunta: si el lector de forms del IDE toma un designer de
     # texto por texto - el del "Invalid stream format" al reabrir un .dfm en UTF-16 o
     # UTF-32 (medido el 24-oct-2026, A28 de la 1.23) -, en UNA casa
     [('Lsp.DesignerForma.pas', 'ElIdeNoLoTomaPorForm')],
     'DesignerShapeOf / DesignerAFlujo (Lsp.DesignerForma): TestStreamFormat llama binario al texto '
     'UTF-16 y no salta la cabecera del recurso (preview de un .dfm binario, revision de la 1.17.0); '
     'si el IDE lo carga como form, ElIdeNoLoTomaPorForm'),
    ('leer la linea de objeto de un form',
     r"object\|inherited\|inline|'[^']*\^(?:\\s\*)?\(?(?:\?i\))?(?:object|inherited|inline)\b"
     r"|StartsWith\(\s*'(?:object|inherited|inline)\b",
     [('Lsp.DesignerForma.pas', 'RegexDeLineaDeObjeto')],
     'LineaDeObjeto (1.12.0: seis regex; la septima, la del renderizador, en la revision de la 1.17.0; '
     'la octava, una sola palabra, en layout: 2.3 de la 1.18.0)'),
    ('el literal de cadena de un form a mano', r"\w = '''\s*\+|SetProp\([^;]*'''", [],
     'TrozosDeLiteral / LineasDePropiedad (revision de la 1.17.0: el StyleName de delphi_styles se '
     'escribia entre comillas a mano, sin #N ni trozos)'),
    ('el exe de un renderizador de forms', r"'DelphiFormRender",
     [('Lsp.FormRender.pas', 'FormRenderExe')],
     'FormRenderExe (1.17.0, delphi_designer preview): el nombre del ayudante se compone en UN sitio'),
    # ...y su gemela del conversor de estilos: la caja de los contenedores lo copiaba por su literal
    # mientras CorreStyleConvert lo lanza por el nombre de StyleConverterExe (C1 del cierre de la 1.26)
    ('el exe del conversor de estilos', r"'DelphiStyleConvert",
     [('Lsp.Styles.pas', 'NombreDelConversor')],
     'NombreDelConversor (Lsp.Styles): el nombre del conversor en UN sitio, el que lanza y el que se copia'),
    # lo que un programa Delphi recibe por ParamStr, juzgado a mano: cuatro copias de la comilla, y ninguna miraba
    # el vacio que GetParamStr se salta (C7 del cierre de la 1.26)
    ('lo que recibe ParamStr juzgado a mano', r"\.Contains\(\s*(?:'\"'|#34)\s*\)",
     [('Lsp.ProcessLaunch.pas', 'LlegaAParamStr')],
     'LlegaAParamStr (Lsp.ProcessLaunch): EL juez de un argumento para un programa Delphi, junto a ComillasSinEscape'),
    # una linea de un fichero citada en una respuesta sin su corte: el lint de tablas, lo que salto el ayudante, la
    # clase de un insert, el aviso de rename y la posicion fuera de su linea la citaban entera, y ExtractoDeLinea la
    # cortaba sin decirlo (C15 del cierre de la 1.26). El eco del ancla de un bloque (ApplyBlockEdit) es texto del
    # agente, no de un fichero
    ('una linea citada sin su corte', r"(?:\bMsg(?:Fmt)?\(|^\s*\[).*\b\w*(?:Lines|Lineas)\[[^\]]+\]\.Trim\b",
     [('Lsp.Patch.pas', 'ApplyBlockEdit')],
     'ExtractoDeLinea / LineaCitada (Lsp.Listas): LA cita de una linea en una respuesta, cortada y diciendolo'),
    # ---- C11 del revisor del paisaje del cierre de la 1.26: formatos que ninguna regla miraba
    # una macro $(X) sustituida a mano. Los expansores eran DOS, deuda declarada (ExpandIdeMacros, cuatro pasadas, y
    # ExpandeReservadas, una), mas el $(ATag) de EffectiveProperty, y sustituian par a par volviendo a mirar lo
    # insertado; msbuild no lo mira (medido el 3-nov-2026). Ahora es UNO, sin Replace: la deuda, en cero (C17)
    # (el primer argumento puede llevar comas, una llamada: con [^,]+ se escapaba el de DestinoDeDespliegue,
    # D8 del revisor del paisaje de la 1.28)
    ('una macro sustituida a mano', r"\.Replace\(\s*'\$\(|StringReplace\([^;]*?,\s*'\$\(",
     [],
     'ExpandeMacros (Lsp.Dproj): EL expansor de $(X), una pasada, lo insertado no se vuelve a mirar'),
    # un $(X) recorrido a mano: eran seis recorridos y dos recortaban el nombre, que msbuild no recorta, aunque la
    # puerta ya lo sabia (H12 de la 1.22): un grupo con '$( Config )'=='' que msbuild aplica se daba por no aplicado
    # y la puerta no juzgaba lo que pone (C18 del cierre de la 1.26, medido con msbuild). HazardScan busca funciones
    # de propiedad con blancos delante del '[': mas estricto, a proposito
    ('un $(X) recorrido a mano', r"\w+\s*:=\s*Pos\(\s*'\$\('",
     [('Lsp.Dproj.pas', 'RecorreMacros'), ('Lsp.Dproj.pas', 'HazardScan')],
     'RecorreMacros (Lsp.Dproj): LA gramatica de $(Nombre), el nombre tal cual, una pasada'),
    # la autorizacion de X de una sesion Wayland: la mascara de su fichero vive en el nodo, con su texto
    ('la autorizacion de X de Wayland a mano', r"mutter-Xwaylandauth",
     [('Mld.Sesion.pas', '*'), ('Mld.Textos.pas', '*')],
     'MASCARA_XWAYLANDAUTH (Mld.Sesion): el fichero de la autorizacion por su mascara'),
    # la cuenta del servidor la dice Windows por el SID del proceso, nunca el entorno, que pone quien arranca el
    # proceso (formas 13 y 19 de la 1.26)
    ('la cuenta leida del entorno', r"'USER(?:NAME|DOMAIN)'", [],
     'NombreDeEstaCuenta y SidDelProceso (Lsp.Sandbox): la cuenta por Windows'),
    ('el texto del nodo codificado a mano', r"'%2[25]'",
     [('Lsp.TextoDelNodo.pas', 'TextoParaElNodo'), ('Lsp.TextoDelNodo.pas', 'TextoDelServidor')],
     'TextoParaElNodo y su inversa TextoDelServidor (Lsp.TextoDelNodo)'),
    # la primera y la ultima linea de un trabajo del lanzador: viven en NodeProtocolo.inc, que esta regla no recorre
    ('las lineas del lanzador a mano', r"'___(?:RC|ENV)='", [],
     'JOB_RC y JOB_ENV (NodeProtocolo.inc, src\\DesktopNode)'),
    # un texto como lo escribe el codificador JSON: JsonEsc (Lsp.RemoteRun) estaba muerto y la peticion de
    # completion lo hacia en linea
    ('un texto a JSON a mano', r"\b(?!Result\b)\w+\s*:=\s*TJSONString\.Create\(",
     [('Lsp.Json.pas', 'TextoEnJson')],
     'TextoEnJson (Lsp.Json): un texto como lo escribe el codificador JSON de la casa'),
    ('el SID del proceso a mano', r"\bGetTokenInformation\s*\(",
     [('Lsp.Sandbox.pas', 'SidDelProceso')],
     'SidDelProceso (Lsp.Sandbox): la identidad del proceso, por su token'),
    # un JSON leido a mano: 'ParseJSONValue(...) as TJSONObject' caia con un array (ronda 16) y estaba otra vez en
    # upload; el enmascarador recorre cualquier valor
    ('un JSON leido a mano', r"\bParseJSONValue\s*\(",
     # (1.29: el parseo de un valor cualquiera, ValorJson, es el de ObjetoJson y el del cuerpo de delphi_api)
     [('Lsp.Json.pas', 'ValorJson'), ('Lsp.Json.pas', 'ListaJson'), ('Lsp.Json.pas', 'ListaDeTextos'),
      ('Lsp.Mascara.pas', 'EnmascaraConCitas'), ('Lsp.Mascara.pas', 'EnmascaraJsonSalvo'),
      # el armazon MCP (vendor) lee SU protocolo: el cuerpo de una peticion, la respuesta de una tool, el log;
      # las que llevan 'as TJSONObject' leen un objeto (detras de un StartsWith('{'), o el ToJSON de un objeto), y
      # un JSON roto da nil, que el cast deja en nil
      ('MCPServer.JsonRpcProcessor.pas', '*'), ('MCPServer.IdHTTPServer.pas', '*'), ('MCPServer.ToolsManager.pas', '*'),
      ('MCPServer.Logger.pas', '*')],
     'ValorJson, ObjetoJson, ListaJson y ListaDeTextos (Lsp.Json): un valor, un objeto, una lista (tambien dos '
     'veces codificada)'),
    # la papelera o la temporal como un trozo de una ruta, por su texto: el juez es EnPapelera / EnTemporal
    # (EnCarpetaLlamada, sobre la ruta canonica); SkipReason es el atajo de los recorredores, que juzgan el texto
    # de lo que recorren sin ir al disco por cada fichero
    ('una carpeta del servidor en una ruta por su texto', r"'\\'\s*\+\s*(?:TrashFolderName|TempFolderName)\b",
     [('Lsp.References.pas', 'SkipReason')],
     'EnPapelera y EnTemporal (Lsp.Guard, EnCarpetaLlamada); SkipReason, el de los recorredores'),
    ('la orden del renderizador de forms', r"'[^']*--(?:path|state|component|nonvisual|root|style|bds)\b",
     # (R6 de la 1.27: los dos lados, por los FR_ARG_* de FormRenderProtocolo.inc; queda el uso)
     [('FormRender.Textos.pas', '*')],
     'los FR_ARG_* de FormRenderProtocolo.inc: ComponeOrdenDeRender la escribe y ParseaArgumentos del '
     'ayudante la lee (1.17.0; a mano en los dos hasta la 1.27, R6)'),
    ('la linea de objeto de un form', r"'(?:object|inherited|inline) '\s*\+",
     # sin casa: ComponeLineaDeObjeto recibe la palabra (AClave) y no la escribe asi
     [],
     'ComponeLineaDeObjeto la escribe y LineaDeObjeto la lee (1.17.0: el insert de delphi_designer; '
     'las plantillas de Lsp.Scaffold la componian a mano)'),
    ('un componente por su ruta en el renderizador', r'\bFindNestedComponent\s*\(',
     [('FormRender.Comun.pas', 'ComponenteDeRuta')],
     'ComponenteDeRuta: UN lector de Marco1.LblAviso, y de la raiz delante, para component= y state= '
     '(segunda revision de la 1.17.0: el estado de un frame suelto con su nombre delante no llegaba)'),
    ('un flotante de un form', r"\.0{18}'|ffFixed\s*,\s*16\s*,\s*18|StringOfChar\s*\(\s*'0'\s*,\s*18\s*\)",
     [('Lsp.DesignerBin.pas', 'FlotanteDeForm')],
     'FlotanteDeForm: el numero de coma flotante como lo escribe el IDE en UN sitio (1.17.0: insert, '
     'set y las plantillas FMX)'),
    # la gramatica PASCAL que se lee a mano (punto D/E de adivinar-vs-medir; inventario del
    # 10-oct-2026, medida-pascal-copias): las copias de hoy, declaradas; los lectores son
    # Lsp.Pascal (el end. y la cabecera, sobre la vista del codigo) y Lsp.PascalDecl
    # (TLectorPas), y cada copia que pase a ellos sale de la lista
    ('el end. de una unidad leido a mano', r"end(?:\\s\*|\[ \\t\]\*)?\\\.|(?:=|SameText\([^)]*,)\s*'end\.'",
     [('Lsp.Pascal.pas', 'EndsConPunto')],
     'EndsConPunto (Lsp.Pascal): eran siete sitios con dos ortografias (laxa "end\\s*\\." y '
     'estricta "end\\." sola en su linea); la estricta daba BROKEN STRUCTURE sobre un '
     '"program P; begin end." que compila (inventario y sonda del 10-oct-2026)'),
    ('la cabecera de una unidad leida a mano',
     r"\((?:\?:)?(?:unit\|)?(?:program|library)\||\^\\s\*\(?(?:unit|program|library|package)\b|"
     r"StartsWith\(\s*'(?:unit|program|library|package) '|(?<!Palabra )(?<!Kind )=\s*'(?:program|library|package)'",
     # (Palabra = '...' es quien consume la respuesta de CabeceraDeFuente; Kind, el tipo de proyecto)
     [('Lsp.Pascal.pas', 'CabeceraDeFuente'),
      # el PARSER de declaraciones (la gramatica de la casa, una) lee sus tokens; las
      # posiciones para escribir son de CabeceraDeFuente (revisor 8, 10-oct-2026)
      ('Lsp.PascalDecl.pas', 'TLectorPas.Lee')],
     'CabeceraDeFuente (Lsp.Pascal): eran cinco lectores de unit/program/library/package - solo '
     'FindUses veia package, solo CabeceraDeUnit daba posicion, ExecutePatch la queria en una linea '
     '(inventario del 10-oct-2026; una casa desde el mismo dia)'),
    ('la seccion interface/implementation buscada a mano',
     r"'\^(?:\[ \\t\]\*|\\s\*)'\s*\+\s*\w+\s*\+\s*'\\b'|\^(?:interface|implementation)\[ \]\*\$|"
     r"(?:\.Trim\.ToLower|\bSinMayusculas\(\s*\w+\.Trim\s*\))\s*=\s*'(?:interface|implementation)'",
     [],
     'FinDeSeccion (Lsp.ClausulaUses): la palabra entera en el codigo, este donde este (estaba cinco '
     'veces en tres funciones de ProjectUnits; a principio de linea hasta el 18-oct-2026, y una unit de '
     'una linea no tenia seccion). La deuda que quedaba, la linea exacta de InterfaceDigest (delphi_symbols '
     'de una carpeta), cerrada en la 1.27 con SeccionEnLineas (B2 del revisor). La de ExecutePatch, la linea que es la palabra para la '
     'declaracion de una rutina visible, la pregunta desde la 1.27 (P10: con "implementation uses X;" '
     'se deshacia el cuerpo)'),
    ('la forma canonica de una ruta preguntada a Windows',
     r'\bGet(?:LongPathName|FinalPathNameByHandle)\w*\s*\(',
     [('Lsp.Rutas.pas', 'LongCanonical'), ('Lsp.Rutas.pas', 'NombreFinal'),
      # el lanzador que viaja al destino compara el binario de un proceso con SU
      # carpeta; solo enlaza Lsp.ProcessLaunch del servidor (Lsp.Rutas traeria el
      # log y el catalogo de mensajes): declarado, y solo puede encoger
      ('McpRunJob.dpr', 'RutaLarga')],
     'Lsp.Rutas: la forma larga (LongCanonical) y la del final de los enlaces (NombreFinal), en UN '
     'sitio; dos formas de la misma raiz a la vez rompieron "es la raiz?" y la raiz del workspace '
     'quedo borrable (20-sep-2026). Regla desde el 10-oct (11.5): el inventario del 8-oct miro solo '
     'src/Server y no vio la del lanzador'),
    ('decidir la codificacion de unos bytes',
     r'\bGetBufferEncoding\b|\$FF\b[^;]*\$FE\b|\$FE\b[^;]*\$FF\b|\$EF\b[^;]*\$BB\b|\$BB\b[^;]*\$BF\b',
     # (EncodeText escribe el BOM byte a byte, una forma que esta regla no ve: 2.1g)
     # (EL lector del BOM del principio, KindDeBom, lo preguntan DetectEnc y el
     # lector de settings.ini, que no puede usar Patch: 9.2 de la 1.18.0)
     [('Lsp.Codificacion.pas', 'KindDeBom'), ('Lsp.Codificacion.pas', 'BomUtf8En')],
     # (la deuda declarada de 2.1g de la 1.18.0 - el detector suelto de los renderizadores,
     # desde M2 de la 1.18.2 FormParaElParser, que pasaba un UTF-16 a UTF-8 para el parser -
     # se pago en A28 de la 1.23: el IDE no carga ese form, y el parser lo lee tal cual. El
     # de la ayuda se fue en r5: pregunta BomUtf8En y CodecDeCharset)
     'EL detector (DetectEnc, en Lsp.Deteccion) y el BOM de los codecs (BomUtf8En lo lee, EncodeText lo '
     'escribe): nadie mas mira unos bytes para decidir que son (24-sep-2026: dos detectores; 1.18.0: '
     'los codecs salen a Lsp.Codificacion y la decision se queda en Patch; desde la 1.28, en Lsp.Deteccion). KindDeBom es GRAMATICA '
     'PROPIA declarada (norma 6 del paisaje): el juez de la RTL, TEncoding.GetBufferEncoding, no '
     'conoce UTF-32, y su BOM de LE empieza como el de UTF-16 LE'),
    ('UTF-8 estricto preguntado a mano', r'\b(?:ValidUtf8|IsBufferValid)\s*\(',
     [('Lsp.Deteccion.pas', 'DetectEnc'),
      # el juez de la RTL (TEncoding.UTF8.IsBufferValid) en UN sitio
      ('Lsp.Codificacion.pas', 'ValidUtf8'),
      # la salida de un HIJO por su tuberia: UTF-8 o la pagina de la consola (TPaginaDelHijo), otra
      # pregunta que la del detector de ficheros (UTF-8 o ANSI). Tenia su juez propio (LooksUtf8),
      # que esta regla no veia; desde V106 de la 1.23.1 pregunta a este
      ('Lsp.BuildRunner.pas', 'DecodificaHijo')],
     'si unos bytes son UTF-8 lo contesta el juez de la RTL, TEncoding.UTF8.IsBufferValid (norma 6: '
     'habia una copia a mano, la de la 1.17 aceptaba formas largas), y lo pregunta el detector: '
     'otro que lo pregunte esta decidiendo una codificacion por su cuenta'),
    ('codificar el texto de un fichero para escribirlo', r'\bEncodeText\s*\(',
     [('Lsp.Codificacion.pas', '*'),
      # los DOS escritores (con la regla de ida y vuelta y la del primer caracter no
      # ASCII) y la medida de un cuerpo de varios bytes (la otra casa, la creacion de
      # una unit en delphi_edit, salio con createunit en la 1.28: la deuda encoge)
      ('Lsp.Patch.pas', 'DoEdit'), ('Lsp.Puertas.pas', 'PatchSaveText'),
      ('Lsp.Deteccion.pas', 'Measure'),
      # la puerta de escribir: el texto que COMPONE el servidor, en la codificacion
      # de su formato (un .job, una nota del vault, un .sdk), con la de ida y vuelta
      ('Lsp.Puertas.pas', 'EscribeTexto'),
      # la decision del escritor: como se LEERIAN los bytes ANSI de un fuente
      # sin codificacion (LecturaCambiada); no escribe nada
      ('Lsp.Puertas.pas', 'EncAlEscribir'),
      # el texto de un form en los bytes que se le dan al parser del IDE, para
      # PREGUNTARLE si lo lee (9.B de la 1.18.0) o para que lea en UTF-8 el texto
      # de un form ancho que to-text convierte (A28 de la 1.23); no escribe nada.
      # Una casa: lint y to-binary la tenian cada uno (run_all de la 1.18.2 lo cazo)
      ('Lsp.DesignerBin.pas', 'TextoParaElParser'),
      # EL volcado de un texto a un out= del agente (el logcat de un dispositivo, el
      # log de delphi_build out=): sin la casa, laxo, en UTF-8 con BOM, antes de
      # colocarlo con ColocaContenido (la puerta del producto). Era la casa del
      # logcat de Mcp.Tools.Adb (punto 4 de la 1.18.2); el out= de delphi_build
      # iba a ser la segunda copia y esta regla la cazo (B de la 1.29.3)
      ('Lsp.Puertas.pas', 'ColocaVolcado')],
     'quien codifica el texto de un fichero por su cuenta se salta la regla de ida y vuelta y la '
     'del primer caracter no ASCII (David, 9-oct-2026): se escribe por PatchSaveText o DoEdit'),
    ('la regla de ida y vuelta preguntada a mano',
     r'\bBytesVuelvenIgual\s*\(|\bSR_EDIT_BYTES_NO_VUELVEN_FMT\b|\bSR_EDIT_SE_LEERIA_DISTINTO_FMT\b',
     [('Lsp.Puertas.pas', 'ReescrituraDenegada'),
      # su lado de la escritura: lo que se escribe se lee igual (EDIT-122)
      ('Lsp.Puertas.pas', 'LecturaCambiada'),
      # delphi_read la pregunta para AVISAR (READ-007), no para escribir
      ('Lsp.Patch.pas', 'NotaDeIdaYVuelta'),
      # una URI del motor: si sus bytes se leen SIN perdida; la lectura laxa daria
      # la misma forma a dos uris rotas distintas al compararlas (1.18.2). No escribe
      ('Lsp.Client.pas', 'TLspClient.UriLegible')],
     'si unos bytes se pueden reescribir lo dice ReescrituraDenegada, con EL detector, y la '
     'preguntan los escritores (DoEdit, PatchSaveText, el del vault): esta regla evita una SEGUNDA '
     'copia de la pregunta; que un escritor se OLVIDE de hacerla (el del vault, revisor propio de la '
     '4.1) lo caza su bateria, y lo cazara la regla de la puerta de escribir'),
    ('las extensiones de un fuente a mano',
     # la lista de los fuentes (lleva .pas y .inc) salvo la declaracion de SOURCE_EXTS, o
     # el predicado o el recorrido reescritos con ella (4.1 de la 1.18.0)
     # (una LISTA, con comas: comparar una extension con .pas y con .inc es otra familia,
     # la de HuellaDeCarpetas del generador de tablas)
     r"^(?!\s*SOURCE_EXTS\s*:).*(?:'\*?\.pas'\s*,[^;]*'\*?\.inc'|'\*?\.inc'\s*,[^;]*'\*?\.pas')|"
     r"(?:MatchText|TieneExtension)\s*\([^;]*\bSOURCE_EXTS\s*\)|\bin\s+SOURCE_EXTS\b",
     # (la deuda de delphi_references -*.pas, *.dpr e *.inc SIN .dpk- se pago en el punto 8
     # de la 1.18.2: recorre MascarasDe(SOURCE_EXTS))
     [('Lsp.Extensiones.pas', 'EsRutaDeFuente')],
     'EsRutaDeFuente (Lsp.Extensiones): la lista estaba escrita a mano en cinco sitios, y el escritor '
     'necesita saber si un fichero lo lee dcc (4.1 de la 1.18.0)'),
    ('las extensiones de un designer a mano',
     # la lista, como extensiones o como mascaras y en cualquier orden - salvo
     # la declaracion de DESIGNER_EXTS, la UNICA, este donde este -, o el
     # predicado o el recorrido reescritos con ella (revisor propio de la 4.1,
     # 9-oct-2026: una excepcion por posicion tapaba tambien una copia dentro
     # de la funcion bajo la que cae la constante)
     r"^(?!\s*DESIGNER_EXTS\s*:).*'\*?\.(?:dfm|fmx)'\s*,\s*'\*?\.(?:dfm|fmx)'|"
     r"(?:MatchText|TieneExtension)\s*\([^;]*\bDESIGNER_EXTS\s*\)|\bin\s+DESIGNER_EXTS\b",
     # (DesignersDeUnidad recorria DESIGNER_EXTS; desde B19 de la 1.35 compone el par por
     # DesignerDeUnidad y ExtDelDesigner: su casa se fue, la deuda encogio)
     [('Lsp.Extensiones.pas', 'EsRutaDeDesigner')],
     'DESIGNER_EXTS, EsRutaDeDesigner y ExtDelDesigner (Lsp.Extensiones): la lista estaba escrita a mano en '
     'nueve sitios, y el detector necesita saber si un fichero es un form (4.1 de la 1.18.0)'),
    ('la extension de un estilo a mano',
     # la pregunta "es un .style?" sobre la extension de una ruta; una mascara
     # ('*.style') o el nombre de un producto ('.bin.style') son otras
     # (su casa lo pregunta por EL comparador de extensiones, TieneExtension con STYLE_EXTS: A12 de la 1.35)
     r"GetExtension\s*\([^;]*'\.style'|TieneExtension\s*\([^;]*\bSTYLE_EXTS\s*\)",
     [('Lsp.Extensiones.pas', 'EsRutaDeEstilo')],
     'EsRutaDeEstilo (Lsp.Extensiones): estaba comparada a mano en Lsp.TextEdit y Mcp.Tools.Styles, y el '
     'escritor necesita saber si un texto lo lee TParser (M4 de la 1.23)'),
    ('los nombres de un trabajo remoto a mano',
     # run-<job>[.exe], run-<job>.job, <job>.out, <job>.pid, <job>.wait.<pid>.exe: los
     # trozos de su formato escritos como literal, fuera de su nombrador
     r"'run-'|'\.wait\.'|'\.job'|\.wait\(\?:",
     [('Lsp.NombresDeTrabajo.pas', '*')],
     'Lsp.NombresDeTrabajo: los compone el servidor (Lsp.RemoteRun), los lee el lanzador '
     '(McpRunJob, Linux y Windows) y la nota de un deploy bloqueado busca el del vigia; estaban a '
     'mano en siete sitios y leidos de tres formas (V38-P5 de la 1.23)'),
    ('la jaula a mano',
     # "hay jaula?" (raices de escritura) escrito a mano en vez de preguntarlo
     r"Length\s*\(\s*WorkspaceRoots\s*\)\s*(?:=|<>|>|<|>=|<=)\s*[01]\b",
     [('Lsp.Lugares.pas', 'HayJaula'), ('Lsp.Settings.pas', 'IsReadOnlyNow')],
     'HayJaula (Lsp.Lugares): LA pregunta de si hay raices de escritura; estaba a mano en ocho sitios (V30 de la '
     '1.23); IsReadOnlyNow (Lsp.Settings), de donde sale WorkspaceRoots, tiene la suya'),
    ('las extensiones de un proyecto del IDE a mano',
     # la lista de lo que mantiene el IDE (.dproj, .groupproj) salvo la declaracion de
     # PROJECT_EXTS, o el predicado reescrito con ella: el changeset llevaba la suya CON el
     # .dpk, que es un fuente, y negaba apilarlo diciendo que el commit lo negaria
     # (18-oct-2026). Una comparacion con '.groupproj' sola (es un grupo?) es otra pregunta
     r"^(?!\s*PROJECT_EXTS\s*:).*'\*?\.(?:dproj|groupproj)'\s*,\s*'\*?\.(?:dproj|groupproj)'|"
     r"(?:MatchText|TieneExtension)\s*\([^;]*\bPROJECT_EXTS\s*\)|\bin\s+PROJECT_EXTS\b",
     [('Lsp.Extensiones.pas', 'EsRutaDeProyecto')],
     'EsRutaDeProyecto (Lsp.Extensiones): lo que lleva delphi_config y ni delphi_edit, ni delphi_textedit, '
     'ni el changeset escriben'),
    ('una cadena ASCII preguntada a mano', r'\bOrd\s*\(\s*\w+\s*\)\s*>\s*127\b',
     [('Lsp.Codificacion.pas', 'IsAscii')],
     'IsAscii (Lsp.Codificacion): estaba en Lsp.TextEdit y en linea en NombreQueElFicheroNoLee, y '
     'to-binary iba a por la tercera (4.1 de la 1.18.0)'),
    ('una pagina de codigos a mano',
     r'GetEncoding\s*\(|TEncoding\.(?:ANSI|Default)\b|\bGetACP\b|TMBCSEncoding\.Create\s*\(',
     [('Lsp.Codificacion.pas', '*'),
      # el codec de la pagina en que escribe un hijo en su tuberia: la OEM de la
      # CONSOLA (GetConsoleOutputCP, o GetOEMCP sin consola), otro juez y otra pagina,
      # o la ANSI, que pregunta a PaginaAnsi (salio de RunCore en la 1.22.1 para leer
      # git linea a linea)
      ('Lsp.BuildRunner.pas', 'DecodificaHijo')],
     'LA pagina ANSI es la de la maquina, medida en UN lector (PaginaAnsi: GetACP, la de '
     'TEncoding.ANSI), y los codecs se crean en la casa (CodecDeCharset para la pagina que declara '
     'un formato): r5 de la 1.18.0, norma 6 del paisaje - el servidor tenia la 1252 clavada en el '
     'detector, TEncoding.ANSI en to-binary y en los estilos y TEncoding.Default en el renderizador, '
     'tres definiciones de ANSI; y la ayuda creaba su 1252 en cada busqueda'),
    ('fijar la pagina ANSI', r'\bUsaPaginaAnsi\s*\(',
     [('Lsp.Codificacion.pas', '*')],
     'la pagina ANSI la fija la initialization de Lsp.Codificacion con la de la maquina; otra la '
     'piden SOLO las pruebas (DUnitX, para medir 1251, 1253 o 932 en una maquina 1252). Un sitio '
     'del servidor que la cambie lee y escribe en otra pagina que el IDE y dcc'),
    ('las listas crudas de los sitios',
     r'\b(?:WorkspaceRoots|WorkspaceReadOnlyRoots|WorkspaceReadOnlyPaths|LugaresDeclarados|LibraryRoots|LibraryReadRoots|'
     r'TodosLosVaults|RaicesDeLosWorkspaces|RaicesDelModoLocal|SitiosQueNoSeTocan)\b',
     [('Lsp.Settings.pas', '*'), ('Lsp.Lugares.pas', '*'),
      # deuda declarada (2.1c de la 1.18.0): quien recorre los sitios por su cuenta
      # recalcula sus formas en cada llamada; se va con el cache de formas y el
      # comparador unico de Lsp.Lugares. Por (fichero, funcion): solo puede encoger
      # (ArgPathOutsideDenied y BordeDeMudanza salieron el 25-oct-2026: preguntan HayJaula, V30 de la 1.23)
      # (NegativaDeUnc salio el 23-oct-2026: su lista de raices es la de RaicesDisponibles)
      ('Lsp.Guard.pas', 'InVault'), ('Lsp.Guard.pas', 'JaulaDecide'),
      # (EnUnVault entro el 3-nov-2026 por un Length(TodosLosVaults) y salio el mismo dia:
      # pregunta HayVaults, revisor de baterias de la 1.27)
      # (PurgeServerTemp salio el 24-oct-2026 con la purga de las raices: V31 de la 1.23)
      ('Lsp.Guard.pas', 'LugaresProtegidos'),
      ('Lsp.Guard.pas', 'PathDenied'), ('Lsp.Guard.pas', 'RaicesDisponibles'),
      ('Lsp.Guard.pas', 'RaizEnLetraNoConectada'), ('Lsp.Guard.pas', 'ReadOnlyRootOf'),
      # (RootItselfDenied salio el 8-nov-2026: pregunta RaizQueContiene, menores de A de la 1.29)
      ('Lsp.Mascara.pas', 'ServedDriveLetters'), ('Lsp.Guard.pas', 'UncFueraDeLugares'),
      ('Lsp.BuildRunner.pas', 'UnitSourceFolders'),
      ('Lsp.References.pas', 'ProjectsCompiling'), ('Lsp.Session.pas', 'TLspSession.FindDproj'),
      ('Mcp.Tools.Workspace.pas', 'TDelphiWorkspaceTool.ExecuteWithParams'),
      ('Mcp.Tools.Workspace.pas', 'TDelphiProjectsTool.ExecuteWithParams')],
     'Lsp.Settings lee las listas de los sitios y Lsp.Lugares las recorre: quien las recorre por su '
     'cuenta recalcula la forma de un sitio en cada llamada (68 llamadas a las formas medidas el '
     '8-oct-2026, ~30 de un sitio), y dos formas de un mismo sitio fueron el workspace borrable del '
     '20-sep-2026'),
    ('la zona de biblioteca cruda', r'\bLibraryRoots\b',
     [('Lsp.Lugares.pas', '*'), ('Lsp.Mascara.pas', 'ServedDriveLetters')],
     'la zona de biblioteca se juzga con LugaresDeLaBiblioteca (en la forma larga) y por la ruta '
     'real (Lsp.Rutas.EnAlgunLugar): JaulaDecide la juzgaba por el TEXTO de LibraryRoots, y un '
     'enlace plantado en una carpeta de la Library Path que apuntase fuera se leia, y una raiz en 8.3 '
     'negaba hasta lo suyo (M1 de la 1.18.0, medido con la HKCU virtual). La lista cruda queda para '
     'Lsp.Lugares y para las letras que se sirven'),
    ('leer sin la puerta',
     # (un TMemIniFile vacio que se llena con SetStrings no lee nada)
     r"TFile\.(?:ReadAllText|ReadAllLines|OpenText)\b|\.LoadFromFile\s*\(|TMemIniFile\.Create\s*\((?!\s*'')|"
    # (y TIniQueApunta, el TIniFile que apunta lo que lee el arranque, B10 de la 1.29.1: un
    # TIniFile con otro nombre, que esta regla dejo de ver el dia que nacio)
    r"TIniFile\.Create\s*\(|TIniQueApunta\.Create\s*\(|TStreamReader\.Create\s*\(|"
    # y los BYTES (P2 de la 1.18.0): un flujo que no se abre para escribir es para leer
    r"TFile\.(?:ReadAllBytes|OpenRead|Open)\b|\bTFileStream\.Create\s*\((?![^;]*\bfm(?:Create|OpenWrite|OpenReadWrite)\b)|"
    r"\bFileOpen\s*\(|\bCreateFile\w*\s*\([^;]*GENERIC_READ|"
    # y lo que Windows abre por la RUTA para leer sus recursos (V47 de la 1.23): un
    # modulo como DATOS y el recurso de version de un exe
    r"\bLoadLibraryEx\w*\s*\([^;]*LOAD_LIBRARY_AS_(?:DATAFILE|IMAGE_RESOURCE)|\bGetFileVersionInfo\w*\s*\(|"
    # ...y un .chm, que abre itss.dll por la ruta (V220)
    r"\.StgOpenStorage\s*\(|"
    # ...y el hash de un fichero, que lo lee entero por la ruta (forma 10 de la 1.26: la regla no lo veia)
    r"\bGetHash\w*FromFile\s*\(",
     # excepciones DECLARADAS, cada una con su motivo; solo pueden encoger
     [# la ayuda de la instalacion, que encuentra el servidor (Lsp.Docs), no la nombra el agente
      ('Lsp.Chm.pas', 'TChm.Create'),
      # settings.ini: su lector es Lsp.Settings y no es lugar de ninguna puerta (C1)
      ('Lsp.Settings.pas', 'ComprobarDuplicadosIni'), ('Lsp.Settings.pas', 'LoadSecurity'),
      # (y el fichero de conexiones del operador, que lleva credenciales: desde CH9 de la 1.29 lo lee
      # BytesDelIni, el lector de la configuracion del servidor, y su casa propia se fue)
      ('Lsp.Settings.pas', 'FijaDelphiVersionEnElIni'), ('Lsp.Settings.pas', 'BytesDelIni'),
      # LA puerta (LeeBytes, y el fichero abierto para leerlo a trozos, AbreParaLeer: el de
      # LeeTrozoDeBytes, V80 de la 1.23.1, y el de /files, P8 de la 1.29) y el
      # decodificador que usan ella y LeeTexto, tras la puerta
      ('Lsp.Puertas.pas', 'LeeBytes'), ('Lsp.Puertas.pas', 'AbreParaLeer'), ('Lsp.Puertas.pas', 'TextoDeFichero'),
      # (RepoOf leia .git\HEAD a mano: desde la 1.22.2 la rama la da git, RamaDelRepo)
     # (la descarga de /files abria su TFileStream a mano tras ReadPathDenied: desde P8 de la
     # 1.29 la abre AbreParaLeer, como el trozo de delphi_fetch y el de remote-run)
      # el HASH de un fichero que su tool ya paso por la puerta (delphi_fetch, la descarga, el
      # binario de remote-run, lo recien subido): Lsp.ShaCache lo comparten los renderizadores,
      # que no llevan la puerta ni lo que arrastra
      ('Lsp.ShaCache.pas', 'FileSha256'),
      # el RECLAMO de una captura nuestra antes de entregarla por su enlace: apertura
      # EXCLUSIVA (CreateFile GENERIC_READ, sin compartir, borrado al cerrar) y lectura
      # por el handle de lo que su nombrador ya juzgo (CapturaConsumible); hermano de
      # ConsumeAgentCapture (2am de la 1.18.2: MoveFile daba TRUE a varios GET a la vez)
      ('Lsp.Capturas.pas', 'ReclamaCaptura'),
      # programas que NO son el servidor: los renderizadores y el conversor leen lo que
      # el servidor ya paso por su puerta; el nodo y el lanzador corren en el destino
      ('FormRender.Comun.pas', 'Cabecera'),
      # (el .pas que decide lo que se carga, anotado: era de AncestroDeClase y de
      # MaestroDeVista, su gemela para una vista FMX; V120 de la 1.24)
      ('FormRender.Comun.pas', 'TextoDeUnidadAnotada'),
      # (la lista de paquetes que le da el servidor; V65 de la 1.24)
      ('FormRender.Comun.pas', 'LeeConocidos'),
      ('FormRender.Comun.pas', 'TCargador.LeeUno'), ('FormRender.Fmx.pas', 'AplicaEstilo'),
      # (el estilo de una peticion: Atiende, la de cada linea de --serve desde la 1.32.0; era Main)
      ('FormRender.Vcl.pas', 'Atiende'), ('DelphiStyleConvert.dpr', 'Entrada'),
      # (la copia que el servidor le da a convertir en su temporal, V71)
      ('FormRender.Comun.pas', 'ConvierteComoElIde'),
     # los OLFATEADORES: la cabecera de lo que la tool ya juzgo (la forma de un designer o
     # de un estilo, el BOM de un form, la firma ELF de un paquete; el tamano de un PNG ya
     # sale de sus bytes, 2b), por EL lector de cabeceras: eran cuatro TFileStream a mano en
     # IsBinaryDesignerFile, FormAncho, IsBinaryStyle y delphi_package (V34 de la 1.23)
     ('Lsp.DesignerForma.pas', 'PrimerosBytes'),
     # el MOTOR de edicion de la jaula: lo que la tool ya paso por la puerta de la jaula
     # (delphi_read, delphi_edit, delphi_textedit, delphi_changeset, el disenador)
     ('Lsp.Puertas.pas', 'RelecturaDe'), ('Lsp.Puertas.pas', 'PatchSaveText'),
     # (DoEdit leia a mano: desde la 1.37 lee por LeeBytes, que apunta lo conocido dentro del cerrojo, H1/D04)
     ('Lsp.Patch.pas', 'ReadNumbered'), ('Lsp.Patch.pas', 'ExecutePatch'),
     ('Lsp.TextEdit.pas', 'DoCreate'), ('Lsp.TextEdit.pas', 'DoEditLine'),
     ('Lsp.Changeset.pas', 'FingerprintBytes'), ('Lsp.DesignerEdit.pas', 'NombreQueLaCodificacionNoLleva'),
     ('Lsp.DesignerBin.pas', 'DesignerFileToText'),
     # la foto del todo o nada: los bytes de lo que la operacion va a tocar, ya juzgado
     ('Lsp.TodoONada.pas', 'TFotoDeFicheros.Toma'), ('Lsp.TodoONada.pas', 'TFotoDeFicheros.Restaura'),
     ('Lsp.TodoONada.pas', 'TFotoDeFicheros.CambioEn'),  # la de Cambiados, movida (W2 de la 1.18.2)
     # su propio log (C5); el hash de lo que sube remote-run ya es el de Lsp.ShaCache (V84 de la 1.23.1)
     ('Lsp.LogSink.pas', 'LineasDe'),
     ('Mld.Sesion.pas', 'SesionGrafica'), ('McpDesktopNode.dpr', 'EjecutarLinux'),
     ('McpRunJob.dpr', 'LanzarYVigilar'), ('McpDesktopNode.dpr', 'TamanoPng'),
     ('McpRunJob.dpr', 'EsBinarioNativo'), ('McpRunJob.dpr', 'Arrancar'),
     # el token de las manos del portal, estado del NODO en el destino (B9 de la 1.28)
     ('Mld.DBus.pas', 'TokenDeLasManos'),
     # lo de la INSTALACION del IDE, por la ruta que da su RootDir (el registro), no el
     # agente: los BPL de su bin como DATOS (el mapa de paquetes; el icono de una clase en
     # el renderizador, otro programa) y el recurso de version de bds.exe. LoadLibraryEx y
     # GetFileVersionInfo piden la ruta, no unos bytes: no caben en LeeBytes (V47 de la 1.23)
     ('Lsp.PackageMap.pas', 'CargaMapa'), ('Lsp.Discovery.pas', 'InfoDelExe'),
     ('FormRender.Comun.pas', 'IconoPngDeClase'),
     # ...y el manifiesto de un ayudante del SERVIDOR (junto a su exe, no lo nombra el agente),
     # leido por Windows como recurso para la copia de la caja: no cabe en LeeBytes (1.27)
     ('Lsp.FormRender.pas', 'ManifiestoDelExe'),
     # LA costura de prueba (D02/D03 de la auditoria diferencial de la 1.36.0): abre SIN COMPARTIR el
     # fichero de la pausa en la carpeta de las baterias (DELPHI_MCP_TEST_PAUSES, el entorno del proceso)
     # para que sepan que llego; no lee nada y ningun agente nombra esa ruta
     ('Lsp.Settings.pas', 'PausaDePrueba')],
    'LeeTexto y LeeBytes (Lsp.Puertas): LA puerta de leer, con el LUGAR por parametro (jaula, IDE, '
     'casa, temporal, vault), por la ruta REAL y con EL detector. 41 lecturas iban por su cuenta '
     '(inventario del 9-oct-2026, bloque de las puertas de la 1.18.0): el escaner de peligros leia un '
     'Import de fuera de las raices y, limpio, el build lo cargaba de alli; un buzon que era una union '
    'entregaba y BORRABA lo de detras. Y los de BYTES (P2): 36 medidos; el vault y la inspeccion '
    'de una unidad (la cabecera de su designer) los leian sin la puerta'),
    ('escribir sin la puerta',
     # (revisor de P3: la primera forma solo veia la mitad - ni CreateFile para escribir,
     # ni fmOpenWrite, ni un fmCreate en la linea de abajo, ni un ini, un zip, un
     # RenameFile o el CopiaNuestra publico que copia sin puerta)
     r"TFile\.(?:WriteAllText|WriteAllBytes|WriteAllLines|AppendAllText|AppendAllLines|Copy|Move|"
     r"Create|OpenWrite|CreateText|AppendText|Replace)\s*\(|"
     r"\.SaveToFile\s*\(|TStreamWriter\.Create\s*\(|\bfm(?:Create|OpenWrite|OpenReadWrite)\b|"
     r"WritePrivateProfileString\w*\s*\(|\bCopyFile\w*\s*\(|\bMoveFile\w*\s*\(|"
     r"\bCreateFile\w*\s*\([^;]*(?:GENERIC_WRITE|GENERIC_ALL|FILE_WRITE_DATA|FILE_APPEND_DATA|"
     r"FILE_WRITE_ATTRIBUTES|CREATE_ALWAYS|CREATE_NEW|TRUNCATE_EXISTING|OPEN_ALWAYS)|"
     r"\bzm(?:Write|ReadWrite)\b|\.ExtractAll\s*\(|\bFileCreate\s*\(|\bRenameFile\s*\(|"
    r"TIniFile\.Create\s*\(|TIniQueApunta\.Create\s*\(|TMemIniFile\.Create\s*\((?!\s*'')|\.UpdateFile\b|\bCopiaNuestra\s*\(|"
    r"TFile\.Open\s*\([^;]*\b(?:faWrite|faReadWrite|fmCreateNew|fmOpenOrCreate|fmTruncate|fmAppend)\b|"
    # (J7 del cierre de la 1.34: el recurso de un exe se escribe EN SITIO por BeginUpdateResource)
    r"\bBeginUpdateResource\w*\s*\(",
     [# LA puerta (EscribeBytes) y los escritores de la jaula que ya preguntan la suya:
      # el atomico, el de productos, la copia diaria y la sellada de la papelera
      ('Lsp.Puertas.pas', 'CopiaAntesDePisar'),
      # el nucleo de EscribeBytes y AtomicWrite: temporal, escritura y renombre, que cada
      # uno escribia a su modo (J8 de la 1.28: el de AtomicWrite dejaba el temporal)
      ('Lsp.Puertas.pas', 'SustituyePorBytes'),
      # el manifiesto del ejecutable de una prueba, en su copia del contenedor (J7 de la 1.34)
      ('Lsp.FormRender.pas', 'DaSusClasesAlContenedor'),
      # el renombre que insiste ante un lector de un instante (antes en linea en
      # SustituyePorRenombre; la caja de paquetes del render lo llama tambien)
      ('Lsp.Guard.pas', 'RenombraConReintentos'), ('Lsp.Puertas.pas', 'Coloca'),
      # la fecha de creacion de lo que el escritor ACABA de sustituir
      ('Lsp.Puertas.pas', 'PonFechaDeCreacion'),
      # la reserva del nombre de un informe, tras la puerta sobre su carpeta con el
      # nombre mas largo (CREATE_NEW: no pisa nada)
      ('Lsp.Puertas.pas', 'ReservaNombreDeDocumento'),  # la reserva CREATE_NEW de un documento nuevo (1.29.1: era de Mcp.Tools.Report, ReservarNombre)
      # settings.ini: su lector y escritor es Lsp.Settings (C1), ninguna puerta
      ('Lsp.Settings.pas', 'LoadSecurity'), ('Lsp.Settings.pas', 'FijaDelphiVersionEnElIni'),
      # NUL como salida de error de un hijo: no es un fichero (NulParaUnHijo: lo abrian a mano
      # el motor y el juez vivo, 1.32.0)
      ('Lsp.ProcessLaunch.pas', 'NulParaUnHijo'),
      # el zip de delphi_package se arma en su temporal de sustitucion junto al
      # destino, ya comprobado por la jaula, y se pone de un golpe (J4 de la 1.34, a la
      # 1.35: armarlo en la casa lo copiaba entre volumenes con el cerrojo global cogido)
      ('Mcp.Tools.Workspace.pas', 'TDelphiPackageTool.ExecuteWithParams'),
      ('Lsp.Papelera.pas', 'BackupFile'), ('Lsp.Papelera.pas', 'GuardaContenidoActual'),
      # los recorredores y movimientos de la jaula (no cruzan enlaces; la puerta antes)
      ('Lsp.Guard.pas', 'CopiaNuestra'), ('Lsp.Guard.pas', 'CopiaArbol'),
      # (ApplyOneConAvisos salio el 3-nov-2026: el move del changeset renombra por
      # RenombraConReintentos tras MovidoDenegado; su TFile.Move cruzaba volumenes, 1.27.
      # Y MueveArbol, MezclaArbol, DeshazMezcla, MoveToTrash y BorrarNucleo el mismo dia:
      # su MoveFile a secas copiaba un FICHERO entre volumenes, J4 de la 1.27)
      # la caja de paquetes del render: lo de la instalacion a NUESTRO temporal, lo
      # que ningun agente nombra y su jaula negaria (V65 de la 1.24)
      ('Lsp.FormRender.pas', 'CajaDePaquetes'),
      # ...y la vuelta de una copia del ayudante cuyo manifiesto Windows no acepto
      ('Lsp.FormRender.pas', 'DaSusClasesAlContenedor'),
      ('Mcp.Tools.FileOps.pas', 'MoverNucleo'),
      # la subida por trozos de delphi_upload (la puerta de la jaula a la entrada; no
      # atomica). La copia de la regla 11 del vault ya escribe por la puerta (P7 de la 1.29)
      ('Mcp.Tools.Workspace.pas', 'SubirNucleo'),
      # el log rota sus bloques y anade al vivo (C5: su propio fichero, append)
      ('Lsp.LogSink.pas', 'CierraBloque'), ('Lsp.LogSink.pas', 'Anade'),
      # la restauracion de la foto va por la puerta (EscribeBytes) salvo
      # una ruta que no cabe con el temporal del escritor (GUARD-028): directa, ya
      # aprobada por EscrituraDenegada, porque no devolverla perdia el fichero
      # (revisor de la noche del 10-oct, A-1)
      ('Lsp.TodoONada.pas', 'TFotoDeFicheros.Restaura'),
      # programas que NO son el servidor: escriben donde el servidor les dijo, ya
      # comprobado, o en el destino
      ('Mld.Captura.pas', 'GuardarPNG'), ('McpDesktopNode.dpr', 'RecogerCaptura'),
      ('FormRender.Fmx.pas', 'Atiende'), ('FormRender.Vcl.pas', 'GuardaPng'),
      # (lo convertido, en el --out que le da el servidor en su temporal, V71)
      ('FormRender.Comun.pas', 'ConvierteComoElIde'),
      ('McpRunJob.dpr', 'EscribePid'), ('McpRunJob.dpr', 'LanzarYVigilar'),
      ('McpRunJob.dpr', 'Anade'), ('McpRunJob.dpr', 'Arrancar'),
      # el token de las manos del portal: estado del NODO en el destino, fuera de la carpeta
      # que cada despliegue reescribe (B9 de la 1.28)
      ('Mld.DBus.pas', 'GuardaTokenDeLasManos'),
      ('DelphiStyleConvert.dpr', 'Convert'), ('DelphiStyleConvert.dpr', 'Defaults')],
     'EscribeTexto y EscribeBytes (Lsp.Puertas): LA puerta de escribir, con el LUGAR por parametro '
     '(jaula, IDE, casa, temporal, vault), entero o nada y con la copia que pida el lugar. 18 '
     'escritores iban por su cuenta (inventario del 9-oct-2026): el vault escribia encima, sin '
     'temporal; la semilla del vault, los informes, los mensajes de git y los .job sin puerta; '
     'get-sdk pisaba un .sdk del IDE sin copia y las libX.so se copiaban al sysroot sin preguntar'),
    ('borrar sin la puerta',
     r"TFile\.Delete\s*\(|\bDeleteFile\w*\s*\(|\bRemoveDir\w*\s*\(|TDirectory\.Delete\s*\(|"
     r"\bRemoveDirectory\w*\s*\(|\bBorraLoNuestro\s*\(|\bBorraNombre\s*\(|"
     # (J7 del cierre de la 1.34: borrar por un handle - su disposicion, o un DELETE_ON_CLOSE)
     r"\bSetFileInformationByHandle\w*\s*\(|\bFILE_FLAG_DELETE_ON_CLOSE\b",
     [# LA puerta de borrar fuera de la jaula (BorraFichero) y los temporales que los
      # escritores acaban de dejar (el suyo, la copia que no se llego a usar)
      ('Lsp.Puertas.pas', 'BorraFichero'), ('Lsp.Puertas.pas', 'SustituyePorBytes'),
      ('Lsp.Puertas.pas', 'SustituyePorRenombre'), ('Lsp.Puertas.pas', 'Coloca'),
      # la jaula: su borrado de lo que la operacion acaba de dejar, sus recorredores
      # (no cruzan enlaces; la puerta antes), la papelera y el deshacer
      # BorraNombre: borra un NOMBRE sin tocar los atributos del fichero (un enlace
      # duro de fuera los compartia: 11-oct y 20-oct-2026); su TFile.Delete es el
      # respaldo donde el sistema de ficheros no conoce la disposicion Ex
      ('Lsp.Guard.pas', 'BorraNombre'),  # (tambien su SetFileInformationByHandle: J7 de la 1.34)
      ('Lsp.Guard.pas', 'BorraLoNuestro'), ('Lsp.Capturas.pas', 'ConsumeAgentCapture'),
      # la captura propia que se reclama (se lee y se va con el handle: J7 de la 1.34)
      ('Lsp.Capturas.pas', 'ReclamaCaptura'),
      ('Lsp.Guard.pas', 'BorraArbolDentro'), ('Lsp.Guard.pas', 'VaciaDesechable'),
      ('Lsp.Changeset.pas', 'ApplyOneConAvisos'),
      # LA de quitar una carpeta VACIA, con los reintentos (C30 de la 1.28: estaba a pelo en seis;
      # QuitaCarpetasCreadas, MezclaArbol, RecogeVacias, BorrarNucleo y RemoveProfile ya la llaman)
      ('Lsp.Guard.pas', 'QuitaCarpetaConReintentos'),
      ('Lsp.TodoONada.pas', 'TFotoDeFicheros.Restaura'),
      # la copia recien hecha que no se uso y su marca: UNA, en Lsp.Guard desde la 1.23 (vivia en
      # FileOps y Lsp.Patch la escribia a mano: H7 de la revision del paisaje de Fable)
      ('Lsp.Guard.pas', 'QuitaMarcaDeDueno'), ('Lsp.Guard.pas', 'QuitaCopiaDeSeguridad'),
      ('Mcp.Tools.FileOps.pas', 'BorraDeVerdad'), ('Mcp.Tools.FileOps.pas', 'MoverNucleo'),
      # la cuarentena de una subida y el zip a medias de delphi_package: de la jaula,
      # lo que esa misma operacion dejo
      ('Mcp.Tools.Workspace.pas', 'SubirNucleo'),
      ('Mcp.Tools.Workspace.pas', 'TDelphiPackageTool.ExecuteWithParams'),
      # el log poda sus bloques viejos (C5)
      ('Lsp.LogSink.pas', 'Poda'),
      # programas que NO son el servidor: lo suyo, en el destino o en el temporal
      ('McpDesktopNode.dpr', 'RecogerCaptura'), ('McpRunJob.dpr', 'BorraPid'),
      ('McpRunJob.dpr', 'LanzarYVigilar')],
     'BorraFichero (Lsp.Puertas): LA puerta de borrar fuera de la jaula, con el LUGAR (casa, temporal, '
     'vault, IDE con copia); en la jaula, la papelera. Los temporales de remote-run y de git, el buzon y '
     'las purgas de la cache del disenador borraban con TFile.Delete o DeleteFile por su cuenta: detras '
     'de una union, fuera (revisor de P3, 9-oct-2026)'),
    # (las tres de abajo, del revisor de version de la 1.18.0: la de escribir no las veia)
    ('mover o copiar un arbol con la RTL', r"TDirectory\.(?:Move|Copy)\s*\(",
     [],
     'TDirectory.Move siguio cada union de dentro, copio lo de detras a la jaula y BORRO los originales '
     '(25-sep-2026): un arbol se mueve renombrando la carpeta (MueveArbol) y se copia sin cruzar enlaces '
     '(CopiaArbol); las funciones de arbol de la RTL no pertenecen al servidor (CLAUDE.md)'),
    ('crear una carpeta sin la puerta',
     r"\bForceDirectories\s*\(|\bCreateDir\s*\(|TDirectory\.CreateDirectory\s*\(|\bCreateDirectory\w*\s*\(",
     [('Lsp.Guard.pas', 'CrearCarpeta'),
      # un programa que NO es el servidor: la carpeta del estado del nodo en el destino (B9 de la 1.28)
      ('Mld.DBus.pas', 'GuardaTokenDeLasManos'),
      # otro: el lanzador, en el destino, la carpeta de los trabajos junto a la del proyecto que le
      # da PAServer, que un deploy no reescribe (CarpetaDeLosTrabajos, W16 de la 1.35)
      ('McpRunJob.dpr', 'LanzarYVigilar')],
     'CrearCarpeta (Lsp.Guard): crear una carpeta tolerando la carrera, detras de la puerta de quien la '
     'pide; otra que la creara por su cuenta seria otra puerta'),
    # (V19 de la 1.23) la marca hace que la entrada juzgue la CARPETA de la ruta y no la ruta: solo
    # donde la tool expande el comodin ella misma y juzga cada entrada que case
    ('un parametro de ruta que acepta un comodin en el nombre', r"\[ComodinEnNombre\]",
     [('Mcp.Tools.FileOps.pas', '*')],
     '[ComodinEnNombre] (Lsp.Attributes): con un comodin en el nombre, el suelo de la jaula y la forma '
     'larga miran su carpeta (CarpetaDelComodin). Solo el path de delphi_move y delphi_delete, que '
     'expanden el comodin y pasan cada entrada por su puerta; en otro parametro, la ruta con * llegaria '
     'a una tool que no la expande'),
    # (V19 de la 1.23, 25-oct-2026) estaba a mano en seis sitios, y en dos sin la puerta delante
    ('preguntar si existe lo que se va a leer, a mano',
     r"\(ReadPathDenied\([^()]*\)\s*=\s*''\)\s*and\s*\(?T(?:File|Directory)\.Exists\s*\(|"
     r"T(?:File|Directory)\.Exists\s*\([^()]*\)\s*and\s*\(ReadPathDenied\([^()]*\)\s*=\s*''\)|"
     r"\(ReadPathDenied\([^()]*\)\s*<>\s*''\)\s*or\s*not\s*\(?T(?:File|Directory)\.Exists\s*\(",
     [],
     'ExisteYSeLee (Lsp.Guard): la puerta de leer PRIMERO y despues si existe; lo de fuera ni se '
     'pregunta. La nota de una mudanza contaba un $I y una propiedad que salian de la raiz solo si lo de '
     'fuera existia (25-oct-2026): decia a quien no lo lee si estaba'),
    ('atributos o fechas sin la puerta',
     r"\bSetFileAttributes\w*\s*\(|TFile\.SetAttributes\s*\(|\bSetFileTime\s*\(|"
     r"TFile\.Set(?:CreationTime|LastWriteTime|LastAccessTime)\w*\s*\(",
     # (quitar y poner el +R, con LA guarda una vez: CambiaSoloLectura; el que vuelve al
     # restaurar una foto lo ponia Restaura a mano: J6 y D4 de la 1.34)
     [('Lsp.Guard.pas', 'CambiaSoloLectura'), ('Lsp.Guard.pas', 'BorraArbolDentro'),
      ('Lsp.Puertas.pas', 'PonFechaDeCreacion')],
     'Cambiar un atributo o una fecha ESCRIBE: los de hoy van detras de la puerta de su operacion (el +R '
     'de lo propio, restaurar una foto, la fecha de creacion de lo que el escritor acaba de sustituir); '
     'uno nuevo se revisa aqui'),
    # C5 de la 1.34: la clave de un item de coleccion (Columns[5].Header.Text) es un formato
    # NUESTRO (no hay otro juez): UN compositor (PrefijoDeItem, con su punto) y sus
    # lectores al lado (PropDeSuLinea, EsDeLaColeccion; ClaveNormal compara). Componer el
    # indice o leer el '[' / '].' de una clave en otro sitio es otro formato
    ('la clave de un item de coleccion a mano',
     r"'\['\s*\+\s*IntToStr|LastIndexOf\('\]\.'\)|\.Contains\('\['\)|StartsWith\([^)\n]*\+\s*'\['",
     # (EsDeLaColeccion lee por ClaveNormal: no casa con el patron y no es casa)
     [('Lsp.Styles.pas', 'PrefijoDeItem'), ('Lsp.Styles.pas', 'PropDeSuLinea')],
     'Lsp.Styles: la clave de un item la compone PrefijoDeItem y la leen PropDeSuLinea, '
     'EsDeLaColeccion y ClaveNormal (MismaClaveDePropiedad compara); habia un Contains(\'[\') '
     'en delphi_styles y un StartsWith(P + \'[\') en el set (revisores del cierre de la 1.34)'),
    # la firma (en literal o byte a byte, entera o sus letras) y el ancho y alto del IHDR
    # leidos de sus bytes 16..23
    ('la cabecera de un PNG',
     r"\$89\s*[,;]|Ord\('P'\)[^;\n]*Ord\('N'\)|\[\s*(?:1[6-9]|2[0-3])\s*\]\s*shl\s*(?:24|16|8)\b",
     [('Lsp.Png.pas', '*')],
     'Lsp.Png: la firma, los datos del IHDR y su lector, uno inverso del otro, para el servidor y el '
     'nodo (David, 11-oct-2026: "leer un png no lo vamos a desperdigar"; eran el escritor del nodo y '
     'dos lectores, uno con la firma entera y otro con sus tres letras)'),
    # 2an de la 1.18.2: el build iba por cmd.exe /c "rsvars.bat && msbuild ..." en la carpeta
    # del proyecto, y cmd busca 'msbuild' PRIMERO ahi: un msbuild.bat del agente corria con la
    # cuenta del servicio (medido el 13-oct contra produccion). No es una prohibicion: el
    # servidor ejecuta lo que necesite (David: "internamente podemos ejecutar lo que nos
    # convenga, es el agente el que no debe poder"), pero un shell nuevo se declara aqui con su
    # porque: que nada del agente decida que corre ni como
    # ...y no solo cmd: los otros interpretes de Windows (revisor de baterias,
    # 18-oct-2026: la regla solo conocia cmd y ComSpec)
    ('lanzar un shell', r"\bcmd(?:\.exe)?\s+/[cCkK]\b|\bcmd\.exe\b|\bComSpec\b|"
                        r"\b(?:powershell|pwsh|wscript|cscript|bash|mshta)(?:\.exe)?\b|\bsh\.exe\b",
     [],
     'Ningun shell en el servidor sin casa declarada: un shell busca en su carpeta actual, expande '
     'variables y lee metacaracteres, y es donde mas cuesta que nada del agente decida que se ejecuta. '
     'msbuild va por su ruta (Lsp.ProcessLaunch.ProgramaEnPath), sin cmd (2an de la 1.18.2)'),
    # git por su RUTA (1.19.0): se lanzaba 'git.exe ...' por su nombre, y a un nombre sin
    # carpeta CreateProcess lo busca PRIMERO en la carpeta del exe y en la ACTUAL del
    # proceso (por stdio, la de quien lanza el servidor: el repo del agente); medido el
    # 14-oct con una sonda inerte (test_git_por_ruta_119). Todo programa, por su ruta
    ('lanzar un programa por su nombre a secas', LANZA + r"\s*'[A-Za-z][\w.-]*(?:\.exe)?[ ']",
     [],
     'Ningun programa por su nombre: su ruta completa, encontrada donde el agente no escribe '
     '(ProgramaEnPath en el PATH del servidor, o la del IDE), y entre comillas (git.exe a secas '
     'hasta la 1.19.0, medido con una sonda inerte el 14-oct)'),
    # ...y tampoco COMPUESTA en una cadena que luego se lanza (GitLinea devolvia 'git.exe -c ...')
    ('una orden que empieza por un programa a secas',
     r"'(?:git|msbuild|cmd|paclient|adb|dcc\w*|brcc\w*|rsvars)(?:\.exe|\.bat)?\s+[-/\w\"]",
     [],
     'Una orden se compone con la RUTA del programa entre comillas (EnComillas(RutaDeGit) + ...), '
     'nunca con su nombre a secas al principio: quien la lance la buscaria en su carpeta actual'),
    # que guarda una propiedad de clase: un objeto suyo (TFont, sus sub-propiedades con
    # punto) o una REFERENCIA a un componente (PopupMenu, un Name). Vivia dentro de
    # TipoQueNoCasa (set); prop no la llamo y decia de un PopupMenu "set writes them
    # dotted" (1.20). Esta regla caza la COPIA; el olvido lo caza test_prop_ruta_120
    ('objeto propio o referencia a mano', r"Desciende\s*\([^)]*ID_COMPONENTE",
     [('Lsp.DesignerMeta.pas', 'TMetaTable.EsObjetoPropio'), ('Lsp.DesignerMeta.pas', 'RaizDeDiseno')],
     'EsObjetoPropio: si una propiedad de clase guarda un objeto suyo o una referencia a un '
     'componente; la piden set, prop y el filtro de info (1.20). RaizDeDiseno pregunta otra '
     'cosa con el mismo juez: si la clase juez de una raiz es un componente (un modulo)'),
    # el recorrido de una clase y sus descendientes: dos copias del mismo BFS sobre Hijas
    # (PublicadaEnDescendiente, PublicadasDeLaFamilia) y el filtro de info iba a ser la
    # tercera (1.20; propuesta de la auditoria de duplicados). La tabla lo llena al leerse
    ('recorrer la familia a mano', r"\bHijas\.TryGetValue\s*\(",
     [('Lsp.DesignerMeta.pas', 'TMetaTable.RecorreFamilia'), ('Lsp.DesignerMeta.pas', 'TMetaTable.Create')],
     'RecorreFamilia: AClase y sus descendientes por generaciones, con un visitante; la '
     'tabla solo llena Hijas al leerse (1.20)'),
    # el XML de proyecto (.dproj, .deployproj, .groupproj, .optset, el .sdk del IDE): UN
    # analisis, el de Lsp.Dproj, contrastado con MSXML -el juez que carga el IDE- por
    # test_oraculo_xml. Habia regex y Pos de etiquetas por todas partes, cada una con su
    # forma: quince en la mudanza, diez en el .groupproj, el ancla del Deploy que no veia el
    # Import con la Condition delante (1.20.1, medido contra los Samples). Tres formas: una
    # TRegEx con una etiqueta en el patron, un Pos/IndexOf/Contains de '<Etiqueta' y un
    # literal de regex sobre una etiqueta (la linea de continuacion de una TRegEx). Componer
    # un elemento nuevo (con XmlAtributo / XmlElemento) no es leerlo y no se caza. Medida
    # contra 7a3733d: 39 copias en 5 unidades; NO ve una aguja guardada en una constante (el
    # ANCHOR del Deploy, el Needle de ReadDproj) ni buscar un texto que no es una etiqueta
    # (Contains('minSdkVersion')): esas las caza el revisor, no esta regla
    ('leer o editar XML de proyecto a mano',
     r"TRegEx\.\w+\s*\([^;]*'[^']*</?[A-Za-z(]"
     r"|\b(?:Pos|PosEx|PosMin|IndexOf|LastIndexOf|Contains|StartsWith|EndsWith)\s*\(\s*'</?[A-Za-z]"
     r"|'[^']*</?[A-Za-z]\w*(?:\\s|\(\?:\\s)|\[\^<\]\*",
     [('Lsp.Docs.pas', '*'), ('Mcp.Tools.DelphiLsp.pas', 'TDelphiCompletionTool.ExecuteWithParams'),
      # el manifiesto de la copia de un ayudante: su UN compositor, que mete las clases COM
      # delante del cierre del que ya lleva el ayudante (1.27); no es XML de proyecto
      ('Lsp.FormRender.pas', 'ManifiestoDeClases')],
     'Por Lsp.Dproj (TramosDeEtiqueta, AtributosDeTramo, ValorDeTramo y sus escritores), que '
     'ni siquiera tiene estas formas: busca \'<\' + la etiqueta que le piden. Lsp.Docs lee el '
     'HTML de la ayuda, no XML de proyecto; la completion mira el texto <error> de un detalle '
     'del motor; el manifiesto de un ayudante lo compone ManifiestoDeClases'),
    # un juez de UTF-8 a mano (V106 de la 1.23.1): LooksUtf8 (Lsp.BuildRunner) miraba la FORMA de las
    # secuencias por sus mascaras y daba por UTF-8 lo que el decodificador rechazaba (sustitutos
    # CESU-8, sobrelargas); el juez es el de la RTL (Lsp.Codificacion.ValidUtf8, IsBufferValid)
    ('un juez de UTF-8 a mano', r"\band\s+\$(?:E0|F0|F8|C0)\s*\)\s*(?:=|<>)\s*\$(?:C0|E0|F0|80)\b", [],
     'ValidUtf8 (Lsp.Codificacion), el juez de la RTL: lo medible no se hardcodea'),
    # el comodin de las copias de la papelera (V106 de la 1.23.1): el sello va DETRAS del nombre
    # (TrashStampedName), y la mascara + '-*' que las recoge la escribian a mano el recorredor
    # (WalkFiles) y la llamada que recupera un lote
    ('el comodin de las copias de la papelera a mano', r"'-\*'",
     [('Lsp.Papelera.pas', 'MascaraDeCopias')],
     'MascaraDeCopias (Lsp.Papelera), junto a su nombrador TrashStampedName y su lector TrashOriginalName'),
    # el valor <cabeza>|<mensaje en partes> del ayudante de render, IGNORED= y NOTLOADED= (V106 de
    # la 1.23.1): se componia a mano tres veces y tenia dos lectores, y el de NOTLOADED= no leia
    # nada sin cabeza o sin separador
    # (F4 de los revisores de la 1.33: ReaderError guardaba 'origen|fichero|mensaje' sin LecturaEnPartes y
    # RespondeLoLeido lo partia con Split; la regla solo veia la forma con LecturaEnPartes)
    ('el valor cabeza-y-partes del ayudante a mano',
     r"\+\s*FR_PARTES_SEP\s*\+|\.(?:IndexOf|Split)\(\s*\[?\s*FR_PARTES_SEP\b",
     [('FormRender.Comun.pas', 'EnCabezaYPartes'), ('Lsp.FormRender.pas', 'PartesDeLectura'),
      ('Lsp.FormRender.pas', 'DeCabezaYPartes'), ('FormRender.Partes.pas', 'LecturaEnPartes')],
     'EnCabezaYPartes (FormRender.Comun) lo compone y DeCabezaYPartes (Lsp.FormRender), su inversa, '
     'lo lee: IGNORED= y NOTLOADED= son la misma forma'),
    # un texto cortado por la CABEZA a un tope (V106 de la 1.23.1): once sitios cortaban a mano sin la
    # guarda del par sustituto (un emoji en el tope dejaba medio caracter en la respuesta) y uno con
    # ella. Gramatica PROPIA y declarada (no hay juez de "esto es texto"): un Copy(X, 1, N) o un
    # X.Substring(0, N) a un tope que es una cifra de dos o mas o una CONSTANTE; un tope calculado (una
    # posicion) no es un corte de texto y no se mira. Las casas cortan lo que es ASCII por construccion
    # (un hash, un sello, un nombre ya saneado) o lo que va a un registro, no a una respuesta
    # (revisor del paisaje de la 1.26: siete copias se escapaban por la FORMA - un indice o una llamada en el
    # texto, Copy(Lineas[K], 1, N) o Copy(Trim(X), 1, N), y un tope con Min(N, Length(X)) -; ahora se miran)
    ('cortar un texto por la cabeza a mano',
     r"\bCopy\(\s*(?:[^;,()\[\]]|\[[^\]]*\]|\([^()]*\))+,\s*1\s*,\s*"
     r"(?:(?:\d{2,}|[A-Z_][A-Z_0-9]{2,})\s*\)|Min\(\s*(?:\d{2,}|[A-Z_][A-Z_0-9]{2,})\s*,)|"
     r"\.Substring\(\s*0\s*,\s*(?:(?:\d{2,}|[A-Z_][A-Z_0-9]{2,})\s*\)|Min\(\s*(?:\d{2,}|[A-Z_][A-Z_0-9]{2,})\s*,)",
     [('Lsp.DesignerMetaGen.pas', 'HuellaDeCarpetas'),      # un hash en hexadecimal
      ('Lsp.RemoteRun.pas', 'EnsureNodeCurrent'),           # el SHA-256 en hexadecimal de un nombre
      ('Lsp.Casa.pas', 'NombreDeAgente'),                   # un nombre que se sanea a ASCII
      ('Lsp.LogSink.pas', 'ClaveDeBloque')],                # un sello de fecha
     'PrincipioDeTexto (Lsp.Listas), el gemelo de FinalDeTexto: el corte que no parte un par sustituto'),
    # una LINEA de elemento -la sangria, el elemento, el salto- fuera de su compositor (V97 de la
    # 1.23.1): se componia a mano en seis sitios de cuatro unidades con tres saltos (sLineBreak, CRLF,
    # AppendLine), y dos <Key> de la plantilla iban sin el escritor del elemento. Tres formas: una
    # sangria literal delante de XmlElemento, un AppendLine de un XmlElemento y un elemento con su
    # valor entre la etiqueta y su cierre escritos a mano. Config lleva el salto del fichero que edita
    # (otra forma, sin sangria literal) y XmlSelector es otro escritor
    ('una linea de elemento XML a mano',
     r"'\s+'\s*\+\s*XmlElemento\s*\(|\bAppendLine\s*\([^;]*\bXmlElemento\s*\(|'\s*<(\w+)>'\s*\+[^']*\+\s*'</\1>'",
     [],
     'LineaXml (Lsp.Dproj): la sangria, el elemento por XmlElemento (escapado) y el salto; lo que se '
     'inserta en un fichero que ya existe, su escritor lo deja con el salto del fichero (medido, MideV97)'),
    # la Condition de un grupo o de un elemento del .dproj escrita o leida a mano:
    # '$(Base_X)'!='', '$(Cfg_N)'!='', '$(Platform)'=='X', '$(Config)'=='Y'. Los
    # nombradores y sus inversas viven en Lsp.Dproj, y la puerta del build las
    # evalua con EvaluaCondicion (revisor C, 21-oct-2026: nadie lo vigilaba)
    ('la Condition de un grupo del .dproj a mano',
     r"(?i)'\$\((?:base|cfg_)|''\$\((?:platform|config)\)''\s*[!=]=",
     [('Lsp.Dproj.pas', 'DefinerCondition'), ('Lsp.Dproj.pas', 'DeployGroupCondition'),
      ('Lsp.Dproj.pas', 'ConfigCondition')],
     'los nombradores de Lsp.Dproj (GroupCondition y ConfigDefinerCondition componen sin el '
     'literal; DefinerCondition, DeployGroupCondition y ConfigCondition lo llevan) y la inversa '
     'EsGrupoDeClave (sin literal: compone y compara); la puerta del build las evalua con '
     'EvaluaCondicion, no las compara'),
    # el grupo de VALORES de un build elegido o creado a mano - el grupo por su Condition
    # compuesta con un nombrador, o un definidor / grupo de valores escrito con su compositor -
    # fuera de su casa: GrupoDelBuild, AseguraGrupoDelBuild y PonPropiedadDelBuild (Lsp.Dproj),
    # donde el IDE escribe una opcion de una plataforma y una configuracion. Lo elegian cada uno
    # a su manera set-sdk / set-profile, add-searchpath y remove-searchpath (unificacion 1.22.0)
    ('elegir el grupo de un build a mano',
     r"GrupoConCondicion\s*\("
     r"|CondicionNormalizada\s*\([^;=]*\)\s*=\s*CondicionNormalizada\s*\(\s*(?:GroupCondition|DefinerCondition|ConfigDefinerCondition)\s*\("
     r"|PlataformaDeGrupo\s*\(|XmlGrupoDeValores\s*\(|XmlGrupoDefinidor",
     [('Lsp.Dproj.pas', '*'), ('Lsp.Scaffold.pas', '*')],
     'GrupoDelBuild / AseguraGrupoDelBuild / PonPropiedadDelBuild (Lsp.Dproj); delphi_create compone '
     'el .dproj entero con los nombradores (Lsp.Scaffold)'),
    # un <ItemGroup Condition="..."> del .deployproj compuesto a mano: lo componian cinco sitios
    # (el manifiesto de Android y el de las demas plataformas, el hueco y el grupo nuevo de
    # CompletaManifiesto, add-deployfile; revisor del 21-oct-2026)
    ('un ItemGroup de despliegue compuesto a mano',
     r"'\s*<ItemGroup\s",
     [('Lsp.Dproj.pas', 'XmlGrupoDeDespliegue')],
     'XmlGrupoDeDespliegue (Lsp.Dproj), con las entradas de XmlDeployFile dentro'),
    # una <DCCReference> compuesta a mano: delphi_create la componia dos veces al lado del
    # escritor de add-unit (revisor del 21-oct-2026)
    ('una DCCReference compuesta a mano',
     r"'\s*<DCCReference\s",
     [('Lsp.ProjectUnits.pas', 'DccRefXml')],
     'DccRefXml (Lsp.ProjectUnits): add-unit, el rename y delphi_create'),
    # el argumento de una directiva de fichero ($I, $R, $L) troceado a mano: el bucle de
    # DirectivasDeFichero y el Split()[0] de la vista FMX del renderizador, que con un {$R}
    # vacio leia fuera del array (EAccessViolation, medido el 18-oct-2026). Dos formas:
    # partir el Argumento de una directiva, o mirar si un caracter abre una ruta entre comillas
    ('trocear el argumento de una directiva a mano',
     r"\.Argumento\b[^;]*\.Split\s*\(|CharInSet\(\s*\w+\[\w+\]\s*,\s*\[''''\s*,\s*'\"'\]\s*\)",
     [('Lsp.Pascal.pas', 'TrozosDeDirectiva')],
     'TrozosDeDirectiva (Lsp.Pascal), junto a DirectivasPascal: lo usan la mudanza, la puerta '
     'del build y la vista FMX de los renderizadores'),
    # el resultado de un Split indexado a secas: con '' Delphi devuelve un array VACIO y [0]
    # lee fuera (EAccessViolation: 25-ago en delphi_edit, 26-sep en delphi_textedit, 18-oct en
    # la vista FMX; quedaban nueve en el servidor, cambiados por PrimerTrozo ese dia)
    ('indexar un Split a secas', r"\.Split\s*\([^;]*\)\s*\[", [],
     'PrimerTrozo (Lsp.Args), o el array en una variable con su Length mirado antes'),
    # la marca del grupo de clases que el IDE escribe en un modulo de datos: la
    # componia Lsp.Scaffold a mano y nadie la leia - un modulo de datos .dfm de
    # FMX se juzgaba con la VCL (corpus, 18-oct-2026)
    ('la marca CLASSGROUP del IDE a mano', r"'CLASSGROUP|\{%CLASSGROUP", [('Lsp.Pascal.pas', '*')],
     'GrupoDeClasesDe (el lector) y PseudoDirectivaGrupoDeClases (el compositor), en Lsp.Pascal'),
    # lo que es la raiz de un designer (form, frame, modulo) por el NOMBRE de una clase:
    # una lista (TFrame, TCustomFrame, TDataModule, TForm, TCustomForm, TForm3D) y un
    # sufijo en Lsp.ProjectUnits, 'frame' dentro del nombre en el ayudante, otra lista en
    # check-binding y una regex del ancestro (TForm*, TDataModule*, TFrame*): fallaban en
    # las 39 unidades de los Samples cuya cadena sale de la unidad (18-oct-2026). Tres
    # formas: el nombre solo entre comillas, mirar si un nombre contiene o acaba en
    # frame/datamodule (o empieza por TFrame, TForm...), y la alternancia de esos nombres en
    # una regex. Componer el fuente de una clase nueva (' = class(TFrame)') no es juzgar, y
    # el kind de delphi_create ('frame-vcl') no es una clase: no se cazan
    ('la raiz de un designer por el nombre de su clase',
     r"'(?:T(?:Custom)?Frame|T(?:Custom|CommonCustom)?Form(?:3D)?|TDataModule)'"
     r"|\b(?:Contains|EndsWith)\s*\(\s*'(?i:t?frame|t?datamodule)'"
     r"|\bStartsWith\s*\(\s*'(?i:tframe|tdatamodule|tform)'"
     r"|\b(?:Form|Frame|DataModule)\|(?:Form|Frame|DataModule)\b",
     [('Lsp.FormRender.pas', 'ClaseDelSustituto'), ('Lsp.DesignerMetaGen.pas', 'TGenerador.EsRaiz')],
     'RaizDeDiseno (Lsp.DesignerMeta: la cadena por el motor hasta la clase que la tabla conoce '
     'y su categoria por la jerarquia de la tabla) y su escritor y lector del <DesignClass> '
     '(DesignClassDeFrame, RaizDeDesignClass); en el ayudante, la clase CARGADA (EsFrame). '
     'Su casa: el sustituto que crea el ayudante (ClaseDelSustituto) y el generador de la '
     'tabla, que lee las raices del fuente por su identidad (EsRaiz)'),
    # el mensaje del lector de forms (Format(SPropertyException, ...) de TReader) partido
    # con un formato propio: el servidor lo partia con el INGLES y el RTL del ayudante habla
    # el idioma de Windows (rtl370.de/.fr/.ja; medido el 18-oct-2026: en aleman no nombraba
    # nada, set escribia sin juzgar y el lint perdia la linea). Dos formas: una regex sobre
    # el texto ingles, y el formato del RTL usado fuera de su casa. Mirar si una salida
    # CONTIENE ese texto (las baterias, los tests) no es partirlo
    ('el mensaje del lector de forms partido a mano',
     r"TRegEx\.\w+\s*\([^;]*'[^']*Error reading|\bSPropertyException\b",
     # (en FormRender.Partes desde DH6 de la 1.29: el conversor de estilos lo usa tambien, y
     # Lsp.Styles reconstruia el formato del suyo)
     [('FormRender.Partes.pas', 'LecturaEnPartes')],
     'LecturaEnPartes (FormRender.Partes): el ayudante o el conversor lo parte con el formato que '
     'lo compuso, en su idioma, y lo manda en partes (FR_PARTES_SEP); el servidor lo lee con '
     'PartesDeLectura (Lsp.FormRender)'),
    # que una linea de un form es un EVENTO, por el prefijo On: los de un TDataSet (AfterOpen,
    # BeforePost) y los de un TWebModule (BeforeDispatch) no lo llevan, y check-binding los
    # daba por buenos sin manejador o con el suyo en public (medido el 18-oct-2026). Dos
    # formas: el patron 'On' + identificador, y mirar si un nombre empieza por On
    # la clausula requires de un paquete leida con una regex: sobre el codigo con las
    # directivas en blanco, y add-requires la reescribia sin sus {$IFDEF} ni sus
    # comentarios (medido el 18-oct-2026: vcl pasaba a ser de todas las plataformas)
    ('la clausula requires leida con una regex', r"TRegEx\.\w+\s*\([^;]*'[^']*\brequires\b", [],
     'FindUses con la palabra (APalabra=requires): EL lector de las clausulas, con sus comentarios '
     'y sus ramas; y ReplaceUses, su escritor (Lsp.ClausulaUses)'),
    # que una linea es una SENTENCIA, por una lista de palabras clave (el aviso de un
    # metodo partido miraba asi la linea de encima, y dos declaraciones seguidas en un
    # interface avisaban; 18-oct-2026): donde esta cada cuerpo lo sabe el lector
    ('una sentencia por una lista de palabras clave',
     r"'\^\((?:\?:)?if\|while\|for\|case\b", [],
     'TUnidadPas (Lsp.PascalDecl): Cuerpos (entre el begin y el end de cada rutina) y '
     'FinDeclaraciones (donde acaban las declaraciones)'),
    ('un evento por el prefijo On',
     r"'(?:\\A|\^\(?)?On'\s*\+|StartsWith\(\s*'On'",
     [('Lsp.DesignerBinding.pas', 'EsEvento')],
     'EsEvento (Lsp.DesignerBinding): la tabla (Kind m, por la clase del objeto: ClasesDeLasLineas, '
     'y la raiz por JuezDeLaRaiz); el nombre solo donde la tabla no sabe, y ahi, declarado'),
    # lo que es una plataforma (de Windows, de Android, el ABI de su apk) por su nombre:
    # StartsWith('Win'), StartsWith('Android')... en ~20 sitios y SameText(P, 'Android64')
    # para el ABI, dos veces; y tres preguntas con una respuesta ("se compila aqui" por
    # "corre aqui" y por "despliega por PAServer"; censo de jueces, lote 2, 18-oct-2026).
    # Las filas de la tabla (llevan Sistema:) son la casa
    ('la familia de una plataforma por su nombre a mano',
     r"\.StartsWith\(\s*'(?:Win|Android|Linux|OSX|iOS)'|SameText\([^;]*'Android(?:64)?'\s*\)|"
     r"^(?!.*\bSistema\s*:).*'(?:arm64-v8a|armeabi-v7a)'", [],
     'la tabla PLATAFORMAS de Lsp.Dproj y sus preguntas: SistemaDePlataforma, SistemaDelPAServer, '
     'CorreEnEstaMaquina, ExtensionDeEjecutable, CarpetaDeLibreriasDelApk'),
    # una ruta LEIDA de un fichero, resuelta a mano: IsPathRooted da por completas "\x" y "X:y" y
    # GetFullPath las resolvia contra el PROCESO del servidor (A9 y A9b de la 1.23, la puerta del
    # build incluida). Las casas son las que solo preguntan si el texto cuelga de la carpeta
    ('una ruta leida resuelta a mano', r'\bTPath\.IsPathRooted\s*\(',
     [# (la mudanza y el nombre a secas de delphi_test preguntan desde la 1.35 a Lsp.Rutas.EsRutaConRaiz,
      # que no lanza con un '|' o unas comillas: revisor de correccion de la ronda 3)
      # un $I relativo se busca ademas por las carpetas; el completo o a medias, por RutaDesde
      ('Lsp.DesignerMetaGen.pas', 'TGenerador.TextoDeInclude'),
      # la rama de ReadOnlyPaths tras su juez (EntradaDeSitio ya nego lo a medias)
      ('Lsp.Settings.pas', 'ParseReadOnlyList')],
     'RutaDesde (Lsp.Rutas): como la lee quien la lee, desde su carpeta (msbuild en la del .dproj, el '
     'ayudante del render en la del form), y EsRutaAMedias para quien niega lo que no resuelve. El juez '
     'de los literales del render y la puerta del build miraban en la unidad del proceso lo que el '
     'ayudante y msbuild leen en la del form o la del proyecto (medido, test_rutas_a_medias_1230)'),
    # un grupo de una regex que puede no estar (opcional, o mas alla de los que hay) juzgado a mano con
    # Groups.Count: cuatro sitios cada uno a su manera (> 2, < 3, > 3 con Success) teniendo GrupoDe, el que
    # lo sabe (B5 del revisor del paisaje de la 1.28)
    ('un grupo de una regex juzgado a mano', r'\.Groups\.Count\b',
     [('Lsp.Regex.pas', 'GrupoDe')],
     'GrupoDe (Lsp.Regex, B5 de la 1.28): el valor del grupo, o vacio si no esta'),
    # el final de una edicion del disenador (cerrojo, el form es el que se juzgo, escribir) copiado en cada
    # comando: siete copias, y el delete tuvo el juez DENTRO del cerrojo (J9; C1-2 del revisor de la 1.28)
    ('el cerrojo y la comprobacion de lo juzgado a mano', r'(?<!function )\bCambioDesdeQueSeJuzgo\s*\(',
     [('Lsp.DesignerEdit.pas', 'EscribeLoJuzgado')],
     'EscribeLoJuzgado (Lsp.DesignerEdit, C1-2 de la 1.28): con el cerrojo, solo comprobar y escribir'),
    # la clave de "la linea L de ese fichero" compuesta a mano: estaba con '@' en el changeset y con '|' en la
    # herencia y el renombrado (B9 del revisor del paisaje de la 1.28)
    ('la clave de una linea de un fichero a mano',
     r"'@'\s*\+\s*ClaveDeRuta\b|ClaveDeRuta\([^;]*\)\s*\+\s*'[|@]'\s*\+\s*(?:IntToStr\(|\w+\.ToString\b)",
     [('Lsp.Rutas.pas', 'ClaveDeLinea')],
     'ClaveDeLinea (Lsp.Rutas, B9 de la 1.28)'),
    # el "y N mas" de una lista con tope compuesto a mano: seis sitios con cuatro textos, ademas de ConTope (K3
    # del paisaje de la 1.32.0). La familia, los textos del catalogo con 'and %d more' (Y_MAS)
    ('un "y N mas" de una lista con tope a mano', r"\bMsg\w*\(\s*(?:%s)\b" % '|'.join(Y_MAS),
     # su "y N mas" nombra las occurrence de las que no caben: otro dato que los elementos de la lista
     [('Lsp.Patch.pas', 'GuardaDeSangria')],
     'ConTope y ConTopeEnLineas (Lsp.Texts, K3 de la 1.32.0): cada uno con su texto'),
    # la re-sangria de un bloque por su cabecera escrita a mano: tres copias en Lsp.DesignerEdit (K12 del paisaje
    # de la 1.32.0). set parent= (MueveComponente) lleva el bloque a la sangria de su NIVEL, a proposito
    ('la re-sangria de un bloque a mano', r"\bResangra\s*\(",
     [('Lsp.DesignerEdit.pas', 'Resangradas'), ('Lsp.DesignerEdit.pas', 'MueveComponente')],
     'Resangradas (Lsp.DesignerEdit, K12 de la 1.32.0): de la sangria de su cabecera a la del fichero'),
    # el documento de un form "o nil" leido a mano: cinco copias del try / Lee <> '' / nil (B1 del paisaje de la
    # 1.32.0)
    ('el documento de un form o nil, leido a mano', r"\bLee\([^()]*\)\s*<>\s*''",
     [('Lsp.Styles.pas', 'TStyleDoc.LeeONil')],
     'TStyleDoc.LeeONil (Lsp.Styles, B1 de la 1.32.0): por EL abridor, o nil'),
]


def fuera(f):
    return any(('\\%s\\' % x) in f or ('/%s/' % x) in f for x in FUERA)


def unidades_de_vendor():
    """Las unidades de vendor/ que compila el servidor: las que nombra un .dpr de src (su
    juez). V47 de la 1.23: fuentes() no las recorria, y van dentro del binario."""
    vistas = set()
    for dpr in glob.glob(os.path.join(SRC, '**', '*.dpr'), recursive=True):
        if fuera(dpr):
            continue
        texto = open(dpr, encoding='utf-8-sig', errors='replace').read()
        for m in re.finditer(r"\bin\s+'([^']*\\vendor\\[^']*\.pas)'", texto, re.I):
            f = os.path.normpath(os.path.join(os.path.dirname(dpr), m.group(1)))
            if f.lower() not in vistas and os.path.isfile(f):
                vistas.add(f.lower())
                yield f


def fuentes():
    for f in glob.glob(os.path.join(SRC, '**', '*.pas'), recursive=True) + \
            glob.glob(os.path.join(SRC, '**', '*.dpr'), recursive=True):
        if not fuera(f):
            yield f
    yield from unidades_de_vendor()


def codigo(texto):
    """Las lineas sin comentarios (// { } (* *)) y sin Lsp.Texts aparte; los
    literales se quedan: los formatos SON literales."""
    out, en_llave, en_paren = [], False, False
    for linea in texto.split('\n'):
        res, i, en_cad = [], 0, False
        while i < len(linea):
            c = linea[i]
            if en_llave:
                if c == '}': en_llave = False
                i += 1; continue
            if en_paren:
                if linea.startswith('*)', i): en_paren = False; i += 2; continue
                i += 1; continue
            if c == "'":
                en_cad = not en_cad; res.append(c); i += 1; continue
            if not en_cad:
                if linea.startswith('//', i): break
                if c == '{': en_llave = True; i += 1; continue
                if linea.startswith('(*', i): en_paren = True; i += 2; continue
            res.append(c); i += 1
        out.append(''.join(res))
    return out


CABECERA = re.compile(r'^(?:class\s+)?(?:function|procedure|constructor|destructor)\s+([\w.]+)', re.I)


def funcion_de(lineas, n):
    """La rutina que contiene la linea n: la ultima cabecera de la columna 0,
    con su clase delante si es un metodo (TClase.Metodo)."""
    for k in range(n, -1, -1):
        m = CABECERA.match(lineas[k])
        if m:
            return m.group(1)
    return ''


def aciertos(regla, ficheros_texto):
    """Cada linea de codigo con el formato de la regla: (fichero, n, rutina, linea)."""
    nombre, formato, casas, _ = regla
    rx = re.compile(formato)
    for f, texto in ficheros_texto:
        if os.path.basename(f) == 'Lsp.Texts.pas':
            continue
        lineas = codigo(texto)
        for n, l in enumerate(lineas):
            # una cabecera (la declaracion de un lanzador) no es una llamada
            if rx.search(l) and not CABECERA.match(l.strip()):
                yield f, n, funcion_de(lineas, n), l


def casas_de(base, fn, casas):
    """Las casas en las que cae la rutina fn del fichero base: una casa con su
    clase delante (TClase.Metodo) es ESE metodo; sin ella, la rutina o el metodo
    de ese nombre en cualquier clase; '*' es el fichero entero."""
    return [(cf, cfn) for cf, cfn in casas
            if base == cf and (cfn == '*' or cfn.lower() in (fn.lower(), fn.split('.')[-1].lower()))]


def fuera_de_casa(regla, ficheros_texto):
    malos = []
    for f, n, fn, l in aciertos(regla, ficheros_texto):
        if not casas_de(os.path.basename(f), fn, regla[2]):
            malos.append('%s:%d (%s) %s' % (os.path.relpath(f, REPO), n + 1, fn or '-', l.strip()[:90]))
    return malos


def casas_sin_uso(regla, ficheros_texto):
    """Las casas declaradas en las que el formato ya no aparece."""
    usadas = set()
    for f, n, fn, l in aciertos(regla, ficheros_texto):
        usadas.update(casas_de(os.path.basename(f), fn, regla[2]))
    return [c for c in regla[2] if c not in usadas]


TEXTOS = [(f, open(f, encoding='utf-8-sig', errors='replace').read()) for f in fuentes()]
# (V47 de la 1.23) lo de vendor que compila el servidor entra en el recorrido: sin esto, una
# regla que lo mirase pasaria en verde sin haber visto nada
VENDOR = [f for f, _ in TEXTOS if '\\vendor\\' in f.lower() or '/vendor/' in f.lower()]
check('fuentes(): las unidades de vendor que nombra un .dpr del servidor entran (%d), MCPServer.ToolsManager '
      'entre ellas' % len(VENDOR), any(os.path.basename(f) == 'MCPServer.ToolsManager.pas' for f in VENDOR), VENDOR[:5])
check('las fuentes del grupo se leen (83 unidades el 6-oct-2026: al menos 70)', len(TEXTOS) >= 70, len(TEXTOS))

# el MUTANTE de cada regla: una copia plantada, fuera de su casa, que la
# regla tiene que cazar (y un comentario con el formato, que NO)
PLANTADO = {
    'una lista de las operaciones largas': "  L := ['delphi_move', 'delphi_delete'];",
    'una lista de las que se ponen en fila solas': "  L := ['delphi_build', 'delphi_test'];",
    'un fichero que nace acabado en salto a mano': "  if not Body.EndsWith(CRLF) then X := 1;",
    'una lista vacia dicha a mano': "  L := IfThen(X = '', '(none)', X);",
    'una fecha con los separadores de la region': "  S := FormatDateTime('yyyy-mm-dd hh:nn', Now);",
    'un numero con la coma de la region': "  S := FormatFloat('0.00', Escala);",
    'un contenedor creado o borrado a mano': "  CreaContenedor('x', AC);",
    'una posicion escrita a mano': "  O.AddPair('line0', TJSONNumber.Create(I));",
    'lo que ya estaba, comparado a mano': "  Estaban := Estaban + [L.Prop];",
    'los comandos de consulta de git, en otra lista': "  X := MatchText(C, ['status', 'diff', 'log']);",
    'una unit vacia compuesta a mano': "  S := Format('unit %s;'#13#10, [N]);",
    'la carpeta bin del IDE a mano': "  P := TPath.Combine(Raiz, 'bin');",
    'donde vive la libc de un sysroot a mano': "  F := TPath.Combine(Raiz, 'lib\\x86_64-linux-gnu');",
    'LocalSystem por el nombre de la cuenta': "  if SameText(Cuenta, 'SYSTEM') then X := 1;",
    'una lista de units de quien llama cortada a mano': "  N := L.Split([';', ','], TStringSplitOptions.ExcludeEmpty);",
    'el prefijo de la configuracion a mano': "  if StartsText('DELPHI_MCP_', N) then X := 1;",
    'los comandos de adb con dispositivo en otra lista': "  if MatchText(C, ['install', 'run', 'stop']) then X := 1;",
    'una linea del pintado del ayudante a mano': "  Responde(FR_SIZE, Format('%dx%d', [W, H]));",
    'una medida del ayudante a mano': "  Dentro := Format('%d,%d,%d,%d', [X, Y, W, H]);",
    'el _meta del protocolo moderno leido a mano': "  N := CampoDeTexto(Meta.GetValue(META_MCP_CLIENTE), 'name');",
    'la identidad propia compuesta a mano': "  TCurrentAgent := SESION_SIN_NOMBRE + FragmentoUnico;",
    'elegir el grupo de un build a mano': "  if GrupoConCondicion(Xml, GroupCondition(Plat), G) then",
    'un ItemGroup de despliegue compuesto a mano': "  B := '    <ItemGroup ' + XmlAtributo('Condition', C) + '>';",
    'una DCCReference compuesta a mano': "  R := '        <DCCReference ' + XmlAtributo('Include', I) + '/>';",
    'una linea de elemento XML a mano': "  R := R + '            ' + XmlElemento('Form', N) + CRLF;",
    'cortar un texto por la cabeza a mano': "  Msg := Copy(Salida.Trim, 1, 300);",
    'el comodin de las copias de la papelera a mano': "  for F in TDirectory.GetFiles(D, M + '-*') do",
    'un juez de UTF-8 a mano': "    if (B[I] and $E0) = $C0 then",
    'el codigo de Windows del nodo': "    if L.Contains(NODO_CODIGO_WIN + '5') then",
    'una linea del nodo leida a mano': "    if L.TrimLeft.StartsWith(NODO_CAPTURA) then",
    'el valor cabeza-y-partes del ayudante a mano':
        "  Responde(FR_NOT_LOADED, E.ClassName + FR_PARTES_SEP + LecturaEnPartes(E.Message));",
    'lanzar paclient': "  Output := RunCaptured('\"' + PaClient + '\" --timeout=20 \"' + P + '\"', 45000, E);",
    'lanzar un programa': "  Out := RunCapturedIn('\"' + Exe + '\" algo', Dir, 1000, C);",
    'escribir el registro': "  R := TRegistry.Create(KEY_WRITE);",
    'el SHA-256 fuera de su casa': "  H := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);",
    'la huella de un fichero fuera de su casa': "  if GetFileAttributesEx(PChar(F), GetFileExInfoStandard, @D) then X := 1;",
    'la clave del IDE leida sin su lector': "  if R.OpenKeyReadOnly(ClaveDelIde(AVersion, 'PlatformSDKs')) then",
    'partir en lineas a mano': "  for L in AOutput.Split([#13#10, #10]) do X := 1;",
    'la clave de una ruta real a mano': "  Vistos.Add(LowerCase(RealPath(Sub)));",
    'buscar en la lista de la biblioteca a mano': "  if TArray.BinarySearch<string>(Unidades, AName.ToLower, Ix) then X := 1;",
    'una peticion de render compuesta a mano': "  Pet := Default(TPeticionRender);",
    'las unidades de una carpeta a mano': "  if MatchText(TPath.GetExtension(F), ['.pas', '.dcu']) then X := 1;",
    'una ruta con el pliegue del idioma': "  Clave := AFichero.ToLower;",
    'el pliegue del idioma a mano': "  Cmd := Params.Command.Trim.ToLower;",
    'el pliegue invariante a mano': "  K := S.ToLowerInvariant;",
    'la clave de una ruta del disco a mano': "  K := ARuta.ToUpperInvariant;",
    'escribir la seguridad de un objeto': "  SetFileSecurityW(PChar(D), DACL_SECURITY_INFORMATION, @SD);",
    'comparar rutas como el sistema de ficheros':
        "  if AnsiCompareFileName(Copy(R, 1, Length(C)), C) = 0 then X := 1;",
    'las macros reservadas de msbuild, en un lector':
        "  T := 'MSBuildThisFileDirectory=' + Carpeta;",
    'un "dentro de" de dos rutas por texto': "  if Full.ToLower.StartsWith(Base.ToLower) then X := 1;",
    'el trozo de una ruta bajo una carpeta a mano':
        "  Rel := F.Substring(Length(IncludeTrailingPathDelimiter(Dir)));",
    'la linea de fallo del nodo': "      Writeln('  ', NODO_NO_PUDE, ' ', Bus.Error);",
    'lanzar un programa por su nombre a secas': "  Out := RunCapturedIn('git.exe status', '', 1000, C);",
    'una orden que empieza por un programa a secas': "  Linea := 'git.exe -c core.fsmonitor=false status';",
    'lanzar el conversor de estilos': "  Out := RunCapturedIn(ComillasSinEscape(Exe) + ' tobin', Dir, 1000, C);",
    'la carpeta de la biblioteca del IDE a mano': r"  Lib := ARaiz + '\lib\' + Plat + '\release';",
    'nombre de un .profile': "  F := TPath.Combine(Dir, Nombre + '.profile');",
    'listar los perfiles a mano': "  for F in TDirectory.GetFiles(Dir, '*.profile') do",
    'listar los SDK a mano': "  for F in TDirectory.GetFiles(Dir, '*.sdk') do",
    'listar la carpeta de perfiles del IDE a mano': "  for F in TDirectory.GetFiles(IdeProfilesDir(AVersion), '*.x') do",
    'la extension de un estilo a mano': "  if SameText(TPath.GetExtension(P), '.style') then X := 1;",
    'la jaula a mano': "  if Length(WorkspaceRoots) = 0 then Exit;",
    'los nombres de un trabajo remoto a mano': "  F := 'run-' + JobId + '.job';",
    'listar una carpeta sin saber si se dejo': "  for E in TDirectory.GetFileSystemEntries(Dir) do",
    'listar ficheros o carpetas sin saber si se dejo': "  for F in TDirectory.GetFiles(Dir, '*.pas') do",
    'nombre de un .sdk': "  F := TPath.Combine(Dir, Nombre + '.sdk');",
    'leer un designer binario a mano': "  Err := DesignerFileToText(APath, Texto);",
    'la nota de codificacion de un form a mano': "  N := NotaDeFormAncho(Nombre, Enc);",
    'un campo de conexion de un perfil': "  H := TagValue(Xml, 'Profile_host');",
    '.sdk leido a mano': "  if not S.ToLower.EndsWith('.sdk') then S := S;",
    'el manifiesto de despliegue a mano': "  F := TPath.ChangeExtension(D, '.deployproj');",
    'el SDK por defecto del IDE a mano': "  R.WriteString('Default_Linux64', NombreDeSdk(S));",
    'las subclaves de una clave a mano': "  R.GetKeyNames(L);",
    'la lista de raices de una negativa a mano': "  Exit(MsgFmt(SR_X_FMT, [P, string.Join(' | ', WorkspaceRoots)]));",
    'el comodin de una lista blanca a mano': "  if SameText(E.Trim, 'all') then Exit;",
    '__delphi-temp': "  if ContainsText(P, '\\__delphi-temp\\') then",
    '__delphi-patch': "  if ContainsText(P, '\\__delphi-patch\\') then",
    'el nombre de una carpeta del servidor juzgado a mano': "        if SameText(Nombre, TrashFolderName) then",
    'una extension juzgada con el locale': "  Result := MatchText(TPath.GetExtension(APath), SOURCE_EXTS);",
    'un perfil o un SDK del IDE elegido con el locale': "  if MatchText(AProfile.Trim, Sirven) then",
    'un nombre de Windows juzgado con el locale': "  Result := MatchText(ANombre, [VAULT_REGLAS, VAULT_INDICE]);",
    'un temporal de sustitucion escrito fuera de su nucleo': "  TFile.WriteAllBytes(Tmp, B);",
    'las ordenes de red de git a mano': "    if MatchText(Cmd, ['pull', 'fetch', 'push', 'ls-remote']) then",
    'una clausula uses nueva compuesta a mano':
        "    EstrenaClausula(AText, FinLinea, 'uses' + NL + '  ' + string.Join(', ', AFaltan) + ';');",
    'los nombres de los condicionales de Pascal a mano': "    else if MatchText(D.Nombre, ['ENDIF', 'IFEND']) then",
    'los nombres de las directivas de fichero a mano': "    if MatchText(X.Nombre, ['R', 'RESOURCE']) then",
    'las palabras de visibilidad de una clase a mano': "    if Vis = 'published' then",
    'la forma de una cadena que nombra codigo, a mano': "    for var T in S.Split([',', ';', '|']) do",
    'lo que compila un proyecto, por su nombre a mano': "  Fuente := DprDe(ADprojPath);",
    'una identidad que podria ser la del operador, a mano': "    TCurrentAgent := IdentidadPropia;",
    'una linea del juez del orden del ayudante a mano': "      Responde(FR_ORDER, ListaDelComponente(P + C.Name, O));",
    'una linea del conversor de estilos a mano': "  Writeln(SC_IGNORED + L);",
    'el nombre de un componente comparado con SameText': "    if SameText(C.Ruta, ANombre) then",
    'una etiqueta charset leida a mano': "  P := Pos('charset=', SinMayusculas(ATipo));",
    'el texto de un fuente del motor leido a mano': "    L := LeeTexto(APath, LUGARES_DEL_MOTOR);",
    'una excepcion como texto Clase: mensaje a mano': "          P.Detalle := E.ClassName + ': ' + E.Message;",
    'el borde de un identificador entero a mano': "      if ((P = 1) or not EsCaracterDeIdent(L[P - 1])) then",
    'un tamano WxH a mano': "  Return.AddPair('image', Format('%dx%d', [W, H]));",
    'la negativa de que no es un proyecto a mano': "    Exit(MsgFmt(SR_UNIT_PROJECT_EXT_FMT, [N]));",
    'las comillas dobles de un literal Pascal a mano': "  S := StringReplace(S, '''''', '''', [rfReplaceAll]);",
    'lo que abre una directiva de Pascal a mano': "  if Copy(T, P, 2).Equals('{$') then",
    'el trozo unico de la casa fuera de su nombrador': "  Tmp := ServerTempDir('sdk-' + FragmentoUnico);",
    'el agente de la llamada comparado a mano': "  if (Owner <> '') and not SameText(Owner, Me) then",
    'las palabras del protocolo del nodo a mano': "    Args := Args + ['tecla'] + Mods + [Code];",
    'la vista de codigo de un fuente del motor a mano': "      Vista.Text := CodigoPascal(TLspClient.LoadSourceText(APath));",
    'la negativa de un fichero de proyecto a mano':
        "  if EsRutaDeProyecto(P) then Exit(MsgFmt(SR_EDIT_FICHERO_DE_PROYECTO_FMT, [N]));",
    'las copias muertas del IDE por su nombre': "  if P.Contains('\\__history\\') then",
    'las barras de una ruta cambiadas a mano': "  P := APath.Trim.Replace('/', '\\');",
    'una subida por carpetas a mano': "  if (Padre = '') or SameText(Padre, D) then Break;",
    'el marco de un designer por su extension': "  if APath.EndsWith('.dfm', True) then Exit('vcl');",
    'la negativa de una plataforma compuesta a mano': "  Exit(MsgFmt(SR_PLATAFORMA_NO_VALIDA_FMT, [V, KnownPlatformsList]));",
    'una linea comparada con un ancla a mano': "      if ALines[I + J].Trim <> AOldLines[J].Trim then",
    'la negativa de un ancla repetida compuesta a mano':
        "      Exit(MsgFmt(SR_EDIT_ANCLA_NO_UNICA_FMT, [Length(Matches), S.Trim]));",
    'la negativa de un componente que no esta compuesta a mano':
        "  Exit(MsgFmt(SR_DESIGNER_COMPONENTE_NO_ESTA_FMT, [N, F, '', '']));",
    'el anuncio de una captura compuesto a mano':
        "      Return.AddPair('screenshotBytes', TJSONNumber.Create(TFile.GetSize(F)));",
    'el juicio de un enumerado o un conjunto a mano':
        "      Exit(MsgFmt(SF_DSGN_NO_ES_VALOR_FMT, [V, T, string.Join(', ', M)]));",
    'un booleano de msbuild comparado a mano':
        "  if SameText(EffectiveProperty(Xml, 'UsePackages', P, C), 'true') then",
    'la palabra que quita un valor a mano': "  Quitar := SameText(Sdk, 'none') or SameText(Sdk, 'default');",
    'la codificacion de un fichero nuevo elegida a mano': "  Enc := NewFileEncName;",
    'la clase de la raiz de un designer a mano': "  C := 'T' + AName;",
    'la negativa de la tabla del disenador leida': "  Result := Falta.Negativa;",
    'el nombre de una codificacion escrito a mano': "  Result.FEnc := 'utf8-bom';",
    'el salto que pide el agente traducido a mano': "  if SameText(A.Eol, 'lf') then",
    'la carpeta que es un fichero dicha a mano': "      Exit(MsgFmt(SR_LIST_IS_FILE_FMT, [Dir]))",
    'un paquete juzgado por su extension': "  EsPaquete := SameText(TPath.GetExtension(Dpr), '.dpk');",
    'StyleName o StyleLookup leidos con una regex': r"  M := TRegEx.Match(L, 'StyleName\s*=\s*''([^'']+)''');",
    'una mascara de fichero juzgada a mano': "  if not TPath.HasValidFileNameChars(Mascara, True) then",
    # las dos gramaticas de una orden del build (W37 de la 1.35)
    'los caracteres que cmd lee como orden, a mano': "  if CharInSet(C, ['&', '|', '<', '>']) then Exit;",
    'los parametros que nombran el programa de una tarea, a mano': "  if SameText(A, 'ToolExe') then Exit;",
    'los parametros que escriben o borran una ruta, a mano': "  if SameText(A, 'StampFileName') then Exit;",
    'los metadatos de ruta de msbuild, a mano': "  if SameText(M, 'relativedir') then Exit;",
    'las tareas que componen la linea de su programa, a mano': "  if MatchStr(T, ['dcc', 'brcc32']) then Exit;",
    'las carpetas de recursos de dcc, a mano': "  if SameText(N, 'DCC_TranslatedResourcePath') then Exit;",
    'las extensiones que se leen en ANSI sin BOM': "  if TieneExtension(Ruta, ['.ini', '.rc']) then",
    'la linea de un item de una coleccion leida a mano': r"  if TRegEx.IsMatch(T, '^item(\s*\[\d+\])?$') then",
    'el nombre de la carpeta de un dia': "  D := FormatDateTime('yyyymmdd', Now);",
    'reconocer la carpeta de un dia': "  if TRegEx.IsMatch(N, '^\\d{8}$') then",
    'la carpeta del servidor': "  D := ExtractFileDir(ParamStr(0));",
    'la carpeta de los informes o del correo sin el workspace': "  D := TPath.Combine(CarpetaDeInformes, Agente);",
    'la raiz de los informes o del correo compuesta a mano': "  D := ServerDir('reports');",
    'la extension de la marca de dueno': "  M := Copia + '.by';",
    "la forma 'srvX:'": "  U := 'srv' + LowerCase(Letra) + ':';",
    'el host virtual srvhost': "  H := '\\\\srvhost\\' + Resto;",
    'donde empieza una ruta en un texto, preguntado a mano': "  if CharInSet(CaracterPrevio(T, I), ['A'..'Z']) then Exit;",
    'un movimiento que puede copiar': "  if not MoveFile(PChar(A), PChar(B)) then Exit;",
    'la expansion de ida de una unidad virtual': "  V := ExpandDriveValue(V);",
    'la clave tool|parametro de las marcas': "  K := LowerCase(T) + '|' + TMCPSerializer.NormalizeKey(P);",
    'un paseo del arbol por cada mascara': "  for var Ext in MascarasDe(SOURCE_EXTS) do Fs := WalkFiles(D, Ext);",
    'la expansion de ida de una llamada con otro predicado': "  ExpandVirtualDrives(Args, EsNombreDeContenido);",
    'GetTempPath suelto': "  T := TPath.GetTempPath();",
    'el .dproj de un .dpr': "  D := ChangeFileExt(P, '.dproj');",
    'el .dproj compuesto a mano': "  D := Stem + '.dproj';",
    'el binario de Android en el apk compuesto a mano': "  B := 'lib' + Proyecto + '.so';",
    'una ruta leida resuelta a mano': "  if not TPath.IsPathRooted(Cand) then Cand := TPath.Combine(Dir, Cand);",
    'las extensiones de un proyecto a mano': "  if MatchText(TPath.GetExtension(F), ['.dproj', '.dpr']) then",
    'el .dpr de un .dproj': "  D := TPath.ChangeExtension(P, '.dpr');",
    'el juez del nombre de un perfil': "  if not TRegEx.IsMatch(Perfil, '^[A-Za-z0-9_.-]+$') then",
    'la gramatica de las lineas de un form': "  if L.Trim.EndsWith('= <') then",
    'un documento de lineas abierto sin su juez': "  Doc := TStyleDoc.Create(APath);",
    'el recorrido del parser con sus lineas': "  L := Parser.SourceLine - 1;",
    'un .rc leido a mano': "  for M in TRegEx.Matches(T, '^\\s*(\\w+)\\s+RCDATA\\s+\"([^\"]+)\"') do",
    'el argumento de una llamada a Register* leido a mano':
        "  for var Mt in TRegEx.Matches(T, '(?is)RegisterClass\\s*\\((.*?)\\)\\s*;') do",
    'la propiedad que elige las partes de un componente': "  if P.EndsWith('ClassName', True) then",
    'la clave del IDE en el registro': "  if Reg.OpenKeyReadOnly('SOFTWARE\\Embarcadero\\BDS\\' + Ver) then",
    'el numero de un nombre mDNS de adb leido a mano': "  C := Pos(').', Nombre);",
    'una linea de orden con comillas a mano': "  S := RunCaptured(Format('\"%s\" x', [Exe]), 1000, C);",
    'una carpeta del sistema leida del entorno': "  W := GetEnvironmentVariable('WINDIR');",
    'una operacion de paclient compuesta a mano': "  Ops := '--put=' + A;",
    'la raiz mas honda escrita a mano': "  if RutaDentroDe(R, Full) and (Length(R) > Length(Mejor)) then",
    'un nombre suelto juzgado a mano': "  if TPath.GetFileName(Nombre) <> Nombre then",
    'una unidad virtual bajo su letra compuesta a mano': "  R := Letra + Copy(V, Pos(':', V), MaxInt);",
    'el esquema de una direccion de git leido a mano': "  if Pos('://', Url) > 0 then",
    'la rama absoluta de una entrada de sitio': "  Full := TPath.GetFullPath(RaizSiUnidad(V));",
    'el significado de old/new': "  A.HasNew := (ANew <> '') or A.HasOld;",
    'lo que choca con fragment': "  if A.HasOld then Otros := 'old'",
    'la cadena de ancestros por el motor': "  if not Cadena.AncestroDe(F, L, F2, L2) then",
    'la puerta de escritura del vault': "  if VaultGovernance(Full) then",
    'vigilar una clave del registro': "  RegNotifyChangeKeyValue(H, True, REG_NOTIFY_CHANGE_LAST_SET, Ev, True);",
    'la forma de los atomos del RTL': "  N := Format('Delphi%.8X', [Pid]);",
    'un literal de form leido a mano': "  N := V.Trim(['''']);",
    'la gramatica de un numero de un form': r"  if TRegEx.IsMatch(V, '^-?\d+(?:\.\d+)?$') then",
    'una linea de propiedad de un form compuesta a mano': "  T := '  Size.Width = ' + FlotanteFmx(320);",
    # la de Lsp.DesignerEdit.AlObjetoCargado hasta el 7-nov-2026, que la regla no veia (C1-3 de la 1.28)
    'un valor de bloque preguntado a mano': "  if CharInSet(P.Valor[1], ['''', '#', '(', '<', '{']) then",
    'la regex de una linea de propiedad': r"  M := TRegEx.Match(L, '^(' + PATRON_IDENT_PUNTOS + ')\s*=\s*(.*)$');",
    'binario por el primer byte': "  if (B[0] = $FF) or EsFirmaFmx(B) then",
    'la distancia de edicion': "  D[J] := Min(Min(D[J] + 1, D[J - 1] + 1), P + C);",
    'el mas parecido': "  if EditDistance(A, C) < Mejor then",
    'la cadena de clases de la tabla': "  while Padres.TryGetValue(C, P) do",
    'la clave del nombre de un estilo': "  if SameText(O.StyleName, AStyleName) then",
    'convertir un designer con la RTL': "  ObjectBinaryToText(Bin, Texto);",
    'el conversor de forms fuera del ayudante de 32 bits': "  AText := DesignerBinarioATexto(ABytes);",
    'la sangria de un nivel de un designer': "  I := StringOfChar(' ', (Obj.Depth + 1) * 2);",
    'de que marco es un designer': "  if APath.EndsWith('.fmx', True) then",
    'el designer de una unidad': "  F := ChangeFileExt(Pas, '.dfm');",
    'la unidad de un form': "  P := ChangeFileExt(Dfm, '.pas');",
    'la forma de un designer': "  if TestStreamFormat(S) = sofBinary then",
    'leer la linea de objeto de un form': r"  I := TRegEx.IsMatch(Doc.Lines[N].Trim, '(?i)^inherited\b');",
    'el literal de cadena de un form a mano': "  T := Ind + 'Caption = ''' + Nombre + '''';",
    'el exe de un renderizador de forms': "  E := ServerDir('DelphiFormRenderVcl.exe');",
    'el exe del conversor de estilos': "      Mira(ServerDir, 'DelphiStyleConvert.*');",
    'lo que recibe ParamStr juzgado a mano': "  if AArg.Contains('\"') then",
    'una linea citada sin su corte': "    Warns.Add(MsgFmt(SF_DSGN_LINEA_AVISO_FMT, [I + 1, ALines[I].Trim, AMsg]));",
    'un $(X) recorrido a mano': "  P := Pos('$(', AValor);",
    # la de Lsp.Dproj.DestinoDeDespliegue hasta el 7-nov-2026, que la regla no veia (D8 de la 1.28)
    'una macro sustituida a mano':
        "  R := StringReplace(AtributoDeTramo(AXml, T, 'ProjectRoot', 'Name').Trim, '$(PROJECTNAME)', P, []);",
    'la autorizacion de X de Wayland a mano': "  M := Home + '/.mutter-Xwaylandauth.*';",
    'la cuenta leida del entorno': "  U := GetEnvironmentVariable('USERNAME');",
    'el texto del nodo codificado a mano': "  T := T.Replace('\"', '%22');",
    'las lineas del lanzador a mano': "  if L.StartsWith('___RC=') then",
    'un texto a JSON a mano': "  Q := TJSONString.Create(S);",
    'el SID del proceso a mano': "  GetTokenInformation(Tok, TokenUser, @B[0], N, N);",
    'un JSON leido a mano': "  O := TJSONObject.ParseJSONValue(T) as TJSONObject;",
    'una carpeta del servidor en una ruta por su texto': "  if P.Contains('\\' + TrashFolderName + '\\') then",
    'la orden del renderizador de forms': "  O := '\"' + Exe + '\" --path \"' + P + '\"';",
    'la linea de objeto de un form': "  L := 'object ' + Nombre + ': ' + Clase;",
    'un componente por su ruta en el renderizador': "  C := FindNestedComponent(ARaiz, ANombre);",
    'un flotante de un form': "  V := IntToStr(N) + '.000000000000000000';",
    'el end. de una unidad leido a mano': r"  if TRegEx.IsMatch(T, '(?im)^\s*end\s*\.') then",
    'la cabecera de una unidad leida a mano': r"  M := TRegEx.Match(T, '^\s*(program|library)\b');",
    'la seccion interface/implementation buscada a mano': r"  M := TRegEx.Match(T, '^[ \t]*' + ASec + '\b');",
    'la forma canonica de una ruta preguntada a Windows': "  N := GetLongPathName(PChar(P), @B[0], Length(B));",
    'decidir la codificacion de unos bytes': "  if (B[0] = $FF) and (B[1] = $FE) then K := ekUtf16LE;",
    'UTF-8 estricto preguntado a mano': "  if ValidUtf8(B, 0) then K := ekUtf8;",
    'una cadena ASCII preguntada a mano': "  for C in S do if Ord(C) > 127 then Exit(False);",
    'codificar el texto de un fichero para escribirlo': "  B := EncodeText(Texto, K);",
    'la regla de ida y vuelta preguntada a mano': "  if not BytesVuelvenIgual(B, K) then Exit;",
    'las extensiones de un fuente a mano': "  if MatchText(Ext, ['.pas', '.dpr', '.dpk', '.inc']) then X := 1;",
    'las extensiones de un designer a mano': "  if MatchText(TPath.GetExtension(P), ['.dfm', '.fmx']) then X := 1;",
    # la de Lsp.Changeset hasta el 18-oct-2026
    'las extensiones de un proyecto del IDE a mano':
        "  if MatchText(TPath.GetExtension(Op.Path), ['.dproj', '.groupproj', '.dpk']) and",
    'una pagina de codigos a mano': "  E := TEncoding.GetEncoding(1252);",
    'fijar la pagina ANSI': "  UsaPaginaAnsi(1251);",
    'las listas crudas de los sitios': "  for R in WorkspaceRoots do",
    'la zona de biblioteca cruda': "  for R in LibraryRoots do",
    'una linea de respuesta a mano': "  Result := Result + IfThen(Result <> '', #10, '') + Linea;",
    'los alias de siempre copiados': "  ALIAS = 'WinTypes=Winapi.Windows';",
    'los numeros del SDK de Android a mano': "  SDK = 'targetSdkVersion=35';",
    'leer sin la puerta': "  Xml := TFile.ReadAllText(Dproj);",
    'escribir sin la puerta': "  TFile.WriteAllText(Ruta, Texto, TEncoding.UTF8);",
    'borrar sin la puerta': "  TFile.Delete(Ruta);",
    'mover o copiar un arbol con la RTL': "  TDirectory.Move(Origen, Destino);",
    'crear una carpeta sin la puerta': "  ForceDirectories(Dir);",
    'un parametro de ruta que acepta un comodin en el nombre': "    [ComodinEnNombre]",
    # la de Mcp.Tools.Styles hasta el 25-oct-2026
    'preguntar si existe lo que se va a leer, a mano':
        "  Esta := (Ruta <> '') and (ReadPathDenied(Ruta) = '') and TFile.Exists(Ruta);",
    'atributos o fechas sin la puerta': "  SetFileAttributes(PChar(Ruta), FILE_ATTRIBUTE_NORMAL);",
    'la clave de un item de coleccion a mano': "  Clave := Coleccion + '[' + IntToStr(I) + '].' + Prop;",
    'la cabecera de un PNG': "  W := (B[16] shl 24) or (B[17] shl 16) or (B[18] shl 8) or B[19];",
    # la linea del build de hasta la 1.18.1
    'lanzar un shell': "  Orden := Format('cmd.exe /c \"\"%s\" && msbuild \"%s\"', [Rs, P]);",
    # la de TipoQueNoCasa hasta la 1.19
    'objeto propio o referencia a mano': "  if not F.Tabla.Desciende(AHoja.TypeId, ID_COMPONENTE) then",
    # la de PublicadaEnDescendiente hasta la 1.19
    'recorrer la familia a mano': "  if not Hijas.TryGetValue(Cola.Dequeue, Hs) then",
    # el de set-version hasta la 1.20.1
    'la Condition de un grupo del .dproj a mano': "  if Pos('$(Base_' + P + ')', Cond) > 0 then",
    'leer o editar XML de proyecto a mano':
        "  M := TRegEx.Match(Xml, '(?i)<VerInfo_MajorVer>([^<]*)</VerInfo_MajorVer>');",
    # el de MaestroDeVista hasta el 18-oct-2026
    'trocear el argumento de una directiva a mano': "  V := D.Argumento.Trim.Split([' ', #9])[0];",
    # el de PonFalloDelLanzador hasta el 18-oct-2026
    'indexar un Split a secas': "  AObj.AddPair('error', ASalida.TrimLeft.Split([#10])[0].Trim);",
    # la de Lsp.Scaffold hasta el 18-oct-2026
    'la marca CLASSGROUP del IDE a mano': "  S := '{%CLASSGROUP ''FMX.Controls.TControl''}';",
    # la de Lsp.ProjectUnits.RaizDeLaCadena hasta el 18-oct-2026
    'la raiz de un designer por el nombre de su clase': "    if SameText(AUltimo, 'TFrame') then Exit('TFrame');",
    # la de Lsp.FormRender.IgnoradaDeTexto hasta el 18-oct-2026
    'el mensaje del lector de forms partido a mano':
        r"  M := TRegEx.Match(ATexto, '\AError reading ([^.:\s]+)\.([^:\s]+): (.+)\z');",
    # la del aviso EDIT-101 de Lsp.Patch hasta el 18-oct-2026
    'una sentencia por una lista de palabras clave':
        "  S := TRegEx.IsMatch(E, '^(if|while|for|case|repeat|until|raise|exit|with|begin|try)\\b', [roIgnoreCase]);",
    # la de Lsp.ProjectUnits.ClausulaRequires hasta el 18-oct-2026
    'la clausula requires leida con una regex':
        r"  M := TRegEx.Match(Copy(Codigo, Cab.Fin, MaxInt), '^(\s*)(requires\b\s*(.*?);)', [roIgnoreCase]);",
    # la de Lsp.DesignerBinding hasta el 18-oct-2026
    'un evento por el prefijo On': "  PATRON_EVENTO = 'On' + PATRON_IDENT;",
    # la de Lsp.BuildRunner hasta el 18-oct-2026 (una de nueve)
    'la familia de una plataforma por su nombre a mano': "  if APlat.StartsWith('Android', True) then",
    # la de Lsp.References.ProjectsSearching hasta el 28-oct-2026 (una de nueve)
    'el filtro de lo que no es codigo de un paseo a mano':
        "  for F in WalkFiles(D, ['*.dproj']) do if not SkipBajoLaRaiz(F, D) then X := 1;",
    # la de Mcp.Tools.Vault.VaultGovernance hasta el 30-oct-2026 (V191)
    'un fichero de gobierno del vault nombrado a mano': "  if SameText(Name, 'MEMORY.md') then Exit(True);",
    # la del lint de estilos (Mcp.Tools.Styles.LintStyles) hasta el 28-oct-2026
    'un StyleLookup de un form leido a mano':
        "  if not (SameText(Prop, 'StyleLookup') and LeeLiteralDeForm(Valor, Lookup)) then Continue;",
    # una segunda copia de la regla del pintado de FMX (B11 de la 1.28)
    'quien recorta lo que pinta FMX': '  if P.ClipChildren or TControlCrack(P).SmallSizeControl then',
    # una segunda lectura de las plantillas que la ayuda de la 13.2 trae sin resolver (8-nov-2026)
    'las plantillas de la wiki de la ayuda leidas a mano': "  P := Pos('{{#multireplace:', S);",
    'el codigo de un mensaje de dcc leido a mano': "  if TRegEx.IsMatch(L, '\\b([EW]\\d+):') then",
    # las de Lsp.DesignerForma y Lsp.ClausulaUses hasta el 7-nov-2026 (B5 de la 1.28)
    'un grupo de una regex juzgado a mano': '  if M.Success and (M.Groups.Count > 2) then X := 1;',
    # las siete de Lsp.DesignerEdit hasta el 7-nov-2026 (C1-2 de la 1.28)
    'el cerrojo y la comprobacion de lo juzgado a mano': '      Result := CambioDesdeQueSeJuzgo(F, Antes, AntesPas);',
    # la de Lsp.Rename hasta el 7-nov-2026 (B9 de la 1.28)
    'la clave de una linea de un fichero a mano': "  Hechas.Add(ClaveDeRuta(P) + '|' + IntToStr(L0));",
    # una segunda regla de las propiedades del paquete de Android (revisores de la 1.30.1)
    'el prefijo de las propiedades del paquete de Android a mano': "  if StartsText('APK_', Nombre) then Exit;",
    # la forma de una ruta de la instalacion escrita otra vez: el recorrido de los targets del IDE la tenia
    # suya, sin escapes (revisores de la 1.30.1)
    'la forma de una ruta de la instalacion del IDE a mano':
        "  if StartsText('$(BDS)\\', R) and (Pos('$(', R, 2) = 0) then Exit;",
    # una segunda lectura de la carpeta como espacio de nombres (revisor del paisaje de la 1.31.1)
    'el fuente que el agente quiso decir, adivinado a mano': "  U := TPath.GetFileName(TPath.GetDirectoryName(P)) + '.' + N;",
    # las del paisaje de la 1.32.0 (K3, K12, B1)
    'un "y N mas" de una lista con tope a mano': '  Res.Add(MsgFmt(SF_EDIT_Y_MAS_FMT, [N - 8]));',
    'la re-sangria de un bloque a mano': '  B := B + [Resangra(L, Delta)];',
    'el documento de un form o nil, leido a mano': "  if TStyleDoc.Lee(P, Doc) <> '' then Doc := nil;",
}
# la familia del "y N mas" se lee del catalogo: sin ella la regla no mide nada (seis el 7-dic-2026)
check('los textos del "y N mas" se leen de Lsp.Texts (al menos 6: %s)' % ', '.join(Y_MAS),
      len(Y_MAS) >= 6 and 'SF_FILE_Y_MAS_FMT' in Y_MAS and 'SF_EDIT_Y_MAS_FMT' in Y_MAS, Y_MAS)
for regla in REGLAS:
    nombre = regla[0]
    planta = ('unit Plantado;\nimplementation\nprocedure CopiaAMano;\nbegin\n  // ' + PLANTADO[nombre] +
              '\n' + PLANTADO[nombre] + '\nend;\nend.\n')
    cazados = fuera_de_casa(regla, [('Plantado.pas', planta)])
    check('mutante "%s": la copia plantada se caza (y el comentario no)' % nombre,
          len(cazados) == 1 and ':6 ' in cazados[0], cazados)

# las otras dos formas de una linea de elemento a mano (V97): el AppendLine del .sdk de get-sdk y la
# <Key> de la plantilla de Scaffold, hasta el 28-oct-2026
REGLA_LINEA = next(r for r in REGLAS if r[0] == 'una linea de elemento XML a mano')
for forma in ("  Sb.AppendLine('    ' + XmlElemento('Profile_host', H));",
              "    '            <Key>' + CFG_DEBUG + '</Key>' + CRLF +"):
    cazados = fuera_de_casa(REGLA_LINEA, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                          'LineaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_LINEA[0], forma.strip()), len(cazados) == 1, cazados)

# las formas de la extension con el locale con una constante de la casa (A6 del revisor de la 1.28): las de
# Lsp.Extensiones.EsManifiesto y Lsp.Styles.LeeNombreDeCacheDelEstilo hasta el 7-nov-2026
REGLA_EXT = next(r for r in REGLAS if r[0] == 'una extension juzgada con el locale')
for forma in ("  Result := APath.Trim.EndsWith(EXT_MANIFIESTO, True);",
              "  Result := N.EndsWith(EXT_CACHE_ESTILO, True);"):
    cazados = fuera_de_casa(REGLA_EXT, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                        'ExtAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_EXT[0], forma.strip()), len(cazados) == 1, cazados)

# las clausulas nuevas de un paquete compuestas a mano (D9 del revisor de la 1.28): las de Lsp.ProjectUnits
# hasta el 7-nov-2026
REGLA_CLAUSULA = next(r for r in REGLAS if r[0] == 'una clausula uses nueva compuesta a mano')
for forma in ("  T := 'contains' + NL + '  ' + Entrada + ';';",
              "  C := 'requires' + NL + '  ' + string.Join(',' + NL + '  ', E) + ';';"):
    cazados = fuera_de_casa(REGLA_CLAUSULA, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                             'ClausulaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_CLAUSULA[0], forma.strip()), len(cazados) == 1, cazados)

# ...y la forma con SinMayusculas de cinco reglas (V108 de la 1.23.1): el pliegue de lo que no es
# una ruta cambio de forma, y las reglas que buscaban .ToLower dejaron de ver su copia (la casa de
# ExecutePatch se quedo sin uso; las otras cuatro, ciegas en silencio)
for nombre_regla, forma in (
        ('la seccion interface/implementation buscada a mano',
         "  if SinMayusculas(L.Trim) = 'implementation' then"),
        ('un "dentro de" de dos rutas por texto',
         "  if SinMayusculas(Full).StartsWith(SinMayusculas(Base)) then X := 1;"),
        ('la clave de una ruta real a mano', "  Vistos.Add(SinMayusculas(RealPath(Sub)));"),
        ('una ruta con el pliegue del idioma', "  Clave := SinMayusculas(AFichero);"),
        ('la clave del nombre de un estilo', "  N := SinMayusculas(O.StyleName);")):
    regla = next(r for r in REGLAS if r[0] == nombre_regla)
    cazados = fuera_de_casa(regla, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                     'PliegaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (nombre_regla, forma.strip()), len(cazados) == 1, cazados)

# ...y las formas que tres reglas no veian (C11 del revisor del paisaje del cierre de la 1.26): el agente a la
# derecha, con <> o en otra variable; el IF y el ELSE solos; la caja y la fase del ayudante
for nombre_regla, forma in (
        ('el agente de la llamada comparado a mano', "  if Dueno = CurrentAgent then"),
        ('el agente de la llamada comparado a mano', "  if TCurrentAgent <> Dueno then"),
        ('el agente de la llamada comparado a mano', "  if SameText(Dueno, Who) then"),
        ('los nombres de los condicionales de Pascal a mano', "    else if D.Nombre = 'ELSE' then"),
        ('los nombres de los condicionales de Pascal a mano', "    if D.Nombre = 'IF' then"),
        ('una linea del pintado del ayudante a mano', "  Responde(FR_PHASE, 'form');"),
        ('una linea del pintado del ayudante a mano', "  Responde(FR_BOX, R + '|' + C);"),
        # las dos mitades de F4 de los revisores de la 1.33, que la regla no veia
        ('el valor cabeza-y-partes del ayudante a mano',
         "  FIgnoradas.Add(Origen + FR_PARTES_SEP + Fichero + FR_PARTES_SEP + Message);"),
        ('el valor cabeza-y-partes del ayudante a mano', "    var Partes := S.Split([FR_PARTES_SEP], 3);")):
    regla = next(r for r in REGLAS if r[0] == nombre_regla)
    cazados = fuera_de_casa(regla, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                     'OtraFormaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (nombre_regla, forma.strip()), len(cazados) == 1, cazados)

# el trozo de una ruta bajo una carpeta, en sus otras formas (V106 de la 1.23.1): el Copy de la
# carpeta mas uno, una carpeta con nombre y su +1; el nombre de un COMPONENTE bajo su raiz
# (FormRender.Comun) no es una ruta y no se confunde
REGLA_TROZO = next(r for r in REGLAS if r[0] == 'el trozo de una ruta bajo una carpeta a mano')
for forma, cuenta in (("  Fuera.Add(Copy(F, Length(IncludeTrailingPathDelimiter(Folder)) + 1, MaxInt));", 1),
                      ("  D := Destino + E.Substring(Length(Origen));", 1),
                      ("  R := Common.Substring(Length(Shared) + 1);", 1),
                      ("  Exit(Nuevos[K] + Full.Substring(Length(Viejos[K])));", 1),
                      ("  Result := FindNestedComponent(ARaiz, ARuta.Substring(Length(ARaiz.Name) + 1));", 0)):
    cazados = fuera_de_casa(REGLA_TROZO, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                           'CortaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "el trozo de una ruta bajo una carpeta a mano": %s %s' % (
        'caza' if cuenta else 'no confunde', forma.strip()), len(cazados) == cuenta, cazados)

# la otra forma del filtro de un paseo (V114): el de discover por la ruta ABSOLUTA; el de quien
# nombra una carpeta de artefactos como raiz (delphi_list, la quiere ver) no se confunde
REGLA_PASEO = next(r for r in REGLAS if r[0] == 'el filtro de lo que no es codigo de un paseo a mano')
for forma, cuenta in (("  if SkipIdeArtifacts(F) then Continue;", 1),
                      ("  RootInArtifacts := SkipIdeArtifacts(IncludeTrailingPathDelimiter(Root));", 0)):
    cazados = fuera_de_casa(REGLA_PASEO, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                           'FiltraAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": %s %s' % (REGLA_PASEO[0], 'caza' if cuenta else 'no confunde', forma.strip()),
          len(cazados) == cuenta, cazados)

# una lista del operador (settings.ini o el entorno) se trocea por EL lector, EntradasDeLista (V128
# de la 1.23.1): eran cinco troceados y tres no recortaban ('a, b' dejaba ' b', que no casaba
# nunca). Solo en Lsp.Settings: fuera de ella un Split de ';' o ',' es de otros formatos (rutas de
# busqueda, conjuntos de un form...)
REGLA_LISTAS = ('una lista del operador troceada a mano', r"\.Split\(\s*\[\s*'[,;]'", [],
                'EntradasDeLista (Lsp.Settings): sin blancos ni comillas ni vacias, la coma solo en una lista '
                'de nombres; un troceado a mano dejaba la entrada " b" de "a, b" (V128, medido)')
SETTINGS = [(f, t) for f, t in TEXTOS if os.path.basename(f) == 'Lsp.Settings.pas']
check('la regla "%s": ninguno en Lsp.Settings' % REGLA_LISTAS[0],
      len(SETTINGS) == 1 and not fuera_de_casa(REGLA_LISTAS, SETTINGS), fuera_de_casa(REGLA_LISTAS, SETTINGS))
cazados = fuera_de_casa(REGLA_LISTAS, [('Lsp.Settings.pas', "unit Lsp.Settings;\nimplementation\nprocedure "
                                        "LeeAMano;\nbegin\n  // X := A.Split([';']);\n"
                                        "  X := A.Split([';'], TStringSplitOptions.ExcludeEmpty);\nend;\nend.\n")])
check('mutante "%s": la copia plantada se caza (y el comentario no)' % REGLA_LISTAS[0],
      len(cazados) == 1 and ':6 ' in cazados[0], cazados)

# las otras formas de lanzar: los lanzadores con nombre propio (fuera de su casa) y
# los otros interpretes (revisor de baterias, 18-oct-2026)
REGLA_LANZA = next(r for r in REGLAS if r[0] == 'lanzar un programa')
for forma in ("  if not CreateProcessConHandles(Cmd, nil, 0, nil, SI, PI) then Exit;",
              "  Ok := CreateProcessEnContenedor(C, Cmd, nil, 0, nil, SI, PI);"):
    cazados = fuera_de_casa(REGLA_LANZA, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                           'LanzaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_LANZA[0], forma.strip()), len(cazados) == 1, cazados)
REGLA_SHELL = next(r for r in REGLAS if r[0] == 'lanzar un shell')
for forma in ("  Cmd := '\"' + Sys32 + '\\WindowsPowerShell\\v1.0\\powershell.exe\" -NoProfile -Command ' + X;",
              "  Cmd := 'pwsh -c ' + X;", "  Cmd := Sys32 + '\\cscript.exe //nologo ' + X;",
              "  Cmd := Git + '\\bin\\bash.exe -c ' + X;"):
    cazados = fuera_de_casa(REGLA_SHELL, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                           'ShellAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_SHELL[0], forma.strip()), len(cazados) == 1, cazados)

# las otras formas del XML de proyecto a mano: un Pos de una etiqueta (ReadDproj), la linea
# de continuacion de una regex (el .groupproj) y un Contains; y lo que NO es leerlo: componer
REGLA_XML = next(r for r in REGLAS if r[0] == 'leer o editar XML de proyecto a mano')
for forma in ("  Op := Pos('<platform value=\"', Low, Scan);",
              "    '[ \\t]*<Projects\\s+Include=\"([^\"]*)\"\\s*(/>|>.*?</Projects>)', [roSingleLine]) do",
              "  if not Dproj.ToLower.Contains('<import ') then"):
    cazados = fuera_de_casa(REGLA_XML, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                         'LeeAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_XML[0], forma.strip()), len(cazados) == 1, cazados)
# las otras formas de la raiz por su nombre: el sufijo (DesignClassOf), 'frame' dentro
# (EsFrame del ayudante) y la regex del ancestro (InspectUnit), hasta el 18-oct-2026; y
# lo que NO es juzgar: el fuente de una clase nueva que compone el scaffold
REGLA_RAIZ = next(r for r in REGLAS if r[0] == 'la raiz de un designer por el nombre de su clase')
for forma in ("  else if Name.EndsWith('DataModule', True) then",
              "  Result := A.ToLower.Contains('frame');",
              "  if TRegEx.IsMatch(UltimoTrozo(T.Ancestro), '(?i)\\AT(?:Form|DataModule|Frame)') then"):
    cazados = fuera_de_casa(REGLA_RAIZ, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                          'RaizAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_RAIZ[0], forma.strip()), len(cazados) == 1, cazados)
# las otras dos formas de la pregunta de existir a mano: al reves (Lsp.DesignerEdit) y negada
# (Lsp.DesignerMeta), hasta el 25-oct-2026
REGLA_EXISTE = next(r for r in REGLAS if r[0] == 'preguntar si existe lo que se va a leer, a mano')
for forma in ("  F.HayPas := TFile.Exists(F.Pas) and (ReadPathDenied(F.Pas) = '');",
              "    if (ReadPathDenied(APas) <> '') or not TFile.Exists(APas) then"):
    cazados = fuera_de_casa(REGLA_EXISTE, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                            'ExisteAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_EXISTE[0], forma.strip()), len(cazados) == 1, cazados)
# la otra forma del mensaje del lector a mano: su formato del RTL fuera de su casa
REGLA_LECTOR = next(r for r in REGLAS if r[0] == 'el mensaje del lector de forms partido a mano')
cazados = fuera_de_casa(REGLA_LECTOR, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                        'PartesAMano;\nbegin\n  F := SPropertyException;\nend;\nend.\n')])
check('mutante "%s": tambien el formato del RTL fuera de su casa' % REGLA_LECTOR[0], len(cazados) == 1, cazados)
# la otra forma del evento por su nombre: mirar si empieza por On
REGLA_ON = next(r for r in REGLAS if r[0] == 'un evento por el prefijo On')
cazados = fuera_de_casa(REGLA_ON, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                    "EventoAMano;\nbegin\n  if Prop.StartsWith('On') then X := 1;\nend;\nend.\n")])
check('mutante "%s": tambien mirar si el nombre empieza por On' % REGLA_ON[0], len(cazados) == 1, cazados)
# las otras formas de la plataforma por su nombre: el ABI por SameText (BuildRunner y
# add-deployfile) y su literal suelto; y lo que NO se caza: una fila de la tabla
REGLA_PLAT = next(r for r in REGLAS if r[0] == 'la familia de una plataforma por su nombre a mano')
for forma in ("  if SameText(APlatform, 'Android64') then",
              "    Abi := 'armeabi-v7a';"):
    cazados = fuera_de_casa(REGLA_PLAT, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                          'PlataformaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_PLAT[0], forma.strip()), len(cazados) == 1, cazados)
FILA = fuera_de_casa(REGLA_PLAT, [('Plantado.pas', 'unit Plantado;\nimplementation\nconst\n'
    "  X: TPlataformaConocida = (Nombre: 'Android64'; Sistema: spAndroid; Maquina: 0; Abi: 'arm64-v8a');\nend.\n")])
check('mutante "%s": una fila de la tabla no se caza' % REGLA_PLAT[0], FILA == [], FILA)
COMPONE_CLASE = fuera_de_casa(REGLA_RAIZ, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
    "Compone;\nbegin\n  S := '  T' + ANombre + ' = class(TFrame)' + CRLF;\nend;\nend.\n")])
check('mutante "%s": componer el fuente de una clase nueva no se caza' % REGLA_RAIZ[0],
      COMPONE_CLASE == [], COMPONE_CLASE)
COMPONER = fuera_de_casa(REGLA_XML, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure Compone;\n'
    "begin\n  S := '<Platform ' + XmlAtributo('value', P) + '>True</Platform>';\nend;\nend.\n")])
check('mutante "%s": componer un elemento con XmlAtributo no se caza' % REGLA_XML[0], COMPONER == [], COMPONER)

# las otras formas de la cabecera de un PNG: la firma en literal y byte a byte (el
# escritor del nodo) y por sus letras (su lector)
REGLA_PNG = next(r for r in REGLAS if r[0] == 'la cabecera de un PNG')
for forma in ("  F: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);",
              "  Cab[0] := $89; Cab[1] := $50; Cab[2] := $4E; Cab[3] := $47;",
              "  if (B[1] <> Ord('P')) or (B[2] <> Ord('N')) or (B[3] <> Ord('G')) then Exit;"):
    cazados = fuera_de_casa(REGLA_PNG, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                         'LeeAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_PNG[0], forma.strip()), len(cazados) == 1, cazados)

# la otra forma de trocear el argumento de una directiva: el bucle a mano, por la comilla
# que abre una ruta (el de DirectivasDeFichero hasta el 18-oct-2026)
REGLA_TROZOS = next(r for r in REGLAS if r[0] == 'trocear el argumento de una directiva a mano')
cazados = fuera_de_casa(REGLA_TROZOS, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                        "TroceaAMano;\nbegin\n  if CharInSet(G[P], ['''', '\"']) then Q := P;\nend;\nend.\n")])
check('mutante "%s": tambien el bucle a mano (la comilla que abre una ruta)' % REGLA_TROZOS[0],
      len(cazados) == 1, cazados)

# una casa con su clase delante es ESE metodo y no otro del mismo nombre: la
# excepcion de una tool no tapa a sus hermanas de la unidad
REGLA_SITIOS = next(r for r in REGLAS if r[0] == 'las listas crudas de los sitios')
def metodo_plantado(clase):
    return ('unit Plantado;\nimplementation\nfunction %s.ExecuteWithParams: string;\nbegin\n'
            '  for R in WorkspaceRoots do\nend;\nend.\n' % clase)
OTRA = fuera_de_casa(REGLA_SITIOS, [('Mcp.Tools.Workspace.pas', metodo_plantado('TDelphiListTool'))])
check('mutante de la casa con clase: el mismo metodo de OTRA clase se caza', len(OTRA) == 1, OTRA)
SUYA = fuera_de_casa(REGLA_SITIOS, [('Mcp.Tools.Workspace.pas', metodo_plantado('TDelphiWorkspaceTool'))])
check('...y el de la clase declarada no', not SUYA, SUYA)

# las otras formas de la lista de designers: las mascaras de Lsp.Rename y de
# delphi_search, el orden inverso y el predicado reescrito (revisor propio
# de la 4.1, 9-oct-2026)
REGLA_DSG = next(r for r in REGLAS if r[0] == 'las extensiones de un designer a mano')
for forma in ("  for E in TArray<string>.Create('*.dfm', '*.fmx') do X := 1;",
              "  M := ['*.pas', '*.fmx', '*.dfm'];",
              "  if MatchText(Ext, DESIGNER_EXTS) then X := 1;",
              "  for var E in DESIGNER_EXTS do if SameText(E, Ext) then X := 1;",
              "  OTRA: array [0 .. 1] of string = ('.dfm', '.fmx');"):
    cazados = fuera_de_casa(REGLA_DSG, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                         'CopiaAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_DSG[0], forma.strip()), len(cazados) == 1, cazados)

# las otras formas de leer texto por su cuenta, y la que NO lo es (un
# TMemIniFile vacio que se llena con SetStrings desde la puerta)
REGLA_LEER = next(r for r in REGLAS if r[0] == 'leer sin la puerta')
def leer_plantado(forma):
    return fuera_de_casa(REGLA_LEER, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                       'LeeAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
for forma in ("  L := TFile.ReadAllLines(F);", "  Ini := TMemIniFile.Create(F, TEncoding.UTF8);",
              "  Ini := TIniFile.Create(F);", "  Lista.LoadFromFile(F);", "  R := TStreamReader.Create(F);",
              "  T := DecodeSourceBytes(TFile.ReadAllBytes(F));", "  B := TFile.ReadAllBytes(F);",
              "  S := TFileStream.Create(F, fmOpenRead or fmShareDenyNone);",
              "  S := TFileStream.Create(F, fmShareDenyWrite);", "  S := TFile.OpenRead(F);",
              "  S := TFile.Open(F, TFileMode.fmOpen, TFileAccess.faRead);", "  H := FileOpen(F, fmOpenRead);",
              "  H := CreateFile(PChar(F), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);",
              "  H := LoadLibraryEx(PChar(F), 0, LOAD_LIBRARY_AS_DATAFILE);",
              "  if GetFileVersionInfo(PChar(F), 0, N, @B[0]) then X := 1;",
              "  S := THashSHA2.GetHashStringFromFile(F, THashSHA2.TSHA2Version.SHA256);"):
    cazados = leer_plantado(forma)
    check('mutante "%s": tambien %s' % (REGLA_LEER[0], forma.strip()), len(cazados) == 1, cazados)
NO_CAZADO = leer_plantado("  Ini := TMemIniFile.Create('');")
check('...y un TMemIniFile vacio (lo llena SetStrings) no es una lectura', not NO_CAZADO, NO_CAZADO)
for forma in ("  S := TFileStream.Create(F, fmCreate);", "  S := TFileStream.Create(F, fmOpenReadWrite);"):
    NO_CAZADO = leer_plantado(forma)
    check('...y un TFileStream para ESCRIBIR no es una lectura (lo caza la regla de escribir): %s'
          % forma.strip(), not NO_CAZADO, NO_CAZADO)

# la otra forma de la raiz de los informes: Combine sobre la casa (V47 de la 1.23)
REGLA_INF = next(r for r in REGLAS if r[0] == 'la raiz de los informes o del correo compuesta a mano')
cazados = fuera_de_casa(REGLA_INF, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                     "RaizAMano;\nbegin\n  D := TPath.Combine(ServerDir, 'messages');\nend;\nend.\n")])
check('mutante "%s": tambien por Combine sobre la casa' % REGLA_INF[0], len(cazados) == 1, cazados)

# las otras formas de escribir por su cuenta (y una apertura para LEER, que no)
REGLA_ESCRIBIR = next(r for r in REGLAS if r[0] == 'escribir sin la puerta')
def escribir_plantado(forma):
    return fuera_de_casa(REGLA_ESCRIBIR, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                           'EscribeAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
for forma in ("  TFile.WriteAllBytes(Ruta, B);", "  TFile.Copy(A, B, True);", "  TFile.Move(A, B);",
              "  L.SaveToFile(Ruta);", "  W := TStreamWriter.Create(Ruta);",
              "  S := TFileStream.Create(Ruta, fmCreate);", "  MoveFileEx(PChar(A), PChar(B), 0);",
              "  CopyFile(PChar(A), PChar(B), False);", "  TFile.AppendAllText(Ruta, T);"):
    cazados = escribir_plantado(forma)
    check('mutante "%s": tambien %s' % (REGLA_ESCRIBIR[0], forma.strip()), len(cazados) == 1, cazados)
NO_CAZADO = escribir_plantado("  S := TFileStream.Create(Ruta, fmOpenRead or fmShareDenyNone);")
check('...y un TFileStream para LEER no es una escritura', not NO_CAZADO, NO_CAZADO)
# las que la primera forma no veia (revisor de P3: de 16 plantadas no cazaba ninguna)
for forma in ("  H := CreateFile(PChar(R), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, 0, 0);",
              "  S := TFileStream.Create(Ruta, fmOpenWrite);",
              "  S := TFileStream.Create(Ruta, fmOpenReadWrite or fmShareDenyWrite);",
              "  S := TFileStream.Create(Ruta,\n    fmCreate);",
              "  S := TFile.Create(Ruta);", "  S := TFile.OpenWrite(Ruta);",
              "  W := TFile.CreateText(Ruta);", "  TFile.Replace(A, B, C);",
              "  Ini := TIniFile.Create(Ruta); Ini.WriteString('a', 'b', 'c');",
              "  Ini.UpdateFile;", "  Zip.Open(Ruta, zmWrite);", "  Zip.ExtractAll(Dir);",
              "  H := FileCreate(Ruta);", "  RenameFile(A, B);", "  CopiaNuestra(A, B);",
              "  S := TFile.Open(Ruta, TFileMode.fmOpenOrCreate, TFileAccess.faWrite);",
              "  H := BeginUpdateResource(PChar(Exe), False);"):
    cazados = escribir_plantado(forma)
    check('mutante "%s": tambien %s' % (REGLA_ESCRIBIR[0], ' '.join(forma.split())), len(cazados) == 1, cazados)
NO_CAZADO = escribir_plantado("  H := CreateFile(PChar(R), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);")
check('...y un CreateFile para LEER no es una escritura', not NO_CAZADO, NO_CAZADO)

# las otras formas de borrar por su cuenta
REGLA_BORRAR = next(r for r in REGLAS if r[0] == 'borrar sin la puerta')
for forma in ("  System.SysUtils.DeleteFile(Ruta);", "  DeleteFileW(PChar(Ruta));", "  RemoveDir(Dir);",
              "  TDirectory.Delete(Dir, False);", "  RemoveDirectory(PChar(Dir));", "  BorraLoNuestro(Ruta);",
              "  BorraNombre(Ruta);", "  SetFileInformationByHandle(H, 21, @B, 4);",
              "  H := CreateFile(PChar(R), GENERIC_READ, 0, nil, OPEN_EXISTING, FILE_FLAG_DELETE_ON_CLOSE, 0);"):
    cazados = fuera_de_casa(REGLA_BORRAR, [('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure '
                                            'BorraAMano;\nbegin\n' + forma + '\nend;\nend.\n')])
    check('mutante "%s": tambien %s' % (REGLA_BORRAR[0], forma.strip()), len(cazados) == 1, cazados)

for regla in REGLAS:
    malos = fuera_de_casa(regla, TEXTOS)
    check('"%s" solo en su casa - %s' % (regla[0], regla[3]), not malos, '\n      ' + '\n      '.join(malos))

# "Solo puede encoger" (David, 8-oct-2026): una casa declarada en la que el
# formato ya no aparece es una puerta abierta para la proxima copia. La que
# pierde su uso se quita de la lista (y su porque se resuelve), no se excluye.
REGLA_DE_PRUEBA = ('de prueba', r"'zz'", [('Plantado.pas', 'ConUso'), ('Plantado.pas', 'SinUso'),
                                          ('Plantado.pas', 'TCon.Uso'), ('Otro.pas', '*')], '')
PLANTA_CASAS = ("unit Plantado;\nimplementation\nprocedure ConUso;\nbegin\n  X := 'zz';\nend;\n"
                "procedure SinUso;\nbegin\n  X := 'yy';\nend;\nprocedure TCon.Uso;\nbegin\n  X := 'zz';\nend;\nend.\n")
VACIAS = casas_sin_uso(REGLA_DE_PRUEBA, [('Plantado.pas', PLANTA_CASAS), ('Otro.pas', 'unit Otro;\nend.\n')])
check('mutante de la casa sin uso: se cazan la rutina y el fichero sin el formato, y solo esos',
      VACIAS == [('Plantado.pas', 'SinUso'), ('Otro.pas', '*')], VACIAS)
for regla in REGLAS:
    vacias = casas_sin_uso(regla, TEXTOS)
    check('"%s": cada casa declarada tiene uso (la deuda solo puede encoger)' % regla[0], not vacias, vacias)

# Dos sobrecargas de igual aridad que solo difieren en TArray<T> frente a T:
# DelphiLSP fuera de un proyecto no resuelve TArray<string> y revienta con la
# unidad entera (-32603; medido el 8-oct-2026, vault, decisions/delphilsp-
# sobrecargas-sin-proyecto: lo hizo WalkFiles de la 1.13.1 a la 1.17.0). Los
# agentes leen copias sueltas con delphi_symbols: en nuestras unidades no entra
# ninguna pareja asi (regla de la casa, punto 4 del rojo de S1, 1.18.0).
RX_RUTINA = re.compile(r'(?is)\b(?:function|procedure)\s+([\w.]+)\s*\(([^()]*)\)\s*(?::\s*[^;]+)?;'
                       r'((?:\s*(?:overload|virtual|override|static|inline|stdcall|cdecl|reintroduce|'
                       r'abstract|dynamic|register|safecall|deprecated|platform|experimental)\s*;)*)')
def tipos_de(params):
    tipos = []
    for grupo in params.split(';'):
        if ':' not in grupo:
            continue
        nombres, tipo = grupo.split(':', 1)
        tipo = re.sub(r'\s+', '', tipo.split('=')[0]).lower()
        nombres = re.sub(r'(?i)^\s*(?:const|var|out|constref)\s+', '', nombres)
        tipos += [tipo] * len([n for n in nombres.split(',') if n.strip()])
    return tuple(tipos)
def parejas_tarray(ficheros_texto):
    malas = []
    for f, t in ficheros_texto:
        firmas = {}
        for m in RX_RUTINA.finditer('\n'.join(codigo(t))):
            if 'overload' not in m.group(3).lower():
                continue
            firmas.setdefault(m.group(1).split('.')[-1].lower(), set()).add(tipos_de(m.group(2)))
        for nombre, fs in firmas.items():
            fs = sorted(fs)
            for i, a in enumerate(fs):
                for b in fs[i + 1:]:
                    if len(a) != len(b):
                        continue
                    distintas = [(x, y) for x, y in zip(a, b) if x != y]
                    if distintas and all(x == 'tarray<%s>' % y or y == 'tarray<%s>' % x for x, y in distintas):
                        malas.append('%s %s: %s / %s' % (os.path.basename(f), nombre, a, b))
    return malas
PLANTA_TARRAY = ('unit Plantado;\ninterface\n'
                 'function WalkFiles(const ADir: string; const AMasks: TArray<string>;\n'
                 '  AConPapelera: Boolean = False): TArray<string>; overload;\n'
                 'function WalkFiles(const ADir, AMask: string;\n'
                 '  AConPapelera: Boolean = False): TArray<string>; overload;\n'
                 'function Otra(const A: string; B: Integer): string; overload;\n'
                 'function Otra(const A: TArray<string>): string; overload;\n'
                 'implementation\nend.\n')
PLANTADAS = parejas_tarray([('Plantado.pas', PLANTA_TARRAY)])
check('mutante de las sobrecargas TArray<T>/T: la pareja de WalkFiles se caza, la de distinta aridad no',
      len(PLANTADAS) == 1 and 'walkfiles' in PLANTADAS[0], PLANTADAS)
MALAS = parejas_tarray(TEXTOS)
check('ninguna unidad tiene dos sobrecargas de igual aridad que solo difieran en TArray<T> frente a T '
      '(DelphiLSP revienta con ellas fuera de un proyecto)', not MALAS, MALAS)

# Toda puerta de este censo dice LISTA NEGRA en su cabecera. Este control
# mide la declaracion, NO que una lista negra sea completa.
LISTAS_NEGRAS = [
    ('Lsp.Args.pas','ShellArgDenied'),
    ('Lsp.Guard.pas','BorradoDenegado'),
]
def negra_declarada(texto,funcion):
    for m in re.finditer(r'(?m)^function '+re.escape(funcion)+r'\b',texto):
        antes=texto[:m.start()].rstrip()
        inicio=antes.rfind('{')
        if inicio>=0 and antes.endswith('}') and 'LISTA NEGRA' in antes[inicio:]:
            return True
    return False
# Una lista que imita a un juez que solo contesta en prosa (P21): se declara, y solo puede encoger. Las platforms de
# paclient, las palabras reservadas de dcc, las frases de adb sin dispositivo y los expertos del IDE (las tres
# ultimas, WHEN SEEN de F1 de la 1.29); cada una con su mutante. Y la regla de que editores de seleccion se le
# preguntan a una clase, la de DesignEditors.GetSelectionEditors repetida en el ayudante (revisor de la 1.32.0)
LISTAS_QUE_IMITAN = [('Lsp.Dproj.pas', 'PACLIENT_PLATFORMS'), ('Lsp.Pascal.pas', 'RESERVADAS'),
                     ('Mcp.Tools.Adb.pas', 'function DeviceGone'), ('FormRender.Comun.pas', 'EXPERTOS'),
                     ('FormRender.Comun.pas', 'function UnidadesQuePide'),
                     # P6 y P4 de la 1.32.0 (C4 de su revisor): los miembros de TAlignLayout/TAlign por
                     # grupo, y la forma de una coleccion de una clase que la tabla no tiene
                     ('Lsp.DesignerEdit.pas', 'function AlineadoPorPosicion'),
                     ('Lsp.DesignerEdit.pas', 'function VaComoBloque'),
                     # F1 de los revisores de la 1.33: el Align por defecto de una clase VCL sin cargarla
                     # (el juez, la clase cargada, contesta en preview y en ALIGNED=)
                     ('Mcp.Tools.Designer.pas', 'function DefaultAlign'),
                     # L8 de la revision 3 de la 1.35: las salidas de dcc (el juez, el dcctask.xml de la
                     # instalacion, dentro de una DLL de .NET)
                     ('Lsp.Dproj.pas', 'BUILD_OUTPUT_TAGS')]


def imita_declarada(texto, nombre):
    return re.search(r"\{ LISTA QUE IMITA A UN JUEZ[^}]*\}\s*" + re.escape(nombre), texto) is not None


for fichero, nombre in LISTAS_QUE_IMITAN:
    texto = next((t for f, t in TEXTOS if os.path.basename(f) == fichero), '')
    check('deuda declarada %s %s' % (fichero, nombre), imita_declarada(texto, nombre), fichero)
    check('mutante lista sin declarar %s' % nombre,
          not imita_declarada(texto.replace('LISTA QUE IMITA A UN JUEZ', 'sin declarar'), nombre))
# BUILD-083 (cierre de la 1.32.0, K9): los codigos de la cadena de Android en red viven en
# CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED (Lsp.BuildRunner: lista NUESTRA, declarada, que solo crece con una
# medida) y la nota los nombra (SN_BUILD_ANDROID_RED_FMT): los mismos, o la nota dice otra cosa que el juez
def codigos_de_k2(texto):
    m = re.search(r"CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED\s*:[^=]*=\s*\(([^)]*)\)", texto)
    return set(re.findall(r"'([^']+)'", m.group(1))) if m else set()


_BR_K2 = next((t for f, t in TEXTOS if os.path.basename(f) == 'Lsp.BuildRunner.pas'), '')
_K2_CONST = codigos_de_k2(_BR_K2)
_K2_NOTA = set(re.findall(r'\b(E\d{4}|MSB\d{4})\b', mc.catalogo().get('SN_BUILD_ANDROID_RED_FMT', '')))
check('BUILD-083: la nota nombra los codigos de CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED (%d), ni uno mas ni uno menos'
      % len(_K2_CONST), len(_K2_CONST) >= 4 and _K2_CONST == _K2_NOTA, (sorted(_K2_CONST), sorted(_K2_NOTA)))
check('mutante BUILD-083: un codigo de mas en la constante se caza',
      codigos_de_k2(_BR_K2.replace("'E0018')", "'E0018', 'E9999')")) != _K2_NOTA)

# ---- K10 del cierre de la 1.32.0: lo que lee el lector del IDE para una EDICION se apunta en F.LeidoPorElJuez,
# para mirarlo otra vez antes de escribir. TipoQueNoCasa preguntaba por un heredado del ancestro y no lo
# apuntaba (BuscaOPonHeredado si). BuscaElQueSeToca solo niega (no escribe nada) y HeredadoParaGet no lleva F
def heredados_sin_apuntar(texto):
    lineas = texto.splitlines()
    malas, vistas = [], set()
    for n, l in enumerate(lineas):
        if 'HeredadoSegunElIde(F.' not in l:
            continue
        r = funcion_de(lineas, n)
        # (ColeccionConLosAnadidos, F1 del cierre de la 1.34: como BuscaElQueSeToca, solo NIEGA - si no
        # niega, el set sigue por BuscaOPonHeredado, que si lo apunta)
        if r in vistas or r in ('BuscaElQueSeToca', 'ColeccionConLosAnadidos'):
            continue
        vistas.add(r)
        ini = next(k for k in range(n, -1, -1) if CABECERA.match(lineas[k]))
        fin = next((k for k in range(n + 1, len(lineas)) if CABECERA.match(lineas[k])), len(lineas))
        if not any('F.LeidoPorElJuez' in x and 'H.Leidos' in x for x in lineas[ini:fin]):
            malas.append(r)
    return malas


_DE_K10 = next((t for f, t in TEXTOS if os.path.basename(f) == 'Lsp.DesignerEdit.pas'), '')
check('K10: toda rutina que pregunta al lector del IDE por un heredado para una edicion apunta lo que leyo',
      'HeredadoSegunElIde(F.' in _DE_K10 and not heredados_sin_apuntar(_DE_K10), heredados_sin_apuntar(_DE_K10))
check('mutante K10: TipoQueNoCasa sin apuntarlo se caza',
      'TipoQueNoCasa' in heredados_sin_apuntar(
          _DE_K10.replace('        F.LeidoPorElJuez := F.LeidoPorElJuez + H.Leidos;', '')))
for fichero,funcion in LISTAS_NEGRAS:
    texto=next(t for f,t in TEXTOS if os.path.basename(f)==fichero)
    check('deuda declarada '+fichero+' '+funcion,negra_declarada(texto,funcion))
    check('mutante cabecera sin declarar '+funcion,
          not negra_declarada(texto.replace('LISTA NEGRA','sin declarar'),funcion))

# ---- Lo que matamos, lo limpiamos (18-oct-2026): un TerminateProcess o un
# TerminateJobObject nuestro deja en la tabla de la sesion los atomos globales
# del RTL del muerto (Lsp.AtomosRtl): cada unidad que mata, limpia
# (BorraAtomosDeProceso tras el kill, BorraAtomosPropios antes de matarse).
# McpRunJob.dpr es el ayudante de LINUX de remote-run: alli no hay atomos.
MATA = re.compile(r'\bTerminate(?:Process|JobObject_?)\s*\(')
LIMPIA = re.compile(r'\bBorraAtomos(?:DeProceso|Propios)\b')
def matan_sin_limpiar(ficheros_texto):
    malas = []
    for f, t in ficheros_texto:
        if os.path.basename(f) == 'McpRunJob.dpr':
            continue
        c = '\n'.join(codigo(t))
        if MATA.search(c) and not LIMPIA.search(c):
            malas.append(os.path.basename(f))
    return malas
check('mutante de lo que matamos: una unidad que mata sin limpiar se caza',
      matan_sin_limpiar([('Plantado.pas', 'unit Plantado;\ninterface\nimplementation\nprocedure P;\nbegin\n'
                                          '  TerminateProcess(H, 1);\nend;\nend.\n')]) == ['Plantado.pas'])
MATAN = matan_sin_limpiar(TEXTOS)
check('lo que matamos, lo limpiamos: toda unidad con TerminateProcess/TerminateJobObject borra los atomos '
      'del RTL del muerto (Lsp.AtomosRtl; la maquina se cayo el 18-oct-2026)', not MATAN, MATAN)

# ---- EL ENTORNO DE UN HIJO (1.27, revisor del paisaje P3): CreateProcessConHandles acepta un entorno nil, que
# hereda el del servidor ENTERO (el token de la consola incluido). La regla vive en EntornoDelHijo (Lsp.Sandbox) y
# la preguntan los cuatro que lanzan; test_entorno_hijos_127 mide uno (paclient). Aqui: toda rutina que lanza con
# CreateProcess* da el bloque de EntornoDelHijo o EntornoSinConfiguracion, o en el contenedor EntornoDelContenedor (el
# del sistema, sin el de la cuenta del servicio: Z4#2 de la 1.35). Fuera: la primitiva (Lsp.ProcessLaunch)
# y el lanzador del destino (McpRunJob: hereda el de PAServer, alli).
LANZA_HIJO = re.compile(r'\bCreateProcess(?:ConHandles|EnContenedor|W)?\s*\(')
SIN_ENTORNO_CASAS = ('Lsp.ProcessLaunch.pas', 'McpRunJob.dpr')
def lanzan_sin_entorno(ficheros_texto):
    malos = []
    for f, t in ficheros_texto:
        if os.path.basename(f) in SIN_ENTORNO_CASAS:
            continue
        lineas = codigo(t)
        for n, l in enumerate(lineas):
            if LANZA_HIJO.search(l) and not CABECERA.match(l.strip()):
                ini = n
                while ini > 0 and not CABECERA.match(lineas[ini]):
                    ini -= 1
                fin = n + 1
                while fin < len(lineas) and not CABECERA.match(lineas[fin]):
                    fin += 1
                if not re.search(r'\bEntorno(?:DelHijo|SinConfiguracion|DelContenedor)\b', '\n'.join(lineas[ini:fin])):
                    malos.append('%s:%d (%s)' % (os.path.basename(f), n + 1, funcion_de(lineas, n)))
    return malos
check('mutante del entorno de un hijo: una rutina que lanza sin EntornoDelHijo se caza',
      lanzan_sin_entorno([('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure Lanza;\nbegin\n'
                                           '  CreateProcessConHandles(Cmd, nil, 0, nil, SI, PI);\nend;\nend.\n')])
      == ['Plantado.pas:5 (Lanza)'])
SIN_ENTORNO = lanzan_sin_entorno(TEXTOS)
check('el entorno de un hijo: toda rutina que lanza con CreateProcess* le da el bloque de EntornoDelHijo '
      '(nada de la configuracion del servidor; colaterales de A1 de la 1.27)', not SIN_ENTORNO, SIN_ENTORNO)
# ...y msbuild, que expande los $(VAR) del .dproj del agente, sin las variables de la CUENTA (S6 de la revision 3 de
# la 1.35, medido: una volvia al agente en un F2613): EntornoSinLaCuenta, no EntornoSinConfiguracion
_BUILD_RUNNER = next((t for f, t in TEXTOS if os.path.basename(f) == 'Lsp.BuildRunner.pas'), '')
# (en una linea de CODIGO, la asignacion: una subcadena la cumplia un comentario; revisor del paisaje, ronda 4)
ENTORNO_DE_MSBUILD = re.compile(r'^\s*var EntornoMsBuild := (\w+)\(EntornoDelBuild\(', re.M)
check('mutante del entorno de msbuild: un comentario que lo nombra no cuenta, la asignacion si',
      not ENTORNO_DE_MSBUILD.search('  // var EntornoMsBuild := EntornoSinLaCuenta(EntornoDelBuild(I, T));\n')
      and ENTORNO_DE_MSBUILD.search('  var EntornoMsBuild := EntornoSinLaCuenta(EntornoDelBuild(I, T));\n'))
_ASIGNADO = ENTORNO_DE_MSBUILD.findall(_BUILD_RUNNER)
check('msbuild sin las variables de la cuenta: su entorno es EntornoSinLaCuenta(EntornoDelBuild(...))',
      _ASIGNADO == ['EntornoSinLaCuenta'], _ASIGNADO)
# ...y lo que corre en el CONTENEDOR (el codigo del agente), con EL entorno del contenedor: un lanzamiento dentro
# (RunCapturedEnContenedor, TProcesoVivo.Create, CreateProcessEnContenedor) o no da entorno (el lanzador pone
# EntornoDelContenedor) o lo compone con EntornoDelContenedor(...); ninguno de los que componen el del SERVIDOR en
# su llamada (L4 de la revision 3 de la 1.35: hoy los cuatro lo cumplen; el quinto lanzador, tambien)
LANZA_EN_CONTENEDOR = re.compile(r'\b(RunCapturedEnContenedor|TProcesoVivo\.Create|CreateProcessEnContenedor)\s*\(')
ENTORNO_DEL_SERVIDOR = re.compile(r'\b(EntornoSinConfiguracion|EntornoSinLaCuenta|EntornoDelHijo|EntornoDelBuild|'
                                  r'LineasDelEntorno|GetEnvironmentStrings)\b')
def contenedor_con_el_del_servidor(ficheros_texto):
    malos = []
    for f, t in ficheros_texto:
        t = '\n'.join(codigo(t))  # sin comentarios, con la numeracion intacta (revisor del paisaje, ronda 5)
        for m in LANZA_EN_CONTENEDOR.finditer(t):
            # la llamada hasta SU parentesis de cierre (no hasta el ';': un 'if ... then Lanza(...) else' llevaba la
            # otra rama)
            nivel, fin = 0, len(t)
            for i in range(m.end() - 1, len(t)):
                nivel += {'(': 1, ')': -1}.get(t[i], 0)
                if nivel == 0:
                    fin = i
                    break
            trozo = t[m.start():fin]
            for e in ENTORNO_DEL_SERVIDOR.findall(trozo):
                malos.append('%s:%d (%s)' % (os.path.basename(f), t.count('\n', 0, m.start()) + 1, e))
    return malos
check('mutante del entorno del contenedor: un lanzamiento dentro con el del servidor se caza',
      contenedor_con_el_del_servidor([('Plantado.pas', 'unit Plantado;\nimplementation\nprocedure Lanza;\nbegin\n'
                                      '  S := RunCapturedEnContenedor(Cmd, Dir, AC, 1000, C, V, phConsola,\n'
                                      '    EntornoSinConfiguracion([\'X=1\']));\nend;\nend.\n')])
      == ['Plantado.pas:5 (EntornoSinConfiguracion)'])
CONTENEDOR_AJENO = contenedor_con_el_del_servidor(TEXTOS)


def llamadas_al_contenedor(ficheros_texto):
    """Las LLAMADAS (no las declaraciones: su linea empieza por function/constructor/procedure) que lanzan dentro."""
    n = 0
    for _f, t in ficheros_texto:
        t = '\n'.join(codigo(t))
        for m in LANZA_EN_CONTENEDOR.finditer(t):
            linea = t[t.rfind('\n', 0, m.start()) + 1:m.start()].strip().lower()
            if not linea.startswith(('function', 'constructor', 'procedure')):
                n += 1
    return n


# (la cuenta, de LLAMADAS: con las declaraciones, las cinco de ellas solas ya pasaban; revisor del paisaje, ronda 4)
_LLAMADAS = llamadas_al_contenedor(TEXTOS)
check('el entorno del contenedor: ningun lanzamiento dentro lleva el del servidor (L4 de la revision 3 de la 1.35)',
      not CONTENEDOR_AJENO and _LLAMADAS >= 5, (CONTENEDOR_AJENO, _LLAMADAS))

# ---- LO QUE EL BUILD LEE (A9 de la 1.27; revisor del paisaje P4): se juzga con LUGARES_DEL_BUILD (la jaula y la
# biblioteca del IDE). Cuatro puertas del build juzgaban con el del MOTOR (que tiene los lugares del IDE: su AppData,
# los .profile) o con el del agente, y dcc leia el AppData del IDE. Ni uno ni otro en Lsp.BuildRunner; FuentesBajo
# pregunta por el agente a proposito (son sugerencias para el).
JUEZ_AJENO = re.compile(r'\bLUGARES_DEL_MOTOR\b|\bReadPathDenied\s*\(')
def juez_ajeno_en_el_build(ficheros_texto):
    malos = []
    for f, t in ficheros_texto:
        if os.path.basename(f) != 'Lsp.BuildRunner.pas':
            continue
        lineas = codigo(t)
        for n, l in enumerate(lineas):
            if JUEZ_AJENO.search(l) and funcion_de(lineas, n) != 'FuentesBajo':
                malos.append('Lsp.BuildRunner.pas:%d (%s) %s' % (n + 1, funcion_de(lineas, n), l.strip()[:80]))
    return malos
check('mutante de lo que el build lee: una puerta del build con el juez del motor se caza',
      len(juez_ajeno_en_el_build([('Lsp.BuildRunner.pas', 'unit X;\nimplementation\nfunction Puerta: string;\n'
                                                           'begin\n  Result := LugarDeLecturaDenegado(P, LUGARES_DEL_MOTOR);'
                                                           '\nend;\nend.\n')])) == 1)
JUEZ_EN_BUILD = juez_ajeno_en_el_build(TEXTOS)
check('lo que el build lee se juzga con LUGARES_DEL_BUILD: ni el juez del motor ni el del agente en Lsp.BuildRunner '
      '(A9 de la 1.27)', not JUEZ_EN_BUILD, JUEZ_EN_BUILD)

# ---- LA TABLA DE ACCESOS, COMPLETA (quinta ronda de Fable, depuracion de la 1.23): una tool que no estaba en
# ConstruyeAccesos era de LECTURA (AccesoDeTool fallaba abierto), y una nueva que escribiese y cuyo autor olvidase
# su AnadeAcceso la llamaba una credencial de solo lectura. Ahora lo que falta es de escritura (cerrado), y el
# olvido sale aqui, no en la puerta.
REGISTRADA = re.compile(r"RegisterTool\(\s*'([a-z_]+)'")
def tools_sin_acceso(ficheros_texto):
    """Las tools registradas (RegisterTool) que el CUERPO de ConstruyeAccesos no nombra."""
    reg, dec = set(), set()
    for f, t in ficheros_texto:
        c = '\n'.join(codigo(t))
        reg.update(REGISTRADA.findall(c))
        if os.path.basename(f) == 'Lsp.PuertaDeLaLlamada.pas':
            i = c.find('procedure ConstruyeAccesos;')
            cuerpo = c[i:c.find('\nend;', i)] if i >= 0 else ''
            # una FILA: el primer argumento de AnadeAcceso, o un nombre de la lista de las enteras de lectura
            # (un literal cualquiera del cuerpo no cuenta; octava pasada de Fable)
            dec.update(re.findall(r"AnadeAcceso\(\s*'((?:delphi|vault)_[a-z_]+)'", cuerpo))
            for lista in re.findall(r"TArray<string>\.Create\(([^)]*)\)\s*do\s*AnadeAcceso\(\s*T\s*,", cuerpo):
                dec.update(re.findall(r"'((?:delphi|vault)_[a-z_]+)'", lista))
    return sorted(reg - dec)
check('mutante de la tabla de accesos: una tool registrada sin su fila se caza',
      tools_sin_acceso([('Plantada.pas', "initialization\n  TMCPRegistry.RegisterTool('delphi_nueva', nil);\n"),
                        ('Lsp.PuertaDeLaLlamada.pas', "procedure ConstruyeAccesos;\nbegin\n  AnadeAcceso('delphi_vieja', "
                                          "atLectura, []);\nend;\n")]) == ['delphi_nueva'])
SIN_ACCESO = tools_sin_acceso(TEXTOS)
check('la tabla de accesos (ConstruyeAccesos) declara TODAS las tools registradas: lo que falta seria de escritura',
      not SIN_ACCESO, SIN_ACCESO)

# ---- LAS BATERIAS TAMBIEN (2.3 de la 1.18.0): los formatos que tests/*.py
# escribia a mano (63 nombres de la papelera, el dia en 6 sitios, el cajon de
# lo borrado en 7). Una comprobacion de AUSENCIA con el formato a mano pasa en
# verde si el servidor lo cambia. Casas: (fichero, marca) - la linea que la
# lleva, o la funcion (def) cuya cabecera la lleva. Fuera: esta bateria (sus
# reglas y mutantes SON los formatos). release_check estuvo fuera porque no
# importaba mcp_cliente; lo importa, y su poda del zip escribia a mano la
# papelera y el temporal (revisor de baterias de la 1.27): ya entra.
FUERA_PY = ('test_paisaje.py',)
# las areas de los ids del catalogo (CFG, GIT, DSGN...): la regla de los ids a mano
# mira solo esas; una marca de un fixture ('ROTA-000', 'DENTRO-1211') no es un id
AREAS_PY = '|'.join(sorted({i.split('-')[0] for tx in mc.catalogo().values() for i in mc.ids(tx)[:1]}))
REGLAS_PY = [
    # (B8 del revisor de baterias de la 1.34: tambien al principio de una ruta y en mayusculas, '__DELPHI-PATCH')
    ('el nombre de la papelera a mano', r"""(?i)(['"])__delphi-patch(?:\1|\\)""",
     # (la casa de test_round44, que leia el fuente, salio con su T6f: 1.27)
     [],
     'mc.PAPELERA, leido de BACKUP_SUB (Lsp.Casa)'),
    # (run_all del 14-dic-2026: tres baterias lo escribian LITERAL junto a mc.PAPELERA - '20261126', '20261023',
    # '20261004' -; a los 15 dias, RETENTION_DAYS, el recorredor lo purga al pasar: una cuenta salio roja y una
    # AUSENCIA pasaba en verde por la purga. Los dos dias a proposito no son una bomba: '20200101' ya caducado,
    # para medir la purga, y '20990101', que no caduca)
    # (B7 del revisor de baterias de la 1.34: tambien el dia por una variable, os.path.join(pap, '2026...'))
    ('el dia de la papelera a mano',
     r"""strftime\(\s*['"]%Y%m%d['"]|(?:mc\.PAPELERA|os\.path\.join\([^)]*)\s*,\s*['"](?!20200101['"]|20990101['"])20\d{6}['"]""",
     [('mcp_cliente.py', 'def dia_de_papelera')],
     'mc.dia_de_papelera, como NombreDeDia del servidor'),
    ('el cajon de lo borrado a mano', r"""os\.path\.join\([^)]*['"]deleted['"]""", [],
     'mc.CAJON_BORRADOS, leido de Lsp.Papelera'),
    # (las dos de abajo, del revisor de version de la 1.18.0; __delphi-temp y reports
    # tenian sus comprobaciones de ausencia por mc, y el barrido de sus ~45 lineas
    # restantes, apuntado para la 1.19.0, se hizo el 18-oct-2026: las dos ultimas)
    ('el intermedio del escritor atomico a mano', r"delphi-patch-tmp", [],
     'mc.TEMPORAL_SUSTITUCION_EXT, leido de TEMPORAL_DE_SUSTITUCION_EXT (Lsp.Puertas)'),
    ('la carpeta de las copias del IDE a mano', r"""(['"])ide-copias\1""", [],
     'mc.IDE_COPIAS, leido de IDE_COPIAS_SUB (Lsp.Casa)'),
    # (revisor del 2af de la 1.18.2: seis baterias componian la casa de capturas)
    ('la casa de capturas a mano', r"""(['"])captures\1""", [],
     'mc.casa_de_capturas, leido de CAPTURAS_SUB (Lsp.Casa)'),
    # (revisor del paisaje de la 1.29.3: cuatro baterias componian lo recordado del escritorio con el perfil a secas)
    ('lo recordado del escritorio a mano', r"""(['"])desktops\1""", [],
     'mc.escritorio_visto, leido de FicheroDeEscritorioVisto (Lsp.Casa) y con el nombre sin choques del perfil'),
    # (revisor de baterias, 18-oct-2026: 40 lineas en 17 baterias, y 4 de reports)
    # (B8 de la 1.34: tambien al principio de una ruta, '__delphi-temp\\desktop\\cap.png')
    ('la carpeta de los temporales a mano', r"""(?i)(['"])__delphi-temp(?:\1|\\)""",
     # (la casa de test_round44, que leia el fuente, salio con su T6c: 1.27)
     [],
     'mc.TEMPORALES, leido de TempFolderName'),
    ('la carpeta de los informes a mano', r"""(['"])reports\1""", [],
     'mc.INFORMES, leido de CarpetaDeInformes'),
    # (B8 del revisor de baterias de la 1.34: dos comprobaciones de AUSENCIA lo escribian a mano)
    ('el proyecto del lint a mano', r"""(['"])__delphi-lint""", [],
     'mc.PROYECTO_DE_LINT, leido de PROYECTO_DE_LINT (Lsp.ConfigFabricator)'),
    # (V22, 25-oct-2026: cinco comprobaciones de que no queda, en tres baterias)
    ('el prefijo de la carpeta de descarga a mano', r"""(['"])__tmp-""", [],
     'mc.DESCARGA_PREFIJO, leido de DESCARGA_PREFIJO (Lsp.Casa)'),
    # (revisor de baterias, 18-oct-2026: siete baterias con su lector, cada una
    # con su ceguera) quitar la mascara a mano para buscar letras, o mirar
    # solo lo que no va tras 'srv'
    ('la fuga de una letra real leida a mano', r"srv\[a-z\]:|\(\?<!srv\)",
     [('mcp_cliente.py', 'def fuga_de_letra')],
     'mc.fuga_de_letra: crudo o escapado en JSON, tras un \\n escapado, en URL, con o sin barra'),
    # (r5-L4, 24-oct-2026: tres baterias preguntaban la pagina, cada una a su manera)
    ('la pagina ANSI de la maquina leida a mano', r"\bGetACP\b",
     [('mcp_cliente.py', 'ANSI =')],
     'mc.ANSI, y en_la_1252 / check_1252 / bateria_de_la_1252 para lo que es de la 1252'),
    # (r5-L4: seis baterias buscaban la instalacion activa a mano, y seis
    # componian Program Files o Public Documents con su version)
    # (A7 de la 1.27: la carpeta de SDKs donde paclient deja la de cada perfil. El servidor la
    # toma de la tabla del IDE (BDSPLATFORMSDKSDIR, IdeSdksDir) y mc.carpeta_sdks, en el mismo
    # orden, de la BDSPLATFORMSDKSDIR que el operador redefine en las Environment Variables del
    # IDE y si no, del default de Windows (4-nov-2026: solo leia el default). Su juez es paclient,
    # y test_sdks_perfil_127 S1 la mide contra el; revisor de baterias de la 1.27)
    ('la carpeta del IDE compuesta a mano', r"""Embarcadero(?:[\\/]+|['"]\s*,\s*['"])Studio""",
     [('mcp_cliente.py', 'def carpeta_sdks')],
     'mc.raiz_ide (delphi_installs) o mc.variable_de_rsvars (BDSCOMMONDIR...); la de SDKs, mc.carpeta_sdks'),
    ('la instalacion activa buscada a mano', r"""get\(\s*['"]active['"]\s*\)""",
     [('mcp_cliente.py', 'def instalacion_activa')],
     'mc.instalacion_activa'),
    # (V56, 25-oct-2026: 67 en 40 baterias y espera_info) una AUSENCIA con el id del mensaje a
    # mano pasa en verde si el id cambia o el mensaje se retira
    ('la ausencia de un mensaje por su id a mano',
     r"""(['"])\[?(?:%s)-\d{3}(?: [A-Z_]+)?\]?\1\s+not\s+in\b|\bnot\s+(?:mc\.)?tiene\(\s*[^,()]+,\s*(['"])(?:%s)-\d{3}\2"""
     % (AREAS_PY, AREAS_PY), [],
     'not mc.es(r, CONSTANTE) o mc.tabla_lista: el id sale del catalogo y revienta si la constante desaparece'),
    # (revisor de baterias de la 1.27: el helper decia "cinco baterias" y quedaban tres copias a mano)
    ('el paclient de mentira compuesto a mano', r"""['"]paclient_stub\.py['"]""",
     [('mcp_cliente.py', 'def paclient_falso')],
     'mc.paclient_falso: su .cmd fuera de la jaula, donde el servidor si lo lanza'),
    # (1.27: una bateria no toca el registro real; las que lo hacen, aqui y con su motivo.
    # idioma_rtl: el RTL elige el idioma de un exe SOLO por esa clave (GetLocaleOverride), un
    # valor con la ruta de la copia de la bateria, quitado al salir y sus huerfanos al entrar.
    # Deuda declarada, que solo puede encoger: los asientos del IDE con el prefijo de la
    # bateria en test_get_sdk_1230 (PlatformSDKs/RemoteProfiles mcpvdiez*) y test_paserver)
    ('una escritura en el registro', r"\bwinreg\.(?:SetValueEx|SetValue|CreateKey|CreateKeyEx|DeleteValue|DeleteKey|DeleteKeyEx)\b",
     [('mcp_cliente.py', 'def idioma_rtl'), ('test_get_sdk_1230.py', 'def recoge'),
      ('test_get_sdk_1230.py', 'def pon_asiento'), ('test_paserver.py', 'def cleanup_profile')],
     'mc.idioma_rtl, y la deuda declarada de los asientos del IDE'),
    # (4-nov-2026: ~40 cortes en 32 baterias - por su '%s' o su '%d', o el texto del catalogo partido
    # a mano -, cada uno a su manera y el mismo trozo en tres, y tres regex o instancias compuestas con
    # un replace('%s', ...)). La gramatica de un especificador de Format es UNA, la de su casa: no hay
    # juez desde una bateria (Format vive en el RTL compilado)
    ('un formato del catalogo cortado a mano',
     r"""\b(?:re\.)?r?split\(\s*r?(['"])[^'"\n]*%[^'"\n]*\1\s*[,)]|\.replace\(\s*(['"])%[^'"\n]*\2\s*,"""
     r"""|\bcatalogo\(\)\[[^\]]+\]\s*\.\s*r?(?:split|partition)\("""
     r"""|\bre\.(?:compile|findall|finditer|sub|search|match|fullmatch)\(\s*r?(['"])%[(\[]""",
     [('mcp_cliente.py', '_ESPECIFICADOR =')],
     'mc.trozos_de_formato / mc.trozo_de_formato / mc.patron_de_formato, por la gramatica de '
     'mc._ESPECIFICADOR (formato= para uno que no es del catalogo)'),
]


def codigo_py(texto):
    """Las lineas de un .py sin comentarios ni docstrings (numeracion intacta)."""
    out, en_doc = [], False
    for l in texto.split('\n'):
        cuenta = l.count('"""') + l.count("'''")
        if en_doc or cuenta:
            if cuenta % 2 == 1:
                en_doc = not en_doc
            out.append('')
            continue
        out.append('' if l.lstrip().startswith('#') else l)
    return out


def aciertos_py(regla, ficheros_texto):
    """Cada linea de codigo que casa con la regla: (fichero, numero, linea, las casas que la
    cubren). UN recorrido para las dos preguntas: fuera de casa y casas sin uso."""
    _, formato, casas, _ = regla
    rx = re.compile(formato)
    for f, texto in ficheros_texto:
        base = os.path.basename(f)
        lineas = codigo_py(texto)
        crudas = texto.split('\n')
        for n, l in enumerate(lineas):
            if not rx.search(l):
                continue
            cabecera = next((crudas[k] for k in range(n, -1, -1) if crudas[k].startswith('def ')), '')
            yield base, n, l, [(cf, marca) for cf, marca in casas
                               if base == cf and (marca in crudas[n] or marca in cabecera)]


def fuera_de_casa_py(regla, ficheros_texto):
    return ['%s:%d %s' % (base, n + 1, l.strip()[:90])
            for base, n, l, cubren in aciertos_py(regla, ficheros_texto) if not cubren]


def casas_sin_uso_py(regla, ficheros_texto):
    """Las casas declaradas de una regla de las baterias en las que el formato ya no aparece:
    la deuda solo encoge si se ve (el lado Pascal lo miraba y este no; revisor de baterias de
    la 1.27)."""
    usadas = set()
    for _, _, _, cubren in aciertos_py(regla, ficheros_texto):
        usadas.update(cubren)
    return [c for c in regla[2] if c not in usadas]


TEXTOS_PY = [(f, open(f, encoding='utf-8', errors='replace').read())
             for f in glob.glob(os.path.join(REPO, 'tests', '*.py')) if os.path.basename(f) not in FUERA_PY]
check('las baterias se leen (al menos 100 .py)', len(TEXTOS_PY) >= 100, len(TEXTOS_PY))
PLANTADO_PY = {
    'el nombre de la papelera a mano': "    d = os.path.join(base, '__delphi-patch')",
    'el dia de la papelera a mano': "    hoy = time.strftime('%Y%m%d')",
    'el cajon de lo borrado a mano': "    c = os.path.join(pap, dia, 'deleted', 'x')",
    'el intermedio del escritor atomico a mano': "    t = glob.glob(os.path.join(d, '*.delphi-patch-tmp'))",
    'la carpeta de las copias del IDE a mano': "    c = os.path.join(cache, 'ide-copias', '37.0')",
    'la casa de capturas a mano': "    c = os.path.join(srv, mc.TEMPORALES, 'captures', '_local')",
    'lo recordado del escritorio a mano': "    r = mc.cache_servidor(os.path.join('desktops', '_local', 'p.txt'))",
    'la carpeta de los temporales a mano': "    t = os.path.join(raiz, '__delphi-temp', 'agente')",
    'la carpeta de los informes a mano': "    r = mc.buzon(os.path.join(srv, 'reports'))",
    'el proyecto del lint a mano': "    ok = '__delphi-lint' not in r",
    'el prefijo de la carpeta de descarga a mano': "    q = glob.glob(os.path.join(tmp, '**', '__tmp-*'))",
    'la fuga de una letra real leida a mano': "    low = re.sub('srv[a-z]:', '', raw.lower())",
    'la pagina ANSI de la maquina leida a mano': "    acp = ctypes.windll.kernel32.GetACP()",
    'la carpeta del IDE compuesta a mano': "    rtl = r'C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0\\source'",
    'la instalacion activa buscada a mano': "    act = next(i for i in inst['installs'] if i.get('active'))",
    'la ausencia de un mensaje por su id a mano': "    ok = 'CFG-043' not in r",
    'el paclient de mentira compuesto a mano': "    s = os.path.join(HERE, 'paclient_stub.py')",
    'una escritura en el registro': "    winreg.SetValueEx(k, 'x', 0, winreg.REG_SZ, 'y')",
    'un formato del catalogo cortado a mano': "    f = mc.catalogo()['SR_X_FMT'].split('%s')[1]",
}
# (14-dic-2026) la otra forma del dia a mano, el literal, con su mutante; y los dos dias a proposito no se cazan
_DIA = next(r for r in REGLAS_PY if r[0] == 'el dia de la papelera a mano')
_lit = "    d = os.path.join(pro, mc.PAPELERA, '20261126', 'a.pas')"
_cazado = fuera_de_casa_py(_DIA, [('plantado.py', 'def copia_a_mano():\n    # ' + _lit + '\n' + _lit + '\n')])
check('mutante py "el dia de la papelera a mano" (el literal): se caza (y el comentario no)',
      len(_cazado) == 1 and ':3 ' in _cazado[0], _cazado)
_aposta = ("    v = os.path.join(pro, mc.PAPELERA, '20200101', mc.CAJON_BORRADOS)\n"
           "    f = os.path.join(pro, mc.PAPELERA, '20990101', 'x')\n")
check('"el dia de la papelera a mano": los dos dias a proposito (caducado y futuro) no se cazan',
      not fuera_de_casa_py(_DIA, [('plantado.py', 'def a_proposito():\n' + _aposta)]))
# (B8 de la 1.34) las formas nuevas de la papelera y de los temporales: en mayusculas y al principio de una ruta
for _nombre, _linea in (('el nombre de la papelera a mano', "    p = os.path.join(R1, '__DELPHI-PATCH', 'x')"),
                        ('la carpeta de los temporales a mano', "    p = VQ + '__delphi-temp\\\\desktop\\\\cap.png'")):
    _regla = next(r for r in REGLAS_PY if r[0] == _nombre)
    _cazado = fuera_de_casa_py(_regla, [('plantado.py', 'def copia_a_mano():\n    # ' + _linea.strip() + '\n' +
                                                        _linea + '\n')])
    check('mutante py "%s" (B8 de la 1.34): %s se caza' % (_nombre, _linea.strip()),
          len(_cazado) == 1 and ':3 ' in _cazado[0], _cazado)
for regla in REGLAS_PY:
    nombre = regla[0]
    planta = ('def copia_a_mano():\n    # ' + PLANTADO_PY[nombre] + '\n' + PLANTADO_PY[nombre] + '\n')
    cazados = fuera_de_casa_py(regla, [('plantado.py', planta)])
    check('mutante py "%s": la copia plantada se caza (y el comentario no)' % nombre,
          len(cazados) == 1 and ':3 ' in cazados[0], cazados)
    malos = fuera_de_casa_py(regla, TEXTOS_PY)
    check('"%s" en ninguna bateria - %s' % (nombre, regla[3]), not malos, malos)
    sobran = casas_sin_uso_py(regla, TEXTOS_PY)
    check('"%s": cada casa declarada tiene uso (la deuda solo puede encoger)' % nombre, not sobran, sobran)
# la regla de los ids (V56): su otra forma se caza y una marca de un fixture no. Las
# positivas ('X-NNN' in r, mc.tiene) se ponen rojas si el id cambia, pero leen el id a
# mano: deuda declarada que solo puede encoger (la que se toque, a mc.es / mc.abre)
check('las areas de los ids se leen del catalogo (al menos 10)', AREAS_PY.count('|') >= 9, AREAS_PY)
_IDS = next(r for r in REGLAS_PY if r[0] == 'la ausencia de un mensaje por su id a mano')
_c = fuera_de_casa_py(_IDS, [('plantado.py', "a = not mc.tiene(r, 'GIT-067')\nb = 'ROTA-000' not in lee(VIVO)\n"
                                              "c = '[GIT-051 DENIED]' not in r\n")])
check('mutante py de los ids: not mc.tiene con el id a mano se caza, y una marca de fixture no',
      [x.split(' ')[0] for x in _c] == ['plantado.py:1', 'plantado.py:3'], _c)
# la regla de los formatos: el corte por su especificador se caza en sus formas (rsplit, el replace
# de una regex, re.split, el texto del catalogo partido), y un split por un texto que se compone
# con % (test_round36: ' [%s]' % id) o una regex compuesta con % no
_FMTS = next(r for r in REGLAS_PY if r[0] == 'un formato del catalogo cortado a mano')
_c = fuera_de_casa_py(_FMTS, [('plantado.py', "a = s.split(' [%s]' % mc.id_de('X'))[0]\n"
                                               "b = mc.catalogo()['Y_FMT'].rsplit('%s', 1)[1]\n"
                                               "c = re.compile(re.escape(t).replace('%d', r'(\\d+)'))\n"
                                               "d = re.split(r'%[sd]', t)\n"
                                               "e = mc.catalogo()['W_FMT'].split(' (')[0]\n"
                                               "f = re.fullmatch(r\"%s in 'x'\" % y, z)\n")])
check('mutante py de los formatos: los cortes plantados se cazan, y el split de round36 y una regex '
      'compuesta con % no',
      [x.split(' ')[0] for x in _c] == ['plantado.py:2', 'plantado.py:3', 'plantado.py:4', 'plantado.py:5'], _c)
POSITIVOS = re.compile(r"""(['"])\[?(?:%s)-\d{3}(?: [A-Z_]+)?\]?\1\s+in\b|(?<!not )(?<![\w.])(?:mc\.)?tiene\(\s*[^,()]+,\s*(['"])(?:%s)-\d{3}\2"""
                       % (AREAS_PY, AREAS_PY))
check('mutante de los ids positivos: se cuentan las dos formas, y las negativas no',
      len(POSITIVOS.findall("x = 'CFG-043' in r and mc.tiene(r, 'GIT-067') and not mc.tiene(r, 'GIT-001') "
                            "and 'GIT-002' not in r and '[GIT-051 DENIED]' in r")) == 3)
IDS_POSITIVOS_TOPE = 0  # medido el 25-oct-2026 (V56; 201 tras V19, que paso los de una bateria a mc.es; 200 tras V65; 198 sin LSP-046, V61; 197 sin el CFG-014 de test_deploy_remotehost, revisor de baterias de la 1.27; 192 sin las copias de GIT-068, que se miden una vez; 0 el 4-nov-2026: los 192 de 64 baterias, a mc.es / mc.id_de por su constante)
_n = sum(len(POSITIVOS.findall(l)) for _, t in TEXTOS_PY for l in codigo_py(t))
check('los ids positivos a mano: %d, el tope declarado (solo puede encoger: si baja, se baja el tope)' % _n,
      _n == IDS_POSITIVOS_TOPE, IDS_POSITIVOS_TOPE)
# ---- LAS GLOBALES DEL BUILD (revisor E, 21-oct-2026): cada /p:Nombre que la orden de
# msbuild lleva (Lsp.BuildRunner) esta en GLOBALES_DE_LA_ORDEN, lo que la puerta da por
# dudoso al evaluar las Condition del .dproj: una global gana a lo escrito aun definida
# despues (medido con el msbuild del IDE), y la puerta no sabe su valor. Config y
# Platform son lo pedido y van aparte. Las salidas suplidas van por UN '/p:%s' desde su
# lista (SALIDAS_QUE_SUPLE_EL_BUILD) y GlobalesDelBuild la suma: la regex de /p:Nombre no
# las veia y estaban copiadas a mano (revisor Opus de la 1.22.0, H6). Otro /p: compuesto
# tiene que pasar por aqui.
BR = '\n'.join(codigo(next(t for f, t in TEXTOS if os.path.basename(f) == 'Lsp.BuildRunner.pas')))
PASADAS = set(re.findall(r'/p:([A-Za-z_]\w*)', BR)) - {'Config', 'Platform'}
_m = re.search(r'GLOBALES_DE_LA_ORDEN\s*:\s*TArray<string>\s*=\s*\[(.*?)\]', BR, re.S)
GLOBALES = set(re.findall(r"'(\w+)'", _m.group(1))) if _m else set()
check('mutante de las globales: un /p:Nuevo= que no esta en la lista se caza',
      not ((PASADAS | {'Nuevo'}) <= GLOBALES))
check('las globales del build: cada /p: de la orden de msbuild esta en GLOBALES_DE_LA_ORDEN (%d)' % len(PASADAS),
      _m is not None and len(PASADAS) >= 3 and PASADAS <= GLOBALES, sorted(PASADAS - GLOBALES))


def compuestas(texto):
    """Cuantos /p: compuestos (/p:%s) lleva la orden: solo el de las salidas suplidas."""
    return len(re.findall(r'/p:%s', texto))


SUMA = re.search(r'function GlobalesDelBuild\b.*?\bend;', BR, re.S)
check('las salidas suplidas: UN /p:%s en la orden y GlobalesDelBuild suma SALIDAS_QUE_SUPLE_EL_BUILD',
      compuestas(BR) == 1 and SUMA is not None and 'SALIDAS_QUE_SUPLE_EL_BUILD' in SUMA.group(0),
      (compuestas(BR), SUMA.group(0) if SUMA else None))
check('mutante de las suplidas: un segundo /p:%s compuesto se caza',
      compuestas(BR + "\n  X := Format(' /p:%s=%s', [A, B]);") != 1)

# ...y los eventos que el build vacia (V18 de la 1.23.1): UN /p: compuesto desde EventosDeBuild
# (Lsp.Dproj), la lista que juzga el escaner, y GlobalesDelBuild la suma. Eran cuatro a mano en la
# orden y otros cuatro en las globales, y la lista tenia cinco
A_MANO = r'/p:(?:Pre|Post)?(?:Build|Link)Event\b'


def eventos_compuestos(texto):
    """Cuantos /p: de los eventos compuestos desde su lista lleva la orden."""
    return len(re.findall(r"for var (\w+) in EventosDeBuild do\s+EventArg := EventArg \+ ' /p:' \+ \1 \+ '='",
                          texto))


check('los eventos del build: UN /p: desde EventosDeBuild, ninguno a mano, y GlobalesDelBuild los suma',
      eventos_compuestos(BR) == 1 and not re.search(A_MANO, BR) and SUMA is not None and
      'EventosDeBuild' in SUMA.group(0), (eventos_compuestos(BR), re.findall(A_MANO, BR)))
check('mutante de los eventos: un /p:PreBuildEvent= escrito a mano se caza',
      re.search(A_MANO, BR + "\n  EventArg := ' /p:PreBuildEvent=';") is not None)

# El protocolo de los renderizadores lleva numero (V25): lo que escriben (las claves de
# FormRenderProtocolo.inc) y lo que entienden (sus argumentos, los FR_ARG_* del mismo .inc desde la 5 -R6 de la
# 1.27-, y uno que ParseaArgumentos leyera a mano). Si cambia uno sin
# subirlo, un ayudante viejo y un servidor nuevo se creen iguales. Cambia: sube FR_PROTOCOLO_VERSION y
# pon aqui el numero y la firma que dice el fallo
FIRMA_DEL_PROTOCOLO = (22, '4cac1c4e1bf63ab9')  # la 6: --set (B2 de la 1.28); la 7: <pintada> en BOX= (B11); la 8: BYCODE= (C9);
# la 9: los valores de los argumentos y las claves como constantes del .inc (C2-3 de la 1.28); la 10: --scale y SCALE= (C2
# de la 1.29); la 11: el estilo none/windows y la fidelidad canvas como constantes (DH4 de la 1.29); la 12: los
# separadores de NONVISUALS= como constantes (B-I18 de la 1.29); la 13: --bplsuffix, el sufijo medido (F1-2 de la 1.29);
# la 14: los separadores de los demas valores como constantes (WHEN SEEN de F1 de la 1.29); la 15: --new, el
# control que acaba de crear su constructor (A16 de la 1.29.1); la 16: --boxes CON --out, las cajas y la imagen del
# mismo render (preview component=, D7 de la 1.29.3): mismas claves y argumentos, otra combinacion; un ayudante de la
# 15 daria las cajas sin la imagen; la 17: REQUIRES=, NOTASKED= y --askeditors (las unidades que piden los editores de
# seleccion, con --classgroup) y PARENTOF= (si la clase vive dentro de otro): el insert de no visuales de la 1.32.0;
# la 18: --serve, END= y RECYCLE= (el juez vivo, P3 de la 1.32.0); la 19: --orders, ORDER= de cada componente (el
# aplanado, P5 de la 1.32.0); la 20: ALIGNED=, el Align cargado de cada control (B4 del revisor de la 1.32.0); la
# 21: ALIGNED= dice en la VCL si es de ventana o grafico, y sus dos valores como constantes (P4 del revisor del diff);
# la 22: --component repetido, ORDER=, UNSTORED=, BYCODE= y PARENTOF= de CADA uno (una tanda de set en UNA carga, F2
# de la 1.35): mismas claves y argumentos, como la 16; uno de la 21 se quedaba con el ultimo
# (un campo nuevo en el VALOR de una clave no cambia la firma, que mira claves y argumentos: ese
# numero se sube a mano, y el lector exige los campos de su version: BOX= de ocho no se lee)


def firma_del_protocolo(inc, comun):
    claves = sorted(x for x in re.findall(r"^\s*(FR_\w+ = (?:'[^']*'|\d+));", inc, re.M)
                    if not x.startswith('FR_PROTOCOLO_VERSION'))
    argumentos = sorted(set(re.findall(r"P = '(--\w+)'", comun)))
    return hashlib.sha256('\n'.join(claves + argumentos).encode()).hexdigest()[:16]


with open(os.path.join(SRC, 'Render', 'FormRenderProtocolo.inc'), encoding='utf-8-sig') as _f:
    INC_PROTO = _f.read()
with open(os.path.join(SRC, 'Render', 'FormRender.Comun.pas'), encoding='utf-8-sig') as _f:
    COMUN_PROTO = _f.read()
_v = re.search(r'FR_PROTOCOLO_VERSION = (\d+);', INC_PROTO)
_ahora = (int(_v.group(1)) if _v else None, firma_del_protocolo(INC_PROTO, COMUN_PROTO))
check('el protocolo de los renderizadores: cambio de claves o argumentos, cambio de numero (V25)',
      _ahora == FIRMA_DEL_PROTOCOLO, 'esta %s, anotado %s' % (_ahora, FIRMA_DEL_PROTOCOLO))
check('mutante del protocolo: una clave nueva cambia la firma',
      firma_del_protocolo(INC_PROTO + "\n  FR_NUEVA = 'NUEVA=';", COMUN_PROTO) != _ahora[1])
check('mutante del protocolo: un argumento nuevo cambia la firma',
      firma_del_protocolo(INC_PROTO, COMUN_PROTO + "\n  if P = '--nuevo' then") != _ahora[1])
check('mutante del protocolo: el numero solo no cambia la firma',
      firma_del_protocolo(INC_PROTO.replace('FR_PROTOCOLO_VERSION = 1', 'FR_PROTOCOLO_VERSION = 2'), COMUN_PROTO) == _ahora[1])
# ...y el del conversor de estilos (forma 6 de la 1.26): sus claves, sus ordenes y sus codigos en
# StyleConvertProtocolo.inc, que incluyen los dos lados. Cambia: sube SC_PROTOCOLO_VERSION y pon aqui la firma
# la 2: SC_CLASE_SEP, el separador de SC_ERROR que Mcp.Tools.Styles leia a mano (DH6 de la 1.29)
# la 3: SC_SHADOWED, los estilos que el indice de FMX no devuelve por su nombre (D9 de la 1.29.3)
# la 4: SC_CAMPOS_SEP, y SC_SHADOWED sin los duplicados de primer nivel (revisor del paisaje de la 1.29.3)
FIRMA_DEL_CONVERSOR = (4, 'e85d460769852955')


def firma_del_conversor(inc):
    claves = sorted(x for x in re.findall(r"^\s*(SC_\w+ = (?:'[^']*'(?:#\d+)?|\d+));", inc, re.M)
                    if not x.startswith('SC_PROTOCOLO_VERSION'))
    return hashlib.sha256('\n'.join(claves).encode()).hexdigest()[:16]


with open(os.path.join(SRC, 'StyleConvert', 'StyleConvertProtocolo.inc'), encoding='utf-8-sig') as _f:
    INC_CONV = _f.read()
_v = re.search(r'SC_PROTOCOLO_VERSION = (\d+);', INC_CONV)
_conv = (int(_v.group(1)) if _v else None, firma_del_conversor(INC_CONV))
check('el protocolo del conversor de estilos: cambio de claves u ordenes, cambio de numero',
      _conv == FIRMA_DEL_CONVERSOR, 'esta %s, anotado %s' % (_conv, FIRMA_DEL_CONVERSOR))
check('mutante del conversor: una orden nueva cambia la firma',
      firma_del_conversor(INC_CONV + "\n  SC_NUEVA = 'nueva';") != _conv[1])
# y ninguno de los dos lados habla el protocolo con literales: eran 'IGNORED'#9, 'ERROR: ' y las ordenes
for _nombre, _sub in (('DelphiStyleConvert.dpr', 'StyleConvert'), ('Lsp.Styles.pas', 'Server')):
    with open(os.path.join(SRC, _sub, _nombre), encoding='utf-8-sig') as _f:
        _a_mano = re.findall(r"'IGNORED'#9|'ERROR: '|'(?:tobin|totext|defaults|check) ", _f.read())
    check('%s no escribe a mano las claves ni las ordenes del conversor' % _nombre, _a_mano == [], _a_mano)
check('mutante del conversor: una orden a mano se caza',
      re.findall(r"'IGNORED'#9|'ERROR: '|'(?:tobin|totext|defaults|check) ", "  A := 'check ' + F;") != [])

# El instalador del servicio es de la RTL (Vcl.SvcMgr): lee /install y -install con SU juez
# (Installing, FindCmdLineSwitch). La rama del servicio del .dpr le pregunta a el; con HasMode('install')
# aceptaba --install, entraba en RunService y no se instalaba nada, en silencio (forma 12 de la 1.26).
# Y el modo, por SU nombre (Lsp.Service.SERVICE_MODE): el .dpr lo escribia a mano otra vez


def rama_del_servicio(dpr):
    m = re.search(r"if ([^\n]*) then\s*begin\s*GModoServidor := SERVICE_MODE;", dpr)
    return m.group(1) if m else None


with open(os.path.join(SRC, 'Server', 'DelphiLspMcp.dpr'), encoding='utf-8-sig') as _f:
    _rama = rama_del_servicio(_f.read())
check('la rama del servicio pregunta al instalador de la RTL (Installing), no a HasMode(install), y nombra el '
      'modo por SERVICE_MODE', _rama is not None and 'Installing' in _rama and "'install'" not in _rama and
      "'service'" not in _rama, _rama)
_vieja = rama_del_servicio("    if HasMode('service') or HasMode('install') or HasMode('uninstall') then\n"
                           "    begin\n      GModoServidor := SERVICE_MODE;")
check('mutante del servicio: la rama de antes (HasMode de install) se caza',
      _vieja is not None and ("'install'" in _vieja or 'Installing' not in _vieja), _vieja)

mc.fin('paisaje battery')
