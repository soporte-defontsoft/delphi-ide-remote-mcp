unit Bat.Resultados;

{ El RESULTADO de un rechazo lo declara su etiqueta (catalogo de mensajes,
  27-sep-2026), y un rechazo es un error para el cliente: isError y un code
  en structuredContent. Hasta ese dia, lo que no empezaba por RECHAZADO ni por
  error: salia con ok:true aunque la tool no hubiera hecho nada - "Falta
  path" en delphi_config y delphi_styles, una plataforma que no existe en
  delphi_components. David: "Arreglarlos".

    E1  delphi_styles sin path                      -> INVALID_PARAM
    E2  delphi_styles get sin style                 -> INVALID_PARAM
    E3  delphi_config add-unit sin path             -> INVALID_PARAM
    E4  delphi_config add-searchpath sin path       -> INVALID_PARAM
    E5  delphi_components con plataforma inventada  -> INVALID_PARAM
    E6  y un exito sigue siendo exito (delphi_styles view de un .style bueno)
    E7  un puerto ocupado dice CUAL y que hacer (issue #5: Indy solo decia
        "Could not bind socket." y el operador de la bandeja no sabia mas)
    E8  delphi_read devuelve el fichero TAL CUAL aunque traiga etiquetas con
        resultado: una linea con [CFG-001 DENIED] hacia que la lectura se
        tomara por una negativa y se enmascarara el contenido ('%s:' salia
        '%srv0:', medido 27-sep leyendo Lsp.Texts)

  La revision del 27-sep (antes de publicar la 1.7.0) encontro fallos que
  salian como EXITO o con el resultado equivocado; cada uno, aqui:
    E9  insert rutina-global que el motor rechaza (un caracter que no cabe en
        CP1252): era un exito que no escribia nada
    E10 un commit de changeset que revienta a mitad (la carpeta de una
        operacion aparece como FICHERO entre el preview y el commit): no
        deshacia lo ya aplicado
    E11 git con exit<>0 es un fallo (salia como exito)
    E12 una subida cuya sha no cuadra es un fallo (iba en "warning", ok:true)
    E13 un fichero que SE LLAMA como una etiqueta se lee como exito (la
        lectura abria con el nombre: un dato)
    E14 sin ruta: INVALID_PARAM y lo dice ("Invalid path: " vacio)
    E15 una tanda que cae porque un ancla no esta es NOT_FOUND (el envoltorio
        decia DENIED siempre)
    E16 compilar un .dproj que no existe es NOT_FOUND (salia INTERNAL)

  La segunda revision (27-sep, antes de publicar) encontro mas:
    E17 crear dentro de un FICHERO se niega en el PREVIEW (reventaba en commit)
    E18 un parametro obligatorio que falta es INVALID_PARAM (se trabajaba con
        su valor por defecto: vault_patch sin new_text BORRABA el fragmento)
    E19 una TANDA que revienta a mitad deshace la primera edicion (la dejaba)
    E20 compilar con una configuracion que el proyecto no tiene es NOT_FOUND
        (compilaba en Win64/Relase/ con los ajustes de Base)
    E21 una CARPETA donde va un fichero es INVALID_PARAM (decia "no existe")
    E22 un comando de changeset mal escrito es INVALID_PARAM (decia "ese
        changeset no existe")
    E23 delphi_create con un "project" que no es un proyecto no escribe nada
    Tercera revision:
    E24 delphi_package con un outfile que no es .zip (lo sustituia por el zip)
    E25 git diff con diferencias no es un fallo (1.19.0: sin --quiet, que se fue
        con los args; format=shortstat dice cuantas, y args contesta GIT-068)
    E26 crear DENTRO de un fichero es INVALID_PARAM (salia INTERNAL)
    E27 changeset: crear donde hay una CARPETA se niega en el preview
    E28 changeset sin id es INVALID_PARAM
    E29 compilar una CARPETA es INVALID_PARAM (decia "no existe")
    E30 una entrada con "new" que no es texto (dejaba la linea en blanco con OK)
    E31 una unit con un eol que no existe (createunit creaba en CRLF; desde la 1.28,
        delphi_create)
    E32 set-sdk / set-profile sin valor (quitaban el pin con exito)
    E33 dos agentes a la vez sobre un fichero: lo que cada uno recibio como OK
        esta en el disco (la tanda de delphi_edit no tomaba el cerrojo)
    E34 un commit y un delphi_create del mismo fichero a la vez: lo que recibio
        OK esta en el disco (el deshacer borraba lo que delphi_create creo)
    E35 una tanda de delphi_textedit sobre una CARPETA es INVALID_PARAM (decia
        "no existe, crealo con create=true")
    E36 delphi_package: un FICHERO en el camino del outfile es INVALID_PARAM
        (salia INTERNAL); una carpeta nueva se crea; un .zip que ya estaba se
        copia antes de pisarlo
    E37 una ruta RELATIVA es INVALID_PARAM (decia "fuera de la jaula", DENIED)
    E38 un entero negativo es INVALID_PARAM en cualquier tool (se aceptaba
        en silencio como el valor por defecto en delphi_read)
    E39 delphi_search con una mascara que no casa con nada lo dice
    E40 delphi_help no anuncia vault_* en un workspace sin vault
    E41 una unit eol=lf sin content escribe LF (createunit decia LF y escribia CRLF)
    E42 git diff con cambios no hereda las pistas de fallo (1.19.0: sin
        --exit-code, el diff a secas)
    E43 un fichero que otro proceso tiene abierto es DENIED (era INTERNAL)
    E44 (retirado en la 1.27: su "sin sitio" es un sitio legal, P10; lo mide
        test_seccion_visible_127. El deshacer de visible=true queda sin fixture)
    E45 el deshacer de un commit quita las carpetas que creo
    E46 un FICHERO donde el servidor guarda sus copias es DENIED, no
        INVALID_PARAM (la ruta del agente era buena)
    E47 una entrada con "new": null es "sin new" (delete sigue borrando)
    Quinta revision:
    E48 delete/move con la papelera enlazada FUERA de la jaula: DENIED, nada
        se mueve (la copia caia en la victima)
    E50 upload que no puede copiar lo que pisa: DENIED y no escribe
    E51 stdio: el UTF-8 del cliente llega entero (se leia con la pagina de
        la consola)
    E52 una entrada de "edits" con un booleano o un entero que no lo es
    E53 un texto que llega como lista es INVALID_PARAM; "edits" como lista si
    E54 un .groupproj que otro tiene abierto es DENIED (SYS-027)
    E55 una ruta de Linux o relativa: INVALID_PARAM en la entrada
    E56 modos de delphi_edit que no combinan: INVALID_PARAM
    E57 una unit con un content que no casa: INVALID_PARAM, nada creado
    E58 delphi_create con un proyecto que no se deja registrar: nada creado
    E59 borrar una unit con un proyecto que no se deja tocar: se borra, porque desde
        V19 (1.23) un borrado es el del operador y no toca el proyecto; la nota lo dice
    E60 styles lint con un project que no existe: NOT_FOUND
    E61 leer un fichero vacio es un exito; sin linea fantasma al final
    E62 delphi_list includetrash con mascaras solapadas: cada fichero una vez
    E63 un proyecto VCL para Linux64 se niega antes de compilar
    E64 un move rechazado no deja copia en la papelera
    E65 old == new: UNCHANGED, sin escribir ni copiar (las dos gemelas)
    E66 textedit con un atline equivocado y ancla unica: se niega
    E67 set-sdk en Win64: INVALID_PARAM
    E69 las tools del LSP: carpeta, no esta, no es Pascal - una regla
    E70 un paquete que se cae a medias no deja su .tmp
    E71 el proyecto de tests lee su linea de comandos (--run:)
    E72 una relativa en una tool que resuelve ANTES de preguntar a la jaula
        (package, upload): la para la puerta, la ultima de sus reglas
    E73 barra inicial / "C:x": ni relativa al proyecto ni completa (config path,
        unit suelta): INVALID_PARAM, no resuelta contra la unidad del proceso
    E74 la papelera por su alias 8.3 (__DELP~1) es la papelera tambien para
        delphi_delete (un lector, EnPapelera; antes miraba el texto)
    E75 la RAIZ por su alias 8.3 sigue siendo la raiz: no se borra (GUARD-014)
    E77 una tanda o un changeset que no cambian nada: UNCHANGED, sin escribir
        ni prometer copias (decian APPLIED / COMMIT COMPLETE)
    E78 un form con su designer ya en disco: nada creado (quedaba el .pas)
    E79 un fichero de SOLO LECTURA (atributo): SYS-029, no "otro lo tiene"
    E80 borrar una carpeta que no se puede mover: sus proyectos intactos
    E81 LSP-004 cuenta las lineas como delphi_read (sin la fantasma)
    E82 buscar en una carpeta con UN fichero bloqueado: los aciertos de los
        demas y la nota SEARCH-003 (se caia entera con SYS-027)
    E83 delphi_config con un parametro que no es de su comando: CFG-110
        (set-output con path= contestaba exito poniendo el valor por defecto)
    E84 un UNC que no es de ningun sitio declarado: GUARD-002 al momento, sin
        abrir SMB hacia ese host (21 s por llamada), tambien con un ~ dentro
    E85 changeset delete-line con old (lo compara): CHSET-030 lo rechazaba
    E86 delete-line pasada del final: el preview no dice limpio (se aceptaba y
        solo quitaba el salto final)
    E87 buscar donde TODO lo que casa esta bloqueado: SEARCH-003 sin SEARCH-002
    E88 delphi_config: section con su valor por defecto no es CFG-110; otro si;
        view de un .groupproj con section tambien
    E89 delphi_create con un parametro que no es de su kind: CREATE-035
    E90 delphi_edit / textedit con un parametro que no es del modo: EDIT-115
        (code sin insert, eol sin create, atline con edits)
    E91 la forma de la ruta: comodin GUARD-024, fichero con separador final
        GUARD-025 (leer y crear; no queda una carpeta con su nombre)
    E92 changeset delete de un fichero +R: SYS-029 y sin copia en deleted
    E93 borrar una junction a un antepasado (era "dentro de si misma")
    E94 protocolo: id 1.5 / null -> SYS-031, method null -> SYS-032, name null
        no es la tool "null", el 404 lleva el id, el GET con sesion muerta es
        404, el 202 va sin cuerpo, SYS-015 de una tool sin parametros
    E95 dos copias del mismo fichero en el mismo golpe de reloj (~15 ms): la
        segunda tenia el mismo nombre sellado y la operacion fallaba (E95b,
        determinista: los sellos de los proximos 400 ms ocupados)
    Octava revision - los checks que les faltaban a arreglos de la SEPTIMA
    (E95b, E96-E101, E103: contra la septima salen verdes, es lo esperado):
    E96 delphi_delete de un fichero +R: SYS-029 (lo borraba)
    E97 una carpeta que no se deja mover no deja su cajon vacio
    E98 una tanda cuyo BLOQUE no cambia nada: EDIT-114
    E99 delphi_package sobre un .zip +R: SYS-029
    E100 buscar con CR sueltos: las lineas como delphi_read
    E101 //?/ con barras normales: GUARD-022
    E103 initialize con clientInfo que no es objeto
    ...y los de los arreglos de la OCTAVA (rojos contra la septima):
    E102 un bloque en un fichero mixto: lo nuevo con el salto dominante, como una
        linea; lo que no toca, con el suyo (1.18.2)
    E104 mover una junction: el enlace, sin copia de lo de detras
    E105-E107 la regla de parametros en styles, git y changeset
    E108 un nombre de mas de 255: GUARD-026; E109 GUARD-010 de "..."
    E110 un kind que no existe: CREATE-034 antes que CREATE-035
    E111 delete-line compara old con la regla del motor; E112 el preview
        ve el ancla como el motor
    E113 /files: filename* y la ruta tal cual; E114 lo que no se contesta
        (una regla para HTTP y stdio) y lo mal formado, -32600
    E115 una sesion muerta no vuelve en la cabecera; el GET sin flujo, 404
    E116 un recurso que no existe: -32002; E117 los enteros, integer
    E118 un .dproj en LF sigue en LF; E119 un borrado que falla no deja
        copias en la papelera; E120 LIST-008 cuenta las marcas aparte
    E121 project-test en ingles; E122 el zip sin la papelera
    E123 mover una unit con su form por un comodin: todo o nada (V19)
    E124 / E125 el destino de un move y el create de un changeset con
        separador final: GUARD-025
    E127 la sesion cerrada para hacer sitio: SYS-033
    E76 un fichero de dentro por su alias 8.3 se lee (la jaula decia "fuera")
    Novena revision:
    E128 REGRESION de la octava: un new de varias lineas en un fichero CRLF
        metia LF; E129 add-unit / create con project en un .dproj LF
    E130 renombrar una unit con usuarios en CR sueltos no los toca; E131 un proyecto
        bloqueado no es "ninguno la lista" (unit y carpeta): la nota lo dice, MOVE-024
    E132 un UNC con prefijo de dispositivo en un .dpr, sin SMB; E133 borrar .pas, .dfm y .fmx por un comodin, todo o nada;
        E134 renombrar una unit +R se hace y el +R viaja; E135 / E136 un move o una
        copia que fallan no dejan carpetas ni copia a medias; E137 restaurar por un comodin
        con el form bloqueado conserva las marcas; E138 la copia de seguridad
        no sigue enlaces; E139 occurrence con la regla del motor; E140 el
        create de un changeset con CR sueltos; E141 el preview avisa del +R
        de un edit; E142 GROUP-005 dice lo que falta; E92b la regla del commit
    Decima revision:
    E143 el commit de un changeset mueve el atline solo por lo cambiado ENCIMA
        (borraba o editaba la linea equivocada con COMMIT COMPLETE); E144 el
        rename no toca un .dproj LF; E145 el +R de un delete-line en el preview; E146
        renombrar una unit con su .dpr bloqueado lo dice; E147 una junction rota sobrevive a
        un move que falla; E148 EDIT-078 sin consejo Pascal en un fichero de texto
    E149-E151 los deshaceres quitan lo suyo aunque traiga el +R del original, y
        el original vuelve con su +R (changeset, copy=true, la copia de seguridad);
        E152 la ultima unit de un .dpk/.dpr se va con su clausula, y add-unit la
        estrena; E153 renombrar no toca la cabecera, y add-unit lee una con
        directivas (E154, el deshacer del par automatico, salio con el en V19)
    1.7.1 (la lista de la decima, medida contra la 1.7.0 en produccion):
    E155 un bloque hasta la ultima linea no anade el salto final; E156 un old de
        varias lineas se niega al apilar; E157 SYS-029 sin copia diaria; E158 el
        aviso del par nombra .dfm y .fmx; E159 textedit old sin new dice BLANKED; E160 la
        copia de un +R es del agente; E161 bearer en minusculas; E162 nombres
        reservados (GUARD-027); E163 rutina-global repetida avisa (EDIT-116); E164
        delphi_edit de un .pas con NUL; E165 minimum 0 en el esquema; E167 junction
        al antepasado del destino en copy=true; E168 lo que no va con el comando en
        test/designer/adb/paserver; E169 el preview ENSAYA con el motor

  De tests\python\test_resultados.py. }

interface

implementation

uses
  System.NetEncoding, System.DateUtils, System.Classes, System.SysUtils, System.JSON, Lsp.Papelera, Bat.Maquina, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions,
    Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOK = 'res';

type
  TResultados = class(TPrueba)
  strict private
    Cli, Cli2: THttp;
    Port: Integer;
    // lo ultimo que contesto una tool (Dime) y lo ultimo que contesto el servidor por su HTTP (Manda, Pide)
    Res, Sc: TJson;
    T, B: string;
    H: TRespuestaHttp;
    Code: Integer;
    // los ficheros que se usan en mas de un trozo
    Estilo, Eco, Dproj, U1252, U1252Antes, Notes, Norepo, Pcfg, Notas, Grepo, LFU, TAP, NotesAntes: string;
    GRP, LFAntes, PAN, DPRPAN, DprojPAN, D129, Dproj129, D131, Dpr131, Dproj131, D155, D158: string;
    procedure Dime(const ATool: string; AArgs: TJSONObject); overload;
    procedure Dime(const ATool: string; const AArgs: array of const); overload;
    function Negada: Boolean;
    function Rechazo(const ANombre, ATool: string; const AArgs: array of const; const ACode, AConstante: string): string;
    function Lote: string;
    procedure Apila(const AId, AKind: string; const AArgs: array of const);
    procedure Ensaya(const AId: string);
    procedure Aplica(const AId: string);
    procedure Suelta(const AId: string);
    procedure Contesta(const ARespuesta: TRespuestaHttp);
    procedure Manda(const ACuerpo: string; const ASesion: string = '');
    procedure Pide(const AUrl, AAcepta, ASesion: string);
    procedure Baja(const ARuta: string);
    function EsquemaDe(const ATool: string): TJson;
    function CopiasDe(const ANombre: string): TArray<string>;
    function SesionNueva(const ANombre: string): string;
    procedure MideLasPrimeras;
    procedure MideLaTercera;
    procedure MideDosALaVez;
    procedure MideLaCuarta;
    procedure MideLaQuinta;
    procedure MideLosProyectos;
    procedure MideLosAlias;
    procedure MideElProtocolo;
    procedure MideLasCopias;
    procedure MideHttpYStdio;
    procedure MideLoQueNoSeDeshace;
    procedure MideLaNovena;
    procedure MideLaDecima;
    procedure MideLa171;
    procedure MideLoQueNoVa;
    procedure MideElEnsayo;
    procedure MideLa172;
    procedure MideAlFinal;
  public
    procedure Mide; override;
  end;

procedure TResultados.Dime(const ATool: string; AArgs: TJSONObject);
begin
  var M := Mensaje(ATool, AArgs, 300);
  Res := M['result'];
  Sc := Res['structuredContent'];
  T := UnoUOtro(TextoDe(M), M.Txt);
end;

procedure TResultados.Dime(const ATool: string; const AArgs: array of const);
begin
  Dime(ATool, Obj(AArgs));
end;

function TResultados.Negada: Boolean;
begin
  Result := Res['isError'].Si;
end;

{ La tool lo niega: es un error, con ese code, y su texto abre con esa constante. Lo que dijo. }
function TResultados.Rechazo(const ANombre, ATool: string; const AArgs: array of const; const ACode, AConstante: string): string;
begin
  Dime(ATool, AArgs);
  Check(ANombre, Negada and Sc['ok'].No and (Sc['code'].Txt = ACode) and Abre(T, AConstante), Copy(Sc.Txt, 1, 160) + ' | ' + Copy(T, 1, 200));
  Result := T;
end;

{ Un changeset abierto: su id. }
function TResultados.Lote: string;
begin
  Dime('delphi_changeset', ['command', 'begin']);
  Result := IdDeChangeset(T);
end;

procedure TResultados.Apila(const AId, AKind: string; const AArgs: array of const);
begin
  Dime('delphi_changeset', Une(['command', 'stage', 'id', AId, 'kind', AKind], AArgs));
end;

procedure TResultados.Ensaya(const AId: string);
begin
  Dime('delphi_changeset', ['command', 'preview', 'id', AId]);
end;

procedure TResultados.Aplica(const AId: string);
begin
  Dime('delphi_changeset', ['command', 'commit', 'id', AId]);
end;

{ Lo que dijo la anterior se queda como estaba. }
procedure TResultados.Suelta(const AId: string);
begin
  Llama('delphi_changeset', ['command', 'rollback', 'id', AId]);
end;

procedure TResultados.Contesta(const ARespuesta: TRespuestaHttp);
begin
  H := ARespuesta;
  Code := H.Codigo;
  B := H.Cuerpo;
end;

{ Un POST tal cual, con la sesion de la bateria si no se da otra. }
procedure TResultados.Manda(const ACuerpo, ASesion: string);
begin
  Contesta(PostSuelto(Cli.Url, ACuerpo, TOK, UnoUOtro(ASesion, Cli.Sesion), 'application/json'));
end;

procedure TResultados.Pide(const AUrl, AAcepta, ASesion: string);
begin
  Contesta(PideSuelto(AUrl, TOK, 30, ['Accept: ' + AAcepta, 'Mcp-Session-Id: ' + ASesion]));
end;

{ GET /files de esa ruta. }
procedure TResultados.Baja(const ARuta: string);
begin
  Contesta(PideSuelto(Format('http://127.0.0.1:%d/files?path=%s', [Port, TNetEncoding.URL.Encode(ARuta)]), TOK));
end;

{ Los parametros de una tool, como los publica tools/list. }
function TResultados.EsquemaDe(const ATool: string): TJson;
begin
  Result := PorClave(TJson.De(Cli.Entera('tools/list'))['result']['tools'].Lista, 'name', 'inputSchema')[ATool]['properties'];
end;

{ Lo que hay en la papelera de la jaula que empieza por ese nombre. }
function TResultados.CopiasDe(const ANombre: string): TArray<string>;
begin
  Result := LosQue(Debajo(Jaula + '\' + PAPELERA),
    function(const F: string): Boolean
    begin
      Result := ExtractFileName(F).StartsWith(ANombre);
    end);
end;

{ La copia DIARIA (la de una edicion) de ese fichero, en la papelera de esa carpeta. }
function CopiasDiarias(const ACarpeta, ANombre: string): TArray<string>;
begin
  Result := LosQue(Debajo(ACarpeta + '\' + PAPELERA),
    function(const F: string): Boolean
    begin
      Result := ExtractFileName(F) = ANombre;
    end);
end;

{ Todo lo que cuelga de una carpeta, por su nombre dentro de ella. }
function Arbol(const ACarpeta: string): TArray<string>;
begin
  Result := Ordena(Cada(Debajo(ACarpeta) + Debajo(ACarpeta, True),
    function(F: string): string
    begin
      Result := ExtractRelativePath(ACarpeta + '\', F);
    end));
end;

function EsSoloLectura(const AFichero: string): Boolean;
begin
  Result := TFileAttribute.faReadOnly in TFile.GetAttributes(AFichero);
end;

{ Sin el +R, los que sigan ahi: si no, no se borran al acabar. }
procedure Escribibles(const AFicheros: TArray<string>);
begin
  for var F in AFicheros do
    if TFile.Exists(F) then
      SoloLectura(F, False);
end;

{ La respuesta entera de una tool que lo hizo. }
function Entra(const ARespuesta: string): Boolean;
begin
  var R := TJson.De(ARespuesta)['result'];
  Result := R.Algo and not R['isError'].Si;
end;

{ La carpeta del dia de la papelera. }
function Hoy: string;
begin
  Result := FormatDateTime('yyyymmdd', Date);
end;

function TResultados.SesionNueva(const ANombre: string): string;
begin
  Result := PostSuelto(Cli.Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params', Obj(['protocolVersion', '2025-03-26', 'capabilities',
    Obj([]), 'clientInfo', Obj(['name', ANombre, 'version', '1'])])])), TOK, '', 'application/json').Cabecera('Mcp-Session-Id');
end;

procedure TResultados.Mide;
begin
  MideLasPrimeras;
  MideLaTercera;
  MideDosALaVez;
  MideLaCuarta;
  MideLaQuinta;
  MideLosProyectos;
  MideLosAlias;
  MideElProtocolo;
  MideLasCopias;
  MideHttpYStdio;
  MideLoQueNoSeDeshace;
  MideLaNovena;
  MideLaDecima;
  MideLa171;
  MideLoQueNoVa;
  MideElEnsayo;
  MideLa172;
  MideAlFinal;
end;

{ E1 a E23: una negativa es un error, con su code. }
procedure TResultados.MideLasPrimeras;
begin
  // la jaula vive bajo %TEMP%: con una ruta larga (~200 caracteres) seis checks salen rojos por MAX_PATH (E138 con MOVE-012
  // "nombre demasiado largo") y no por lo que miden; se dice, para no perseguir un fantasma (decima revision)
  if Length(Jaula) > 150 then
    Writeln(Format('NOTA: la jaula tiene %d caracteres (%s): los checks de rutas largas pueden fallar por MAX_PATH y no ' +
        'por lo que miden; TEMP mas corto', [Length(Jaula), Jaula]));
  Estilo := Jaula + '\Claro.style';
  EscribeDos(Estilo, '''
    object TStyleContainer
      object TLayout
        StyleName = 'boton'
      end
    end

    ''');
  Eco := Jaula + '\eco.txt';
  EscribeDos(ECO, '''
    uno [CFG-001 DENIED]
      '%s (%s) lineas %d-%d de %s:'#10 +
    Roots=D:\Projects\App

    ''');
  Dproj := Jaula + '\App.dproj';
  EscribeDos(Dproj, '<?xml version="1.0" ' +
      'encoding="utf-8"?>'#10'<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>'#10);
  U1252 := Jaula + '\U1252.pas';
  EscribeCrudo(U1252, AAnsi('unit U1252;'#13#10#13#10'// ' +
      'canción'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  U1252Antes := Crudo(U1252);
  Notes := Jaula + '\NOTES.md';
  Escribe(Notes, 'First line.'#10'Second line.'#10);
  Norepo := Jaula + '\norepo';
  CreaCarpeta(Norepo);
  var Etiquetado := Jaula + '\[OPS-001 DENIED] notas.txt';
  EscribeDos(Etiquetado, 'contenido normal'#10);
  Port := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.Res]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  ArrancaHttp(Port);
  Cli := Cliente(Port, TOK, 180, 'resultados');
  Rechazo('E1 delphi_styles sin path es un error INVALID_PARAM', 'delphi_styles', ['command', 'view'], 'INVALID_PARAM',
    SR_SYS_MISSING_PARAM_FMT);
  Rechazo('E2 delphi_styles get sin style es un error INVALID_PARAM', 'delphi_styles', ['command', 'get', 'path', Estilo],
    'INVALID_PARAM', SR_STYLES_NEED_STYLE);
  Rechazo('E3 delphi_config add-unit sin path es un error INVALID_PARAM', 'delphi_config',
    ['command', 'add-unit', 'project', Dproj], 'INVALID_PARAM', SR_UNIT_NEED_PATH);
  Rechazo('E4 delphi_config add-searchpath sin path es un error INVALID_PARAM', 'delphi_config',
    ['command', 'add-searchpath', 'project', Dproj], 'INVALID_PARAM', SR_CONFIG_NEED_PATH);
  Rechazo('E5 delphi_components con una plataforma inventada es un error INVALID_PARAM', 'delphi_components',
    ['platform', 'Amiga500'], 'INVALID_PARAM', SR_PLATAFORMA_NO_VALIDA_FMT);
  Dime('delphi_styles', ['command', 'view', 'path', Estilo]);
  // (revisor de baterias, 18-oct-2026) con CONTENIDO: un exito en prosa no publica structuredContent (sc={}) y un view vacio
  // pasaba
  Check('E6 y un exito sigue siendo exito', (T.Trim <> '') and not Fallo(T) and not Negada and
    not Sc['ok'].No and T.Contains('boton'), Copy(T, 1, 200));
  Dime('delphi_read', ['path', ECO]);
  Check('E8 delphi_read devuelve el contenido tal cual aunque cite etiquetas con resultado', T.Contains('de %s:''#10') and
    T.Contains('Roots=D:\Projects\App') and not T.Contains('srv0'), Cola(T, 300));
  // E9: el caracter no cabe en CP1252 -> el motor se niega; eso ES la respuesta
  Dime('delphi_edit', ['path', U1252, 'insert', 'rutina-global', 'code', '''
    procedure Marca;
    begin
      Writeln('✔');
    end;
    ''']);
  Check('E9 insert rutina-global rechazado por el motor es un FALLO, y no escribe', Negada and
    (Sc['code'].Txt = 'DENIED') and Abre(T, SR_EDIT_CARACTERES_NO_CABEN_FMT) and (Crudo(U1252) = U1252Antes),
    Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  // E10: la carpeta de la segunda operacion aparece como FICHERO entre el preview y el commit: lo imprevisible revienta a
  // mitad y todo se deshace
  var Nueva := Jaula + '\nueva';
  var Cid := Lote;
  Apila(Cid, 'edit', ['path', Notes, 'old', 'Second line.', 'new', 'Second line, cs.']);
  Apila(Cid, 'create', ['path', Nueva + '\sub.txt', 'content', 'x']);
  Ensaya(Cid);
  var Limpio := (TJson.De(T)['unresolved'].Num = 0);
  EscribeDos(Nueva, 'ahora soy un fichero');
  Aplica(Cid);
  // los BYTES: en modo texto un deshacer con otro salto de linea pasaba
  Check('E10 un commit que revienta a mitad es un fallo y DESHACE lo aplicado', (Cid <> '') and Limpio and
    Negada and Abre(T, SR_CHANGESET_ROLLED_BACK_FMT) and (Crudo(Notes) = 'First line.'#10'Second line.'#10),
    Format('%s | %s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200), Repr(Texto(Notes))]));
  Borra(Nueva);
  var Cid2 := Lote;
  Apila(Cid2, 'create', ['path', Notes + '\sub.txt', 'content', 'x']);
  Ensaya(Cid2);
  Check('E17 crear dentro de un FICHERO se niega en el preview (INVALID_PARAM)', Abre(T, SR_CHANGESET_PADRE_FICHERO_FMT) and
    (Resultado(T) = 'INVALID_PARAM'), Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  Suelta(Cid2);
  Dime('delphi_git', ['command', 'status', 'repo', Norepo]);
  // sin repo, desde la 1.22.2 su propio NOT_FOUND (GIT-082), con lo que dijo git
  Check('E11 git con exit<>0 es un fallo que lo dice (y trae la salida de git)', Negada and
    Abre(T, SR_GIT_NO_ES_REPO_FMT) and T.Contains('not a git repository'),
    Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  var BAD := Jaula + '\subida.bin';
  // a trozos: con el fichero entero en una llamada no se escribe nada (UPLOAD-015)
  for var A in SubidaEnDos(BAD, 'abc', StringOfChar('0', 64)) do
  begin
    Dime('delphi_upload', A);
  end;
  Check('E12 una subida a trozos cuya sha no cuadra es un fallo (y queda apartada)', Negada and
    Abre(T, SR_UPLOAD_SHA_MISMATCH_FMT) and not Existe(BAD) and not Existe(BAD + '.corrupt') and
    (Length(Copias(Jaula, 'subida.bin', CAJON_CORRUPTOS)) = 1), Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  Dime('delphi_read', ['path', Etiquetado]);
  Check('E13 un fichero que se llama como una etiqueta se lee como exito', not Negada and
    T.Contains('contenido normal'), Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  Rechazo('E14 sin ruta: INVALID_PARAM, y dice que falta', 'delphi_read', ['path', ''], 'INVALID_PARAM', SR_GUARD_RUTA_VACIA);
  var Tanda := EnJson(Lista([Obj(['old', 'First line.', 'new', 'First line!']),
    Obj(['old', 'ESTA LINEA NO EXISTE', 'new', 'x'])]));
  Rechazo('E15 una tanda que cae por un ancla que no esta es NOT_FOUND', 'delphi_textedit', ['path', Notes, 'edits', Tanda],
    'NOT_FOUND', SR_PATCH_EDITS_ROLLED_FMT);
  Rechazo('E16 compilar un .dproj que no existe es NOT_FOUND', 'delphi_build',
    ['project', Jaula + '\NoEsta.dproj', 'platform', 'Win64'], 'NOT_FOUND', SR_BUILD_DPROJ_NO_EXISTE_FMT);
  Rechazo('E18 un parametro obligatorio que falta es INVALID_PARAM (no su valor por defecto)', 'delphi_hover',
    ['path', U1252, 'character', 0], 'INVALID_PARAM', SR_SYS_MISSING_PARAM_FMT);
  Tanda := EnJson(Lista([Obj(['old', 'interface', 'new', 'interface // uno']),
    Obj(['old', 'implementation'#10#10'end.', 'new', 'implementation'#10'// ✔'#10'end.'])]));
  Dime('delphi_edit', ['path', U1252, 'edits', Tanda]);
  Check('E19 una tanda que revienta a mitad deshace la primera edicion (DENIED, no INTERNAL)', Negada and
    (Sc['code'].Txt = 'DENIED') and Abre(T, SR_PATCH_EDITS_ROLLED_FMT) and (Crudo(U1252) = U1252Antes),
    Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  Pcfg := Jaula + '\Cfg';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Cfg', 'dir', Pcfg]);
  Rechazo('E20 compilar con una configuracion que el proyecto no tiene es NOT_FOUND', 'delphi_build',
    ['project', Pcfg + '\Cfg.dproj', 'platform', 'Win64', 'config', 'Relase'], 'NOT_FOUND', SR_TEST_CONFIG_FMT);
  Check('E20 ...y no queda la carpeta Relase', not Existe(Pcfg + '\Win64\Relase'), Junta(Nombres(Pcfg)));
  Rechazo('E21 una CARPETA donde va un fichero es INVALID_PARAM', 'delphi_textedit', ['path', Norepo, 'old', 'a', 'new', 'b'],
    'INVALID_PARAM', SR_LSP_IS_FOLDER_FMT);
  Rechazo('E22 un comando de changeset mal escrito es INVALID_PARAM (no "no existe")', 'delphi_changeset',
    ['command', 'stauts'], 'INVALID_PARAM', SR_CHANGESET_CMD);
  Rechazo('E23 delphi_create con un "project" que no es un proyecto: INVALID_PARAM', 'delphi_create',
    ['kind', 'form-vcl', 'name', 'FZ', 'project', ECO], 'INVALID_PARAM', SR_UNIT_PROJECT_EXT_FMT);
  Check('E23 ...y no escribe nada', not Existe(Jaula + '\FZ.pas'), Junta(Nombres(Jaula)));
  // tercera revision
  Notas := Jaula + '\notas.txt';
  EscribeDos(Notas, 'mis notas'#10);
end;

{ E24 a E32. }
procedure TResultados.MideLaTercera;
begin
  Rechazo('E24 delphi_package con un outfile que no es .zip: INVALID_PARAM', 'delphi_package',
    ['dir', Norepo, 'outfile', Notas], 'INVALID_PARAM', SR_PACKAGE_OUTFILE_ZIP_FMT);
  Check('E24 ...y las notas siguen siendo las notas', Texto(Notas) = 'mis notas'#10, Copy(Crudo(Notas), 1, 20));
  Grepo := Jaula + '\grepo';
  CreaCarpeta(Grepo);
  Llama('delphi_git', ['repo', Grepo, 'command', 'init']);
  // 1.19.0: sin args; cada comando con sus campos
  Llama('delphi_git',
    ['repo', Grepo, 'command', 'config', 'name', 'user.name', 'message', 'Probe Bot']);
  Llama('delphi_git',
    ['repo', Grepo, 'command', 'config', 'name', 'user.email', 'message', 'probe@example.com']);
  EscribeDos(Grepo + '\a.txt', 'uno'#10);
  Llama('delphi_git', ['repo', Grepo, 'command', 'add', 'paths', Lista(['a.txt'])]);
  Dime('delphi_git', ['repo', Grepo, 'command', 'commit', 'message', 'uno']);
  EscribeDos(Grepo + '\a.txt', 'dos'#10);
  // 1.19.0: --quiet (exit=1 con diferencias, GIT-037) se fue con los args: el diff con diferencias es un exito que dice
  // cuantas
  Dime('delphi_git', ['repo', Grepo, 'command', 'diff', 'format', 'shortstat']);
  Check('E25 git diff con diferencias es un exito que lo dice (format=shortstat)', not Negada and
    T.StartsWith('exit=0') and T.Contains('1 file changed'), Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  Dime('delphi_git', ['repo', Grepo, 'command', 'diff', 'args', '--quiet']);
  Check('E25b la forma vieja (args=--quiet) es GIT-068 y no llega a git', Negada and
    Es(T, SR_GIT_ARGS_RETIRADO) and not LlegoAGit(T), Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  Rechazo('E26 crear DENTRO de un fichero es INVALID_PARAM (salia INTERNAL)', 'delphi_textedit',
    ['path', ECO + '\x.txt', 'create', True, 'content', 'x'], 'INVALID_PARAM', SR_GUARD_FICHERO_EN_RUTA_FMT);
  var Cid3 := Lote;
  // se niega ya al APILAR (octava revision: stage mira lo que el preview)
  Apila(Cid3, 'create', ['path', Norepo, 'content', 'x']);
  Check('E27 changeset: crear donde hay una CARPETA se niega al apilar (INVALID_PARAM)', (Cid3 <> '') and
    Abre(T, SR_LSP_IS_FOLDER_FMT) and (Resultado(T) = 'INVALID_PARAM'),
    Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  Suelta(Cid3);
  Rechazo('E28 changeset sin id: INVALID_PARAM (decia "ese changeset no existe")', 'delphi_changeset',
    ['command', 'stage', 'kind', 'create', 'path', Jaula + '\n.txt', 'content', 'x'], 'INVALID_PARAM', SR_CHANGESET_NEED_ID);
  Rechazo('E29 compilar una CARPETA es INVALID_PARAM (decia "no existe")', 'delphi_build',
    ['project', Norepo, 'platform', 'Win64'], 'INVALID_PARAM', SR_LSP_IS_FOLDER_FMT);
  Rechazo('E30 una entrada con "new" que no es texto: INVALID_PARAM (dejaba la linea en blanco con OK)', 'delphi_edit',
    ['path', U1252, 'edits', EnJson(Lista([Obj(['old', 'implementation', 'new', Obj(['x', 1])])]))], 'INVALID_PARAM',
    SR_PATCH_EDIT_NO_TEXTO_FMT);
  Check('E30 ...y el fichero sigue igual', Crudo(U1252) = U1252Antes, '');
  var MAC := Jaula + '\Mac.pas';
  Rechazo('E31 una unit con un eol que no existe: INVALID_PARAM (createunit creaba en CRLF)', 'delphi_create',
    ['kind', 'unit', 'name', 'Mac', 'dir', Jaula, 'eol', 'mac'], 'INVALID_PARAM', SR_TEXT_EOL_FMT);
  Check('E31 ...y no crea nada', not Existe(MAC), Junta(Nombres(Jaula)));
  var Dpcfg := Pcfg + '\Cfg.dproj';
  var DpcfgAntes := Crudo(Dpcfg);
  Rechazo('E32 set-sdk sin sdk: INVALID_PARAM (quitaba el que hubiera, con exito)', 'delphi_config',
    ['project', Dpcfg, 'command', 'set-sdk', 'platform', 'Linux64'], 'INVALID_PARAM', SR_CFG_NEED_SDK_FMT);
  Rechazo('E32 set-profile sin profile: INVALID_PARAM', 'delphi_config',
    ['project', Dpcfg, 'command', 'set-profile', 'platform', 'Linux64'], 'INVALID_PARAM', SR_CFG_NEED_PROFILE_FMT);
  Check('E32 ...y el .dproj no se toca', Crudo(Dpcfg) = DpcfgAntes, '');
end;

{ E33 y E34. }
procedure TResultados.MideDosALaVez;
begin
  // dos agentes a la vez: el 1 alterna un bloque con una TANDA, el 2 sube una marca con ediciones sueltas (medido en vivo el
  // 27-sep: el 2 recibia OK para "marca 1" y en el disco quedaba "marca 0")
  var BIG := Jaula + '\Big.pas';
  Llama('delphi_create', ['kind', 'unit', 'name', 'Big', 'dir', Jaula]);
  var Relleno := string.Join(#10, CadaNumero(0, 19999, function(I: Integer): string
    begin
      Result := Format('// relleno %d', [I]);
    end));
  Llama('delphi_edit', ['path', BIG, 'old', 'implementation', 'new', '''
    implementation

    procedure A;
    begin
    end;

    // marca 0

    ''' + Relleno]);
  Cli2 := Cliente(Port, TOK, 180, 'resultados-2');
  var BX := 'procedure A;'#10'begin'#10'end;';
  var BY := '''
    procedure A;
    begin
      // y
    end;
    ''';
  var EnElDisco := BX; // lo ultimo que el agente 1 recibio como OK
  var Tandas := 0;
  var Marca := 0;
  var H1 := EnHilo(
    procedure
    begin
      for var Vez := 1 to 10 do
      begin
        var Otro := IfThen(EnElDisco = BX, BY, BX);
        if Entra(Cli.Entera('tools/call', Obj(['name', 'delphi_edit', 'arguments', Obj(['path', BIG, 'edits', EnJson(Lista([Obj(['old', EnElDisco, 'new',
          Otro])]))])]), 300)) then
        begin
          EnElDisco := Otro;
          Inc(Tandas);
        end;
      end;
    end);
  var H2 := EnHilo(
    procedure
    begin
      for var Vez := 1 to 10 do
        if Entra(Cli2.Entera('tools/call', Obj(['name', 'delphi_edit', 'arguments', Obj(['path', BIG, 'old', Format('// marca %d', [Marca]), 'new',
          Format('// marca %d', [Marca + 1])])]), 300)) then
          Inc(Marca);
    end);
  H1.Start;
  H2.Start;
  H1.Espera;
  H2.Espera;
  var Disco := TextoUtf8(BIG).Replace(#13#10, #10);
  // ...y la TANDA (el agente 1, la que no tomaba el cerrojo) consiguio OKs: sin ninguno, lo suyo seguia en BX, que ya estaba, y la carrera no se ejercitaba
  // (revisor de baterias, 18-oct-2026)
  Check('E33 dos agentes a la vez: lo que cada uno recibio como OK esta en el disco', (Marca = 10) and (Tandas >= 1) and
    Disco.Contains(Format('// marca %d'#10, [Marca])) and Disco.Contains(EnElDisco), Format('agente2 OK hasta marca %d, agente1 %d; en disco: %s', [Marca,
    Tandas, Copy(Disco, 1, 300)]));
  // un commit y un delphi_create del MISMO fichero a la vez (medido en la verificacion de la tercera ronda: delphi_create no
  // tomaba el cerrojo, creaba con OK a mitad del commit, el commit fallaba por "ya existe" y su deshacer BORRABA el fichero
  // del otro agente)
  var CR := Jaula + '\carrera';
  CreaCarpeta(CR);
  var Fsc: TArray<string> := nil;
  for var I := 0 to 199 do
  begin
    var P := CR + '\' + Format('c%.3d.txt', [I]);
    Escribe(P, 'linea'#10);
    Fsc := Fsc + [P];
  end;
  var UX := CR + '\UAgente2.pas';
  var Cid4 := Lote;
  for var P in Fsc do
  begin
    Apila(Cid4, 'edit', ['path', P, 'old', 'linea', 'new', 'linea del commit']);
  end;
  Apila(Cid4, 'create', ['path', UX, 'content', '''
    unit UAgente2;
    interface
    implementation
    end.

    ''']);
  Ensaya(Cid4);
  // (revisor de baterias, 18-oct-2026) el lote se abrio y el preview salio limpio: si no, el commit no aplicaba nada y el
  // create corria solo
  Check('E34 preparacion: el lote abierto y su preview limpio', (Cid4 <> '') and (TJson.De(T)['unresolved'].Num = 0),
    Copy(T, 1, 200));
  var FinCommit := '';
  var Hc := EnHilo(
    procedure
    begin
      FinCommit := Cli.Entera('tools/call', Obj(['name', 'delphi_changeset', 'arguments', Obj(['command', 'commit', 'id', Cid4])]), 300);
    end);
  Hc.Start;
  var T0 := Segundos;
  var AMitad := False;
  while Segundos - T0 < 60 do
  begin
    try
      if Texto(Fsc[50]) <> 'linea'#10 then
      begin
        AMitad := True;
        Break;
      end;
    except
    end;
    Sleep(1);
  end;
  var R2 := Cli2.Entera('tools/call', Obj(['name', 'delphi_create', 'arguments', Obj(['kind', 'unit', 'name', 'UAgente2', 'dir', CR, 'content',
    'unit UAgente2;'#10#10'interface'#10#10'// DEL AGENTE 2'#10#10'implementation'#10#10'end.'#10])]), 300);
  Hc.Espera;
  var Ok2 := Entra(R2);
  var Okc := Entra(FinCommit);
  var Cont: string;
  if Existe(UX) then
    Cont := Texto(UX)
  else
    Cont := '';
  // (a_mitad: el create se mando A MITAD del commit, no a los 60 s)
  Check('E34 un commit y un delphi_create del mismo fichero a la vez: lo que recibio OK esta en el disco', AMitad and
    (Ok2 <> Okc) and (Cont <> '') and (Cont.Contains('DEL AGENTE 2') = Ok2),
    Format('create OK=%s, commit OK=%s, en disco: %s',
    [BoolToStr(Ok2, True), BoolToStr(Okc, True), Copy(Cont, 1, 60)]));
end;

{ E35 a E47. }
procedure TResultados.MideLaCuarta;
begin
  Rechazo('E35 una tanda de delphi_textedit sobre una CARPETA: INVALID_PARAM (decia "no existe")', 'delphi_textedit',
    ['path', Norepo, 'edits', EnJson(Lista([Obj(['old', 'a', 'new', 'b'])]))], 'INVALID_PARAM', SR_LSP_IS_FOLDER_FMT);
  var PKD := Jaula + '\paq';
  CreaCarpeta(PKD);
  EscribeDos(PKD + '\app.txt', 'app'#10);
  Rechazo('E36 package con un FICHERO en el camino del outfile: INVALID_PARAM (salia INTERNAL)', 'delphi_package',
    ['dir', PKD, 'outfile', ECO + '\p.zip'], 'INVALID_PARAM', SR_GUARD_FICHERO_EN_RUTA_FMT);
  Dime('delphi_package', ['dir', PKD, 'outfile', Jaula + '\nueva\sub\p.zip']);
  Check('E36 ...una carpeta que no existia se crea', not Negada and Existe(Jaula + '\nueva\sub\p.zip'),
    Copy(T, 1, 200));
  var VAL := Jaula + '\valioso.zip';
  EscribeCrudo(VAL, 'PK-lo-mio');
  Dime('delphi_package', ['dir', PKD, 'outfile', VAL]);
  var LasCopias := LosQue(Debajo(Jaula + '\' + PAPELERA), function(const Ruta: string): Boolean
    begin
      Result := ExtractFileName(Ruta).StartsWith('valioso.zip');
    end);
  Check('E36 ...y un .zip que ya estaba se copia antes de pisarlo', not Negada and
    Alguno(LasCopias, function(const P: string): Boolean
    begin
      Result := (Crudo(P) = 'PK-lo-mio');
    end), Format('%s | copias=%s', [Copy(T, 1, 150), Junta(LasCopias)]));
  Rechazo('E37 una ruta RELATIVA es INVALID_PARAM (decia "fuera de la jaula")', 'delphi_textedit',
    ['path', 'relativa\x.txt', 'old', 'a', 'new', 'b'], 'INVALID_PARAM', SR_GUARD_RUTA_RELATIVA_FMT);
  Rechazo('E38 un entero negativo es INVALID_PARAM (delphi_read lo tomaba por el defecto)', 'delphi_read',
    ['path', Notes, 'fromline', -2], 'INVALID_PARAM', SR_SYS_PARAM_VALUE_FMT);
  Dime('delphi_search', ['root', Jaula, 'query', 'First', 'pattern', '*.nadadenada']);
  Check('E39 delphi_search con una mascara que no casa con nada lo dice (maskNote)', not Negada and
    Es(TJson.De(T)['maskNote'].Txt, SN_SEARCH_MASK_NO_MATCH_FMT), Copy(T, 1, 250));
  Dime('delphi_help', []);
  // desde la 1.17.0 dice ademas POR QUE faltan (un agente creyo que se habian fusionado): la fila del vault no esta y la nota
  // de "sin vault" si
  Check('E40 delphi_help no anuncia vault_* sin vault (y dice por que faltan)', not Negada and
    T.Contains('delphi_git') and not T.Contains(Copy(SF_HELP_TASKS_VAULT_LEER.Trim, 1, 20)) and
    T.Contains(Copy(SF_HELP_TASKS_SIN_VAULT.Trim, 1, 30)), Cola(T, 400));
  LFU := Jaula + '\Lf.pas';
  Dime('delphi_create', ['kind', 'unit', 'name', 'Lf', 'dir', Jaula, 'eol', 'lf']);
  Check('E41 una unit eol=lf sin content escribe LF', not Negada and Existe(LFU) and
    not Crudo(LFU).Contains(#13), Copy(T, 1, 200));
  EscribeDos(Grepo + '\a.txt', 'rebase'#10);
  // 1.19.0: sin --exit-code; el diff a secas con cambios
  Dime('delphi_git', ['repo', Grepo, 'command', 'diff']);
  Check('E42 git diff con cambios: exito, sin las pistas de un fallo', not Negada and
    T.StartsWith('exit=0') and T.Contains('+rebase') and not Es(T, SN_GIT_HINT_OVERRIDE), Copy(T, 1, 300));
  // (el bloqueo por otro proceso es mc.bloqueado: aqui habia CreateFileW a mano)
  var Ocup := Jaula + '\ocupado.txt';
  EscribeDos(Ocup, 'alguien lo tiene'#10);
  // GENERIC_READ, sin compartir
  var Preso33 := Cogido(Ocup);
  try
    Dime('delphi_read', ['path', Ocup]);
  finally
    Preso33.Free;
  end;
  Check('E43 un fichero que otro proceso tiene abierto es DENIED (era INTERNAL)', Negada and
    (Sc['code'].Txt = 'DENIED') and Abre(T, SR_FICHERO_OCUPADO_FMT),
    Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 200)]));
  // E44 RETIRADO en la 1.27: su fixture ('implementation uses System.SysUtils;' en una linea) era el "sin sitio para la
  // declaracion", y lo era solo para la regla de la linea que es la palabra. Por LA regla de la seccion (FinDeSeccion) es un
  // sitio legal, y la declaracion entra (P10 del revisor del paisaje; lo mide test_seccion_visible_127 V1). HUECO declarado:
  // el deshacer de visible=true (SR_EDIT_VISIBLE_DESHECHO_FMT) ya solo lo alcanza un fallo de la SEGUNDA escritura (otro
  // proceso coge el fichero entre las dos), y no hay fixture determinista para eso
  var Vis2 := Jaula + '\Vis2.pas';
  EscribeDos(Vis2, '''
    unit Vis2;

    interface

    end.

    ''');
  var Vis2Antes := Crudo(Vis2);
  Dime('delphi_edit', ['path', Vis2, 'insert', 'rutina-global', 'code', 'procedure Hola;'#10'begin'#10'end;']);
  Check('E44b insert en una unit SIN implementation: no hay frontera (EDIT-049) y nada escrito (el cuerpo caia en el ' +
      'interface)', Negada and Abre(T, SR_EDIT_ENCUENTRO_FRONTERA_FINAL_UNIT) and (Crudo(Vis2) = Vis2Antes),
    Format('%s | %s', [Copy(Sc.Txt, 1, 120), Copy(T, 1, 250)]));
  var NV := Jaula + '\nv1';
  var N2 := Jaula + '\nueva2';
  CreaCarpeta(N2);
  var Cid5 := Lote;
  Apila(Cid5, 'create', ['path', NV + '\nv2\c.txt', 'content', 'x']);
  Apila(Cid5, 'create', ['path', N2 + '\sub.txt', 'content', 'x']);
  Ensaya(Cid5);
  QuitaCarpeta(N2);
  EscribeDos(N2, 'ahora soy un fichero');
  Aplica(Cid5);
  Check('E45 el deshacer de un commit quita las carpetas que creo', Negada and
    Es(T, SR_CHANGESET_ROLLED_BACK_FMT) and Es(T, SR_GUARD_FICHERO_EN_RUTA_FMT) and not Existe(NV),
    Format('%s | %s', [Copy(T, 1, 200), Junta(Nombres(Jaula))]));
  Borra(N2);
  TAP := Jaula + '\tapada';
  CreaCarpeta(TAP);
  EscribeDos(TAP + '\' + PAPELERA, 'un fichero donde van las copias');
  EscribeDos(TAP + '\n.txt', 'uno'#10);
  Rechazo('E46 un FICHERO donde el servidor guarda sus copias es DENIED (la ruta era buena)', 'delphi_textedit',
    ['path', TAP + '\n.txt', 'old', 'uno', 'new', 'dos'], 'DENIED', SR_GUARD_FICHERO_EN_CARPETA_SERVIDOR_FMT);
  // ('nul.txt' es un nombre reservado: GUARD-027)
  var NUL := Jaula + '\nulo.txt';
  EscribeDos(NUL, '''
    queda
    borrame
    queda

    ''');
  Dime('delphi_textedit', ['path', NUL, 'edits',
    EnJson(Lista([Obj(['old', 'borrame', 'new', Nulo, 'delete', True])]))]);
  Check('E47 "new": null es "sin new": delete sigue borrando', not Negada and
    (Texto(NUL) = 'queda'#10'queda'#10), Copy(T, 1, 200));
end;

{ E48 a E57. }
procedure TResultados.MideLaQuinta;
begin
  // quinta revision
  var TJ := Jaula + '\tj';
  CreaCarpeta(TJ);
  // fuera de la jaula
  var Vict := Base + '\victima';
  // La papelera de OTRO proyecto, con su carpeta del dia y su cajon: es el montaje en el que el codigo de antes SI fugaba
  // (contestaba DELETED y dejaba la copia dentro de la victima). Sin la carpeta del dia fallaba antes de escribir y el check
  // caia solo por el codigo (sexta revision).
  CreaCarpeta(Vict + '\' + FormatDateTime('yyyymmdd', Date) + '\' + CAJON_BORRADOS);
  EscribeDos(Vict + '\suyo.txt', 'de otro'#10);
  var AntesVict := Arbol(Vict);
  var Junction_ := TJ + '\' + PAPELERA;
  Ejecuta(['cmd', '/c', 'mklink', '/J', Junction_, Vict]);
  // sin el junction la prueba mide otra cosa (una papelera normal): se dice
  Check('E48 fixture: la papelera es de verdad un junction a la victima', EsEnlace(Junction_), Junction_);
  var XJ := TJ + '\x.txt';
  EscribeDos(XJ, 'x'#10);
  Dime('delphi_delete', ['path', XJ]);
  Check('E48 delete con la papelera enlazada FUERA de la jaula: DENIED y nada se mueve', TDirectory.Exists(Junction_) and
    Negada and (Sc['code'].Txt = 'DENIED') and Existe(XJ) and Iguales(Arbol(Vict), AntesVict),
    Format('%s | %s | victima=%s', [Copy(Sc.Txt, 1, 100), Copy(T, 1, 200), Junta(Arbol(Vict))]));
  // desde la 1.30 (informes de Fable) un move a un dest que no existe es un renombrado y no copia nada a la papelera: se hace,
  // y lo de fuera ni se toca
  Dime('delphi_move', ['path', XJ, 'dest', TJ + '\y.txt']);
  Check('E48 ...y move de un fichero (un renombrado, sin copia previa): se hace y la victima no se toca',
    not Negada and not Existe(XJ) and Existe(TJ + '\y.txt') and Iguales(Arbol(Vict), AntesVict),
    Format('%s | victima=%s', [Copy(T, 1, 200), Junta(Arbol(Vict))]));
  // ...y la MEZCLA, que SI copia antes a esa papelera: DENIED y nada se mueve (control de antes)
  var CJ := TJ + '\carp';
  var DJ := TJ + '\dst';
  CreaCarpeta(CJ);
  CreaCarpeta(DJ);
  EscribeDos(CJ + '\m.txt', 'm'#10);
  EscribeDos(DJ + '\o.txt', 'o'#10);
  Dime('delphi_move', ['path', CJ, 'dest', DJ]);
  Check('E48 ...y la mezcla en una carpeta que existe (su copia previa va a esa papelera): DENIED y nada se mueve',
    Negada and Existe(CJ + '\m.txt') and not Existe(DJ + '\m.txt') and Iguales(Arbol(Vict), AntesVict),
    Format('%s | victima=%s', [Copy(T, 1, 200), Junta(Arbol(Vict))]));
  Dime('delphi_upload', ['path', TAP + '\n.txt', 'offset', 0, 'chunkbase64', EnBase64('nuevo'#10)]);
  Check('E50 upload sin poder copiar lo que pisa: DENIED y no escribe', Negada and
    Es(T, SR_GUARD_FICHERO_EN_CARPETA_SERVIDOR_FMT) and (Sc['code'].Txt = 'DENIED') and (Texto(TAP + '\n.txt') = 'uno'#10),
    Format('%s | %s', [Copy(Sc.Txt, 1, 100), Copy(T, 1, 200)]));
  var UTF := Jaula + '\utf.txt';
  var St := Arranca([], 120, '', '', 'utf8');
  var Rs := TextoDe(TJson.De(St.Cruda(EnJson(Obj(['jsonrpc', '2.0', 'id', 77, 'method', 'tools/call', 'params', Obj(['name', 'delphi_textedit', 'arguments',
    Obj(['path', UTF, 'create', True, 'content', 'canción ✔ ñ'#10])])])), 77)));
  Cierra(TCliente(St));
  Srv := Cli;
  var EnDisco: string;
  if Existe(UTF) then
    EnDisco := DeUtf8(Crudo(UTF))
  else
    EnDisco := '';
  Check('E51 stdio: lo que el cliente manda en UTF-8 llega entero (acentos y un simbolo)', (Rs <> '') and (EnDisco <> '') and
    EnDisco.Contains('canción ✔ ñ'), Format('%s | %s', [Repr(EnDisco), Copy(Rs, 1, 150)]));
  NotesAntes := Crudo(Notes);
  Dime('delphi_textedit', ['path', Notes, 'edits',
    EnJson(Lista([Obj(['old', 'First line.', 'new', 'X', 'delete', 'yes'])]))]);
  Check('E52 una entrada de "edits" con un booleano que no lo es: INVALID_PARAM y nada escrito', Negada and
    (Sc['code'].Txt = 'INVALID_PARAM') and Es(T, SR_PATCH_EDIT_VALOR_FMT) and (Crudo(Notes) = NotesAntes),
    Format('%s | %s', [Copy(Sc.Txt, 1, 100), Copy(T, 1, 200)]));
  Dime('delphi_textedit', ['path', Notes, 'edits',
    EnJson(Lista([Obj(['old', 'First line.', 'new', 'X', 'toline', -1])]))]);
  Check('E52 ...y un entero negativo en una entrada, igual', Negada and (Sc['code'].Txt = 'INVALID_PARAM') and
    Es(T, SR_PATCH_EDIT_VALOR_FMT) and (Crudo(Notes) = NotesAntes), Copy(T, 1, 200));
  Rechazo('E53 un texto que llega como lista es INVALID_PARAM (se escribia su JSON)', 'delphi_textedit',
    ['path', Notes, 'old', Lista(['First line.']), 'new', 'X'], 'INVALID_PARAM', SR_SYS_PARAM_VALUE_FMT);
  // (revisor de baterias, 18-oct-2026) una entrada que CAMBIA algo, en un fichero suyo: con old == new "los bytes iguales"
  // pasaban siempre, y un error de protocolo (res={}) tambien
  var Notes53 := Jaula + '\notas53.md';
  EscribeCrudo(Notes53, 'uno'#10'dos'#10);
  Dime('delphi_textedit', ['path', Notes53, 'edits', Lista([Obj(['old', 'dos', 'new', 'DOS'])])]);
  Check('E53 ...pero "edits" como lista JSON de verdad se acepta (y se aplica)', not Fallo(T) and not Negada and
    (Crudo(Notes53) = 'uno'#10'DOS'#10), Copy(T, 1, 200));
  GRP := Jaula + '\Grupo.groupproj';
  EscribeDos(GRP, '<Project><ItemGroup><Projects Include="App.dproj"/></ItemGroup></Project>'#10);
  var Preso34 := Cogido(GRP);
  try
    Dime('delphi_config', ['command', 'view', 'project', GRP]);
  finally
    Preso34.Free;
  end;
  Check('E54 config view de un .groupproj que otro tiene abierto: DENIED (SYS-027)', Negada and
    (Sc['code'].Txt = 'DENIED') and Es(T, SR_FICHERO_OCUPADO_FMT), Format('%s | %s', [Copy(Sc.Txt, 1, 100), Copy(T, 1, 200)]));
  Rechazo('E55 una ruta de Linux (/home/x) es INVALID_PARAM en la entrada', 'delphi_list', ['root', '/home/x'],
    'INVALID_PARAM', SR_GUARD_RUTA_RELATIVA_FMT);
  Rechazo('E55 ...y una relativa en delphi_search', 'delphi_search', ['root', 'rel\dir', 'query', 'x'], 'INVALID_PARAM',
    SR_GUARD_RUTA_RELATIVA_FMT);
  LFAntes := Crudo(LFU);
  Dime('delphi_edit', ['path', LFU, 'old', 'interface', 'new', 'x', 'edits',
    EnJson(Lista([Obj(['old', 'interface', 'new', 'y'])]))]);
  Check('E56 modos de delphi_edit que no combinan: INVALID_PARAM y nada escrito', Negada and
    (Sc['code'].Txt = 'INVALID_PARAM') and Abre(T, SR_EDIT_MODOS_NO_COMBINAN_FMT) and (Crudo(LFU) = LFAntes), Copy(T, 1, 200));
  var Otra := Jaula + '\Otra.pas';
  Dime('delphi_create', ['kind', 'unit', 'name', 'Otra', 'dir', Jaula, 'content', '''
    unit NoCasa;

    interface

    implementation

    end.

    ''']);
  Check('E57 una unit con un content cuyo "unit" no casa: INVALID_PARAM y nada creado', Negada and
    (Sc['code'].Txt = 'INVALID_PARAM') and Abre(T, SR_CREATE_CONTENT_NAME_FMT) and not Existe(Otra), Copy(T, 1, 200));
end;

{ E58 a E73. }
procedure TResultados.MideLosProyectos;
begin
  PAN := Jaula + '\pan';
  Dime('delphi_create', ['kind', 'project-console', 'name', 'Pan', 'dir', PAN]);
  DPRPAN := PAN + '\Pan.dpr';
  DprojPAN := PAN + '\Pan.dproj';
  Check('E58 fixture: el proyecto se crea', Existe(DPRPAN) and Existe(DprojPAN), Copy(T, 1, 200));
  if Existe(DprojPAN) then
  begin
    var ANTDPR := Crudo(DPRPAN);
    var ANTDproj := Crudo(DprojPAN);
    SoloLectura(DprojPAN, True);
    try
      Dime('delphi_create', ['kind', 'unit', 'name', 'UPan', 'project', DprojPAN]);
    finally
      SoloLectura(DprojPAN, False);
    end;
    Check('E58 delphi_create con un proyecto que no se deja registrar: fallo y NADA creado', Negada and
      Abre(T, SR_CREATE_CREADA_NO_REGISTRADA_FMT) and not Existe(PAN + '\UPan.pas') and (Crudo(DPRPAN) = ANTDPR) and
      (Crudo(DprojPAN) = ANTDproj), Format('%s | %s | %s', [Copy(Sc.Txt, 1, 100), Copy(T, 1, 250), Junta(Nombres(PAN))]));
    Dime('delphi_create', ['kind', 'unit', 'name', 'UDel', 'project', DprojPAN]);
    var Udel := PAN + '\UDel.pas';
    Check('E59 fixture: la unit se crea y registra', not Negada and Existe(Udel), Copy(T, 1, 200));
    ANTDPR := Crudo(DPRPAN);
    SoloLectura(DprojPAN, True);
    try
      Dime('delphi_delete', ['path', Udel]);
    finally
      SoloLectura(DprojPAN, False);
    end;
    Check('E59 borrar una unit con un proyecto de solo lectura: borrada, el .dpr igual y la nota (FILE-046)',
      not Negada and Abre(T, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(Udel) and
      (Crudo(DPRPAN) = ANTDPR) and Es(T, SN_REFERENCIAS_A_LO_BORRADO_FMT),
      Format('%s | %s', [Copy(Sc.Txt, 1, 100), Cola(T, 400)]));
  end;
  Rechazo('E60 styles lint con un project que no existe: NOT_FOUND', 'delphi_styles',
    ['command', 'lint', 'path', Jaula, 'project', Jaula + '\nada.dproj'], 'NOT_FOUND', SR_STYLES_PROJECT_NO_EXISTE_FMT);
  var Vacio := Jaula + '\vacio.txt';
  EscribeCrudo(Vacio, '');
  Dime('delphi_read', ['path', Vacio]);
  Check('E61 leer un fichero VACIO es un exito (salia EDIT-100 INVALID_PARAM)', not Negada and
    Abre(T, SK_EDIT_LECTURA_VACIO_FMT), Copy(T, 1, 200));
  Dime('delphi_read', ['path', Notes]);
  Check('E61 ..."a\nb\n" son 2 lineas, sin una tercera fantasma', not Negada and
    T.Contains('Lines 1-2 of 2 ') and not T.Contains('3|'), Copy(T, 1, 300));
  var LT := Jaula + '\lt';
  CreaCarpeta(LT);
  for var N in ['a.txt', 'b.txt', 'c.txt'] do
    EscribeDos(LT + '\' + N, N + #10);
  Llama('delphi_delete', ['path', LT + '\a.txt']);
  Dime('delphi_list', ['root', LT, 'pattern', '*;*.txt', 'includetrash', True]);
  var J := TJson.De(T);
  var Rutas := Cada(DeCadaGrupo(J), function(const F: TJson): string
    begin
      Result := F['path'].Txt;
    end);
  var Vivas := LosQue(Rutas, function(const R: string): Boolean
    begin
      Result := not R.Contains(PAPELERA);
    end);
  // shownTrash cuenta COPIAS: la marca de dueno (.by) no es otra (septima)
  Check('E62 delphi_list includetrash con mascaras solapadas: cada fichero UNA vez', (Length(Vivas) = 2) and
    (Length(Rutas) > 2) and (Length(Menos(Rutas, nil)) = Length(Rutas)) and (J['total'].Num = Length(Rutas)) and
    (J['shownTrash'].Num = Length(LosQue(Rutas, function(const R: string): Boolean
    begin
      Result := not MatchStr(R, Vivas) and not EsMarcaDeDueno(R);
    end))), Format('%s | %s', [J['total'].Txt, Junta(Rutas)]));
  var Marcas := LosQue(Rutas, function(const R: string): Boolean
    begin
      Result := EsMarcaDeDueno(R);
    end);
  Check('E120 LIST-008 cuenta las marcas .by aparte (las llamaba "live files")', (Length(Marcas) >= 1) and
    Abre(J['trashNote'].Txt, SN_LIST_SHOWN_TRASH_FMT) and (J['shownMarkers'].Num = Length(Marcas)),
    Format('%s | %s', [Junta(Marcas), J['trashNote'].Txt]));
  var Vclp := Jaula + '\Vc.dproj';
  EscribeDos(Vclp, '<Project><PropertyGroup><FrameworkType>VCL</FrameworkType><MainSource>Vc.dpr</MainSource></PropertyGroup></Project>'#10);
  EscribeDos(Jaula + '\Vc.dpr', '''
    program Vc;

    uses
      Vcl.Forms;

    begin
    end.

    ''');
  Dime('delphi_build', ['project', Vclp, 'platform', 'Linux64']);
  Check('E63 compilar un proyecto VCL para Linux64 se niega ANTES (la regla de add-platform)', Negada and
    (Sc['code'].Txt = 'DENIED') and Abre(T, SR_RECHAZADO_FMT) and T.Contains('VCL') and not T.Contains('add-searchpath'),
    Format('%s | %s', [Copy(Sc.Txt, 1, 100), Copy(T, 1, 250)]));
  var MV := Jaula + '\mv.txt';
  EscribeDos(MV, 'mv'#10);
  Dime('delphi_move', ['path', MV, 'dest', ECO + '\sub\mv.txt']);
  Check('E64 move rechazado (un FICHERO en el camino): no deja copia en la papelera', Negada and
    Es(T, SR_GUARD_FICHERO_EN_RUTA_FMT) and Existe(MV) and (CopiasDe('mv.txt') = nil),
    Format('%s | %s', [Copy(T, 1, 200), Junta(CopiasDe('mv.txt'))]));
  var AntesC := Length(CopiasDe('Lf.pas'));
  Dime('delphi_edit', ['path', LFU, 'old', 'interface', 'new', 'interface']);
  Check('E65 delphi_edit con old == new: UNCHANGED, sin escribir ni copiar', not Negada and
    Abre(T, SN_EDIT_SIN_CAMBIOS_FMT) and (Crudo(LFU) = LFAntes) and (Length(CopiasDe('Lf.pas')) = AntesC), Copy(T, 1, 200));
  AntesC := Length(CopiasDe('NOTES.md'));
  Dime('delphi_textedit', ['path', Notes, 'old', 'First line.', 'new', 'First line.']);
  Check('E65 ...y su gemela delphi_textedit, igual', not Negada and Abre(T, SN_EDIT_SIN_CAMBIOS_FMT) and
    (Crudo(Notes) = NotesAntes) and (Length(CopiasDe('NOTES.md')) = AntesC), Copy(T, 1, 200));
  // el de delphi_edit desde A15
  Rechazo('E66 textedit con un atline que no es el de la unica ocurrencia: se niega (como delphi_edit)', 'delphi_textedit',
    ['path', Notes, 'old', 'First line.', 'new', 'X', 'atline', 2], 'INVALID_PARAM', SR_EDIT_LINEA_ESTA_ESE_ANCLA_FMT);
  Rechazo('E67 set-sdk en Win64: INVALID_PARAM (decia "Registered for Win64: .")', 'delphi_config',
    ['command', 'set-sdk', 'project', Dproj, 'platform', 'Win64', 'sdk', 'x'], 'INVALID_PARAM', SR_CONFIG_SDK_LOCAL_FMT);
  Rechazo('E69 hover sobre una CARPETA: INVALID_PARAM (decia "no es un fuente ()")', 'delphi_hover',
    ['path', Norepo, 'line', 0, 'character', 0], 'INVALID_PARAM', SR_LSP_IS_FOLDER_FMT);
  Rechazo('E69 ...sobre un .pas que no existe: NOT_FOUND', 'delphi_hover',
    ['path', Jaula + '\nada.pas', 'line', 0, 'character', 0], 'NOT_FOUND', SR_LSP_NO_FILE_FMT);
  Rechazo('E69 ...y references sobre un .txt: INVALID_PARAM (se lo mandaba al motor)', 'delphi_references',
    ['path', ECO, 'line', 0, 'character', 0], 'INVALID_PARAM', SR_LSP_NOT_SOURCE_FMT);
  var PKF := Jaula + '\paqf';
  CreaCarpeta(PKF);
  EscribeDos(PKF + '\a.txt', 'a'#10);
  var Bloq := PKF + '\b.txt';
  EscribeDos(Bloq, 'b'#10);
  var Preso35 := Cogido(Bloq);
  try
    Dime('delphi_package', ['dir', PKF, 'outfile', Jaula + '\paqf.zip']);
  finally
    Preso35.Free;
  end;
  var Tmps := LosQue(Nombres(Jaula), function(const N: string): Boolean
    begin
      Result := N.StartsWith('paqf.zip') and N.EndsWith('.tmp');
    end);
  Check('E70 un paquete que se cae a medias no deja su .tmp', Negada and Es(T, SR_FICHERO_OCUPADO_FMT) and
    (Tmps = nil), Format('%s | %s', [Copy(T, 1, 200), Junta(Tmps)]));
  var TT := Jaula + '\tt';
  Dime('delphi_create', ['kind', 'project-test', 'name', 'Tt', 'dir', TT]);
  var Ttdpr := TT + '\Tt.dpr';
  Check('E71 el proyecto de tests lee su linea de comandos (el filter de delphi_test)', Existe(Ttdpr) and
    Texto(Ttdpr).Contains('TDUnitX.CheckCommandLine;'), Copy(T, 1, 200));
  // E55 mide list/search, que ya niegan la relativa ellas: pasaria sin la puerta. package y upload la resolvian contra la
  // carpeta del proceso ANTES de mirar la jaula: solo las para la pasada de relativas.
  Rechazo('E72 delphi_package con dir relativo: INVALID_PARAM en la puerta', 'delphi_package', ['dir', 'rel\dir'],
    'INVALID_PARAM', SR_GUARD_RUTA_RELATIVA_FMT);
  Rechazo('E72 ...y delphi_upload con path relativo, sin escribir nada', 'delphi_upload',
    ['path', 'subido.txt', 'chunkbase64', 'aG9sYQ=='], 'INVALID_PARAM', SR_GUARD_RUTA_RELATIVA_FMT);
  // (control: con el servidor lanzado fuera de la jaula no puede fallar; mide que la negativa de arriba no escribio nada en
  // ningun sitio)
  Check('E72 ...(control) y el upload no dejo el fichero junto al proceso', not Existe(ExtractFileDir(Exe) + '\subido.txt') and
    not Existe(GetCurrentDir + '\subido.txt'));
  // TPath.IsPathRooted da por completas "\x" y "C:x": se resolvian contra la unidad del PROCESO (fuera: un DENIED enganoso;
  // dentro: donde nadie dijo)
  if Existe(DprojPAN) then
  begin
    Rechazo('E73 add-searchpath con "\lib": INVALID_PARAM, ni relativa ni completa', 'delphi_config',
      ['project', DprojPAN, 'command', 'add-searchpath', 'path', '\lib'], 'INVALID_PARAM', SR_CONFIG_PATH_A_MEDIAS_FMT);
    Rechazo('E73 ...y add-deployfile con "C:x.txt"', 'delphi_config',
      ['project', DprojPAN, 'command', 'add-deployfile', 'platform', 'Win64', 'path', 'C:x.txt'], 'INVALID_PARAM',
      SR_CONFIG_PATH_A_MEDIAS_FMT);
  end;
  Rechazo('E73 ...y una unit suelta con dir "\suelta": INVALID_PARAM', 'delphi_create',
    ['kind', 'unit', 'name', 'USuelta', 'dir', '\suelta'], 'INVALID_PARAM', SR_CREATE_UNIT_NEED_PROJECT);
end;

{ E74 a E93. }
procedure TResultados.MideLosAlias;
begin
  // La papelera se reconocia de dos formas: la puerta de escritura sobre la ruta larga, delphi_delete / delphi_move sobre el
  // texto tal cual
  var E74 := Jaula + '\e74';
  CreaCarpeta(E74);
  EscribeDos(E74 + '\borrame.txt', 'x');
  Dime('delphi_delete', ['path', E74 + '\borrame.txt']);
  // sin este borrado no hay papelera y la NOTA de abajo mentiria ("sin 8.3")
  Check('E74 fixture: el borrado que crea la papelera funciona', not Negada and
    not Existe(E74 + '\borrame.txt'), Copy(T, 1, 200));
  var Pape := E74 + '\' + PAPELERA;
  var Corta_ := Corta(Pape);
  if TDirectory.Exists(Pape) and (Corta_ <> '') and (ExtractFileName(Corta_).ToLower <> PAPELERA) then
  begin
    Rechazo(Format('E74 delete de la papelera por su alias 8.3 (%s): DENIED, la papelera', [ExtractFileName(Corta_)]),
      'delphi_delete', ['path', Corta_], 'DENIED', SR_FILE_PAPELERA_NO_SE_BORRA_FMT);
    Check('E74 ...y la papelera sigue ahi', TDirectory.Exists(Pape), Junta(Nombres(E74)));
  end
  else
    Writeln(Format('NOTA: E74 sin medir: este volumen no da nombres 8.3 (%s)', [Repr(Corta_)]));
  // La jaula comparaba el TEXTO con las raices: con OTROS nombres cortos que los declarados, una carpeta suya salia "fuera"
  // (FormaLarga, 28-sep). Y la raiz misma por su alias tiene que seguir siendo LA RAIZ: si solo casase la contencion, entraria
  // como "dentro" y se podria borrar.
  var JailCorta := Corta(Jaula);
  if (JailCorta <> '') and (JailCorta.ToLower <> Jaula.ToLower) then
  begin
    Rechazo(Format('E75 borrar la RAIZ por su alias 8.3: DENIED, es la raiz (%s)', [Cola(JailCorta, 30)]), 'delphi_delete',
      ['path', JailCorta], 'DENIED', SR_ROOT_ITSELF_FMT);
    Check('E75 ...y la raiz sigue ahi', TDirectory.Exists(Jaula), Jaula);
    var Leible := Jaula + '\UE76.pas';
    EscribeDos(Leible, 'unit UE76; // dentro'#10);
    Dime('delphi_read', ['path', JailCorta + '\UE76.pas']);
    Check('E76 un fichero de dentro por su alias 8.3 se lee', not Negada and T.Contains('dentro'),
      Copy(T, 1, 200));
  end
  else
    Writeln(Format('NOTA: E75/E76 sin medir: la jaula no tiene otro nombre 8.3 (%s)', [Repr(JailCorta)]));
  // E78 un form cuyo designer ya esta en disco: CREATE-027 y NADA creado (el .pas se quedaba y repetir chocaba con "ya
  // existe"; sexta revision)
  if Existe(DprojPAN) then
  begin
    EscribeDos(PAN + '\UFicha.dfm', 'object FormFicha: TFormFicha'#10'end'#10);
    Dime('delphi_create', ['kind', 'form-vcl', 'name', 'UFicha', 'project', DprojPAN]);
    Check('E78 form con su .dfm ya en disco: CREATE-027 y ningun .pas creado', Negada and
      Abre(T, SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT) and T.Contains('UFicha.dfm') and not Existe(PAN + '\UFicha.pas'),
      Copy(T, 1, 200));
  end;
  // E79 SOLO LECTURA (atributo): SYS-029, que no es "otro proceso lo tiene" (EDIT-106 mandaba repetir para siempre) ni SYS-006
  // INTERNAL (upload)
  var RO := Jaula + '\solo_lectura.txt';
  Escribe(RO, 'fijo'#10);
  SoloLectura(RO, True);
  try
    Dime('delphi_textedit', ['path', RO, 'old', 'fijo', 'new', 'otro']);
    Check('E79 editar un fichero de solo lectura: SYS-029 DENIED y nada escrito', Negada and
      Abre(T, SR_SOLO_LECTURA_ATRIBUTO_FMT) and (Texto(RO) = 'fijo'#10), Copy(T, 1, 200));
    Dime('delphi_upload', ['path', RO, 'chunkbase64', DeUtf8(EnBase64('x'#10))]);
    Check('E79 ...y subir encima: SYS-029 DENIED, no SYS-006 INTERNAL', Negada and
      Abre(T, SR_SOLO_LECTURA_ATRIBUTO_FMT) and (Texto(RO) = 'fijo'#10), Copy(T, 1, 200));
  finally
    SoloLectura(RO, False);
  end;
  // E80 borrar una CARPETA que no se puede mover (un fichero abierto dentro): "no he tocado NADA" era mentira, sus units ya
  // habian salido de los proyectos (sexta revision). Ahora vuelven.
  if Existe(DprojPAN) then
  begin
    Dime('delphi_create', ['kind', 'unit', 'name', 'UModulo', 'project', DprojPAN, 'dir', 'mods']);
    var Umod := PAN + '\mods\UModulo.pas';
    var DPRAntes := Crudo(DPRPAN);
    var DprojAntes := Crudo(DprojPAN);
    Check('E80 fixture: la unit de la carpeta esta en el proyecto', Existe(Umod) and DPRAntes.Contains('UModulo'),
      Copy(T, 1, 200));
    var Abierto := TFileStream.Create(Umod, fmOpenRead or fmShareDenyNone);
    try
      Dime('delphi_delete', ['path', PAN + '\mods']);
    finally
      Abierto.Free;
    end;
    // el .dproj tambien vuelve
    Check('E80 borrar una carpeta que no se deja mover: FILE-036 y el proyecto INTACTO', Negada and
      Abre(T, SR_FILE_DELETE_LOCKED_FMT) and Existe(Umod) and (Crudo(DPRPAN) = DPRAntes) and (Crudo(DprojPAN) = DprojAntes),
      Format('%s | lista UModulo: %s', [Copy(T, 1, 200), BoolToStr(Crudo(DPRPAN).Contains('UModulo'), True)]));
  end;
  // E81 LSP-004 cuenta como delphi_read: sin la linea fantasma del salto final
  var Tres := Jaula + '\Tres.pas';
  Escribe(Tres, '''
    unit Tres;
    interface
    end.

    ''');
  Dime('delphi_hover', ['path', Tres, 'line', 3, 'character', 0]);
  Check('E81 LSP-004: "has 3 lines" como delphi_read (decia 4)', Negada and Abre(T, SR_LSP_LINE_RANGE_FMT) and
    T.Contains('has 3 lines'), Copy(T, 1, 200));
  // E81b LSP-005 dice la linea en las DOS cuentas: con la de 0 sola, Hermes leyo "line 1 ... interface" como la linea 1 de
  // delphi_read ("unit Tres;") y gasto cinco sondas (test completo de la 1.21.0)
  Dime('delphi_hover', ['path', Tres, 'line', 1, 'character', 40]);
  Check('E81b LSP-005: la linea en la cuenta de 0 y en la de delphi_read ("line 1 (line 2 in delphi_read)")',
    Negada and Abre(T, SR_LSP_CHAR_RANGE_FMT) and T.Contains('line 1 (line 2 in delphi_read)') and
    T.Contains('"interface"'), Copy(T, 1, 300));
  // E82 una busqueda de CARPETA no se cae entera por un fichero bloqueado
  var Busca := Jaula + '\e82';
  CreaCarpeta(Busca);
  EscribeDos(Busca + '\UUno.pas', 'unit UUno; // aguja'#10);
  var Bloq := Busca + '\UDos.pas';
  EscribeDos(Bloq, 'unit UDos; // aguja'#10);
  // sin compartir
  var Preso36 := Cogido(Bloq);
  try
    Dime('delphi_search', ['root', Busca, 'query', 'aguja']);
  finally
    Preso36.Free;
  end;
  var J := TJson.De(T);
  Check('E82 buscar en una carpeta con un fichero bloqueado: los demas y SEARCH-003', not Negada and
    (J['total'].Num = 1) and Es(J['unreadableNote'].Txt, SN_SEARCH_ILEGIBLES_FMT) and J['unreadableNote'].Trae('UDos.pas'),
    Copy(T, 1, 300));
  // E83 un parametro que no es del comando se DICE: set-output con path= contestaba "puesto en Compiled" (el valor por
  // defecto) ignorando path con un proyecto REAL (grupo $(Base)): con el App.dproj minimo la version de antes contestaba
  // CFG-087 y no el exito callado que se arreglo
  var P83 := IfThen(Existe(DprojPAN), DprojPAN, Dproj);
  var Antes := Crudo(P83);
  T := Rechazo('E83 set-output con path= (el suyo es output): CFG-110', 'delphi_config',
    ['command', 'set-output', 'project', P83, 'path', '.\bin'], 'INVALID_PARAM', SR_CONFIG_NO_ES_DEL_COMANDO_FMT);
  Check('E83 ...nombra lo que toma el comando y el .dproj no se toco', T.Contains('set-output takes output') and
    (Crudo(P83) = Antes), Copy(T, 1, 200));
  Rechazo('E83 view con platform= tampoco se ignora', 'delphi_config',
    ['command', 'view', 'project', Dproj, 'platform', 'Win64'], 'INVALID_PARAM', SR_CONFIG_NO_ES_DEL_COMANDO_FMT);
  // E84 un UNC ajeno se niega por TEXTO: resolverlo (RealPath, el alargado de un ~) abria SMB hacia el host que dijera el
  // agente. Un host de documentacion que no contesta y que nadie ha usado hoy (mc.host_testnet_nuevo: Windows recuerda uno que
  // fallo y no volveria a la red), y "sin tocar la red" se mide en la tabla TCP mientras corre (mc.red_durante): el SMB deja
  // su SYN_SENT a :445 los ~21 s que espera. Era 192.0.2.1 siempre y menos de 3 s
  for var Plantilla in ['\\%s\share\f.txt', '\\%s\share\PROGRA~1\f.txt'] do
  begin
    var Host := HostTestnetNuevo;
    var Unc := Format(Plantilla, [Host]);
    var T0 := Segundos;
    var Red := RedDurante(Host,
      procedure
      begin
        Dime('delphi_read', ['path', Unc]);
      end);
    var Dt := Segundos - T0;
    Check(Format('E84 %s: GUARD-002 en %.1f s, sin tocar la red', [Unc, Dt]), Negada and Abre(T, SR_JAIL_FMT) and
      (Red = nil), Dice([Copy(T, 1, 160), Junta(Red)]));
  end;
  // E85 delete-line lleva old (lo compara con su linea): CHSET-030 lo rechazaba
  var DL := Jaula + '\dl.txt';
  Escribe(DL, '''
    uno
    dos
    tres

    ''');
  var C85 := Lote;
  Apila(C85, 'delete-line', ['path', DL, 'atline', 2, 'old',
    'dos']);
  Check('E85 delete-line con old se apila (CHSET-030 lo rechazaba)', not Negada, Copy(T, 1, 200));
  Ensaya(C85);
  Aplica(C85);
  Check('E85 ...y el commit borra ESA linea y conserva el salto final', not Negada and
    (DeAnsi(Crudo(DL)) = 'uno'#10'tres'#10), Format('%s | %s', [Copy(T, 1, 160), Repr(DeAnsi(Crudo(DL)))]));
  // E86 delete-line pasada del final: la fantasma del salto final contaba
  var C86 := Lote;
  Apila(C86, 'delete-line', ['path', DL, 'atline', 3]);
  Ensaya(C86);
  Check('E86 delete-line atline=3 en un fichero de 2: el preview NO sale limpio', (TJson.De(T)['unresolved'].Num = 1) and
    T.Contains('has 2'), Copy(T, 1, 300));
  // 'discard' no existe
  Suelta(C86);
  Check('E86 ...y el fichero sigue igual', DeAnsi(Crudo(DL)) = 'uno'#10'tres'#10, DeAnsi(Crudo(DL)));
  // E87 todo lo que casa con la mascara esta bloqueado: no es "la mascara no caso"
  var B87 := Jaula + '\e87';
  CreaCarpeta(B87);
  var Solo := B87 + '\solo.md';
  EscribeDos(Solo, 'aguja'#10);
  // sin compartir
  var Preso37 := Cogido(Solo);
  try
    Dime('delphi_search', ['root', B87, 'query', 'aguja', 'pattern', '*.md']);
  finally
    Preso37.Free;
  end;
  J := TJson.De(T);
  Check('E87 todo lo que casa esta bloqueado: SEARCH-003 y SIN SEARCH-002', not J.Trae('maskNote') and
    Es(J['unreadableNote'].Txt, SN_SEARCH_ILEGIBLES_FMT), Copy(T, 1, 300));
  // E88 section con su valor por defecto (el que publica el esquema) no es CFG-110 con un proyecto de verdad: con App.dproj
  // (sin App.dpr) pasaba con un CFG-034 NOT_FOUND, sin llegar a usar el defecto (octava revision)
  Dime('delphi_config', ['command', 'fix-references', 'project', P83, 'section', 'summary']);
  // ("funciona": not fallo - un timeout o un error de protocolo dan res={} y pasaban; revisor de baterias, 18-oct-2026)
  Check('E88 fix-references con section=summary (el defecto): NO es CFG-110 y funciona', not Fallo(T) and
    not Negada and not Abre(T, SR_CONFIG_NO_ES_DEL_COMANDO_FMT), Copy(T, 1, 200));
  Rechazo('E88 ...y con section=platforms si (la regla sigue viva)', 'delphi_config',
    ['command', 'fix-references', 'project', Dproj, 'section', 'platforms'], 'INVALID_PARAM', SR_CONFIG_NO_ES_DEL_COMANDO_FMT);
  if Existe(GRP) then
    Rechazo('E88 view de un .groupproj con section: CFG-110 (se ignoraba)', 'delphi_config',
      ['command', 'view', 'project', GRP, 'section', 'platforms'], 'INVALID_PARAM', SR_CONFIG_NO_ES_DEL_COMANDO_FMT);
  // E89 delphi_create con un parametro que no es de su kind
  Rechazo('E89 delphi_create unit con formname: CREATE-035 (se ignoraba)', 'delphi_create',
    ['kind', 'unit', 'name', 'USinForm', 'dir', Jaula, 'formname', 'FormX'], 'INVALID_PARAM', SR_CREATE_NO_VA_CON_KIND_FMT);
  Check('E89 ...y no se creo nada', not Existe(Jaula + '\USinForm.pas'), '');
  Rechazo('E89 project-console con content: CREATE-035 (CREATED con el esqueleto)', 'delphi_create',
    ['kind', 'project-console', 'name', 'ConX', 'dir', Jaula + '\conx', 'content', 'program ConX; begin end.'],
    'INVALID_PARAM', SR_CREATE_NO_VA_CON_KIND_FMT);
  // E90 delphi_edit / textedit: lo que no es del modo se dice
  Rechazo('E90 delphi_edit code sin insert: EDIT-115', 'delphi_edit',
    ['path', U1252, 'old', 'interface', 'new', 'interface', 'code', 'x'], 'INVALID_PARAM', SR_EDIT_NO_VA_CON_MODO_FMT);
  Rechazo('E90 delphi_textedit eol sin create: EDIT-115', 'delphi_textedit',
    ['path', Notes, 'old', 'First line.', 'new', 'First line!', 'eol', 'lf'], 'INVALID_PARAM', SR_EDIT_NO_VA_CON_MODO_FMT);
  Rechazo('E90 edits con atline: EDIT-115 (se ignoraba en silencio)', 'delphi_textedit',
    ['path', Notes, 'edits', EnJson(Lista([Obj(['old', 'First line.', 'new', 'First line!'])])), 'atline', 3], 'INVALID_PARAM',
    SR_EDIT_NO_VA_CON_MODO_FMT);
  Check('E90 ...NOTES sin tocar', Texto(Notes) = 'First line.'#10'Second line.'#10, Texto(Notes));
  // E91 la forma de la ruta, a la entrada
  Rechazo('E91 un comodin en la ruta: GUARD-024 (acababa INTERNAL)', 'delphi_textedit',
    ['path', Jaula + '\m*.txt', 'create', True, 'content', 'x'], 'INVALID_PARAM', SR_GUARD_COMODIN_FMT);
  Rechazo('E91 un fichero con separador final, leido: GUARD-025 (SYS-006 INTERNAL)', 'delphi_read', ['path', Notes + '\'],
    'INVALID_PARAM', SR_GUARD_BARRA_FINAL_FMT);
  Rechazo('E91 ...y creado: GUARD-025', 'delphi_textedit', ['path', Jaula + '\c7.txt' + '\', 'create', True, 'content', 'x'],
    'INVALID_PARAM', SR_GUARD_BARRA_FINAL_FMT);
  Check('E91 ...sin una carpeta c7.txt', not Existe(Jaula + '\c7.txt'), '');
  // E92 changeset delete de un fichero +R: SYS-029 antes de copiar
  var ROF := Jaula + '\ro92.txt';
  EscribeDos(ROF, 'ro'#10);
  SoloLectura(ROF, True);
  try
    var C92 := Lote;
    Apila(C92, 'delete', ['path', ROF]);
    // el PREVIEW ya lo dice (octava revision: salia limpio y caia el commit)
    Ensaya(C92);
    Check('E92 changeset delete de un fichero +R: el preview dice SYS-029', (TJson.De(T)['unresolved'].Num = 1) and
      Es(T, SR_SOLO_LECTURA_ATRIBUTO_FMT), Copy(T, 1, 300));
    Aplica(C92);
    Check('E92 ...el commit no se hace: sigue ahi y SIN copia en deleted', Negada and Existe(ROF) and
      (Copias(Jaula, 'ro92.txt', CAJON_BORRADOS) = nil), Copy(T, 1, 300));
    Suelta(C92);
  finally
    SoloLectura(ROF, False);
  end;
  // E93 una junction a un antepasado se borra (el enlace, no lo de detras)
  var JA := Jaula + '\e93';
  CreaCarpeta(JA);
  var LNK := JA + '\arriba';
  Ejecuta(['cmd', '/c', 'mklink', '/J', LNK, Jaula]);
  if TDirectory.Exists(LNK) then
  begin
    Dime('delphi_delete', ['path', LNK]);
    Check('E93 borrar una junction a un antepasado: sale, y lo de detras sigue', not Negada and
      not EstaElNombre(LNK) and Existe(Notes), Copy(T, 1, 200));
    for var C in Copias(JA, 'arriba', CAJON_BORRADOS) do
    begin
      // el enlace aparcado, no lo de detras
      QuitaCarpeta(C);
    end;
  end
  else
    Check('E93 fixture: mklink /J crea la junction', False, LNK);
end;

{ E94. }
procedure TResultados.MideElProtocolo;
begin
  // E94 protocolo
  Manda('{"jsonrpc": "2.0", "id": 1.5, "method": "tools/list", "params": {}}');
  Check('E94 id 1.5: -32600 con SYS-031 en JSON (era un 500 sin etiqueta)', (Code = 200) and B.Contains('-32600') and
    Es(B, SR_SYS_ID_NO_VALIDO), Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  Manda('{"jsonrpc": "2.0", "id": null, "method": "tools/list"}');
  Check('E94 id null: SYS-031 (se tomaba por notificacion y no se contestaba)', (Code = 200) and Es(B, SR_SYS_ID_NO_VALIDO),
    Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  Manda('{"jsonrpc": "2.0", "id": 7, "method": null}');
  Check('E94 method null: SYS-032 con el id 7 (buscaba el metodo "null")', Es(B, SR_SYS_METODO_NO_TEXTO) and
    B.Replace(' ', '').Contains('"id":7'), Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  Manda('{"jsonrpc": "2.0", "id": 8, "method": "tools/call", "params": {"name": null}}');
  Check('E94 tools/call con name null: no busca la tool "null"', not B.Contains('Tool not found: null') and
    B.Contains('INVALID_PARAM'), Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  Manda('{"jsonrpc": "2.0", "id": 11, "method": "tools/list"}', '{MUERTA-E94}');
  Check('E94 el 404 de una sesion muerta lleva el id de la peticion', (Code = 404) and B.Replace(' ', '').Contains('"id":11'),
    Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  Pide(Cli.Url, 'text/event-stream', '{MUERTA-E94}');
  Check('E94 el GET del flujo con una sesion muerta es 404 (era 200)', Code = 404, Code.ToString);
  // 5.1 de la 1.18.0: con una sesion VIVA, el GET del flujo es 405 (la especificacion se lo deja al servidor que no ofrece
  // flujo en el GET): un 200 que se cerraba al momento hacia que el SDK de Python lo reabriera cada segundo
  Pide(Cli.Url, 'text/event-stream', Cli.Sesion);
  Check('E94b el GET del flujo con una sesion viva es 405 con su Allow (era 200 y se cerraba)',
    (Cli.Sesion <> '') and (Code = 405) and H.Cabecera('Allow').Contains('POST'), Code.ToString + ' ' + H.Cabeceras);
  Manda('{"jsonrpc": "2.0", "method": "notifications/initialized"}');
  Check('E94 el 202 de una notificacion va SIN cuerpo (llevaba el HTML de Indy)', (Code = 202) and (B = ''),
    Format('%s %s', [Code.ToString, Copy(B, 1, 80)]));
  Dime('delphi_installs', ['zz', 1]);
  Check('E94 SYS-015 de una tool sin parametros: "(none)" (decia "Valid parameters: .")',
    Abre(T, SR_SYS_UNKNOWN_PARAM_FMT) and T.Contains('(none)'), Copy(T, 1, 200));
end;

{ E95 a E112. }
procedure TResultados.MideLasCopias;
begin
  // E95 un commit que borra el mismo fichero DOS veces (delete, create, delete): las dos copias caen en el mismo golpe de
  // reloj, tenian el mismo sello y la segunda no se podia escribir (la puerta 18 lo cazo con to-binary + to-text)
  var DOS := Jaula + '\dos95.txt';
  EscribeDos(DOS, 'v0'#10);
  var C95 := Lote;
  Apila(C95, 'delete', ['path', DOS]);
  Apila(C95, 'create', ['path', DOS, 'content', 'v1'#10]);
  Apila(C95, 'delete', ['path', DOS]);
  Ensaya(C95);
  Aplica(C95);
  var Cop95 := Ordena(Cada(Copias(Jaula, 'dos95.txt', CAJON_BORRADOS), function(C: string): string
    begin
      Result := Texto(C);
    end));
  Check('E95 dos copias del mismo fichero seguidas: las DOS, con nombres distintos', not Negada and
    not Existe(DOS) and Iguales(Cop95, ['v0'#10, 'v1'#10]), Format('%s | %s', [Copy(T, 1, 200), Junta(Cop95)]));
  // E95b lo mismo, DETERMINISTA: E95 solo caia si las dos copias coincidian en el golpe de reloj (4 de 30 contra la version
  // sin arreglo). Se plantan los nombres sellados de los proximos 400 ms en deleted\ y se borra: sin la espera al sello
  // siguiente, la copia chocaba con uno plantado (FILE-020). La ventana se abre DESPUES de plantar (7.5 de la 1.18.0):
  // empezaba al plantar, y 400 ficheros tardan 0,26 s solos y 0,38 con las baterias en paralelo recien arrancado el PC, asi
  // que un rojo de carga costaba un run_all. Ahora se planta para dentro de medio segundo y la llamada espera a que se abra:
  // el guardian mide lo mismo con margen. Plantar tambien puede pasarse de ese margen (2-nov-2026, dentro de un run_all: 3,93
  // s antes de que la llamada empezara, sin que el servidor hubiera hecho nada): eso no ejercita nada ni acusa a nadie, asi
  // que se planta otra vez con mas margen. Y lo mismo si la copia se sella TARDE (4-nov-2026): con la maquina cargada el
  // servidor que espero bien puede sellar pasados los 0,3 s de holgura, y eso tampoco acusa a nadie: otra vez, con su fichero
  // y su papelera. Lo que SI acusa no se repite: un choque (FILE-020) o un sello DENTRO de la ventana los sellos plantados:
  // los proximos 400 ms
  var Ventana95 := 0.4;
  // sellada despues, el intento no dice nada
  var Tarde95 := Ventana95 + 0.3;
  Res := TJson.De('{}');
  T := '';
  var F95 := '';
  var Buenas: TArray<string> := nil;
  var Sello95 := -1.0;
  var PlantadoEn := -1.0;
  // segundos: la ventana se abre aqui, despues de plantar
  var Todos1: TArray<Double> := [0.5, 4, 16];
  for var Intento := 0 to High(Todos1) do
  begin
    var Abre95 := Todos1[Intento];
    var D95 := Jaula + '\e95b\' + IntToStr(Intento);
    CreaCarpeta(D95);
    F95 := D95 + '\dos95.txt';
    EscribeDos(F95, 'v0'#10);
    var Ahora := Now;
    var Caj95 := D95 + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Ahora) + '\' +
      CAJON_BORRADOS;
    CreaCarpeta(Caj95);
    var Inicio95 := IncMilliSecond(Ahora, Round(Abre95 * 1000));
    for var Ms := 0 to Trunc(Ventana95 * 1000) - 1 do
    begin
      var Sello := FormatDateTime('hhnnsszzz', IncMilliSecond(Inicio95, Ms));
      EscribeDos(Caj95 + '\' + 'dos95.txt-' + Sello, 'plantado'#10);
    end;
    var Espera95 := (Inicio95 - Now) * 86400;
    if Espera95 > 0 then
    begin
      // nunca un milisegundo antes de abrirse
      Sleep(Round((Espera95 + 0.01) * 1000));
    end;
    // tras abrirse la ventana
    PlantadoEn := (Now - Inicio95) * 86400;
    if PlantadoEn >= 0.35 then
    begin
      Writeln(Format('NOTA: E95b: plantar tardo mas que los %.1f s de margen (%.2f s tarde): otra vez', [Abre95, PlantadoEn]));
      Continue;
    end;
    Dime('delphi_delete', ['path', F95]);
    Buenas := LosQue(Copias(D95, 'dos95.txt', CAJON_BORRADOS), function(const C: string): Boolean
    begin
      Result := (Texto(C) = 'v0'#10);
    end);
    // la llamada EMPEZO dentro de la ventana y su copia se sello al final de ella: solo pudo esperar (una llamada tardia
    // pasaba sin ejercitar nada)
    Sello95 := -1.0;
    if Length(Buenas) = 1 then
    begin
      var S95 := Cola(Buenas[0], 9);
      Sello95 := (EncodeTime(StrToInt(Copy(S95, 1, 2)), StrToInt(Copy(S95, 3, 2)), StrToInt(Copy(S95, 5, 2)), StrToInt(Copy(S95, 7, 3))) -
        Frac(Inicio95)) * 86400;
    end;
    if Sello95 <= Tarde95 then
      Break;
    Writeln(Format('NOTA: E95b: la copia se sello %.3f s despues de abrirse la ventana (holgura %.1f): otra vez',
      [Sello95, Tarde95]));
  end;
  Check(Format('E95b fixture: la llamada empieza dentro de la ventana (%.2f s de %.2f)', [PlantadoEn, Ventana95], TFormatSettings.Invariant),
    (0 <= PlantadoEn) and (PlantadoEn < 0.35), FormatFloat('0.000', PlantadoEn));
  Check(Format('E95b ...y su copia se sella al acabar la ventana (%.3f s): espero', [Sello95], TFormatSettings.Invariant),
    (Ventana95 - 0.001 <= Sello95) and (Sello95 <= Tarde95), FormatFloat('0.000', Sello95));
  Check('E95b con los sellos de los proximos 400 ms ocupados, el borrado espera al siguiente libre',
    not Negada and not Existe(F95) and (Length(Buenas) = 1),
    Format('%s | %s', [Copy(T, 1, 200), Junta(Buenas)]));
  // E96 delphi_delete de un fichero +R: SYS-029 (lo borraba; el changeset ya lo decia)
  var D96 := Jaula + '\e96';
  CreaCarpeta(D96);
  var Ro96 := D96 + '\ro96.txt';
  EscribeDos(Ro96, 'ro'#10);
  SoloLectura(Ro96, True);
  try
    T := Rechazo('E96 delphi_delete de un fichero +R: SYS-029 (lo borraba)', 'delphi_delete', ['path', Ro96], 'DENIED',
      SR_SOLO_LECTURA_ATRIBUTO_FMT);
    Check('E96 ...sigue ahi y no queda papelera', Existe(Ro96) and not Existe(D96 + '\' + PAPELERA),
      Junta(Nombres(D96)));
  finally
    SoloLectura(Ro96, False);
  end;
  // E97 una carpeta que no se deja mover no deja su cajon del dia vacio
  var D97 := Jaula + '\e97';
  CreaCarpeta(D97 + '\dentro');
  var F97 := D97 + '\dentro\f.txt';
  EscribeDos(F97, 'x'#10);
  var Abierto := TFileStream.Create(F97, fmOpenRead or fmShareDenyNone);
  try
    Dime('delphi_delete', ['path', D97 + '\dentro']);
  finally
    Abierto.Free;
  end;
  Check('E97 una carpeta que no se deja mover: fallo, sigue ahi y SIN papelera vacia a su lado', Negada and
    Es(T, SR_FILE_DELETE_LOCKED_FMT) and Existe(F97) and not Existe(D97 + '\' + PAPELERA),
    Format('%s | %s', [Copy(T, 1, 200), Junta(Nombres(D97))]));
  // E98 una tanda con un BLOQUE que no cambia nada: UNCHANGED (EDIT-114)
  var D98 := Jaula + '\e98';
  CreaCarpeta(D98);
  var B98 := D98 + '\Bloque.pas';
  EscribeDos(B98, '''
    unit Bloque;
    interface
    implementation
    end.

    ''');
  Dime('delphi_edit', ['path', B98, 'edits',
    EnJson(Lista([Obj(['old', 'interface'#10'implementation', 'new', 'interface'#10'implementation'])]))]);
  Check('E98 una tanda cuyo bloque no cambia nada: EDIT-114 y sin papelera', not Negada and
    Abre(T, SN_PATCH_EDITS_SIN_CAMBIOS_FMT) and not Existe(D98 + '\' + PAPELERA), Copy(T, 1, 200));
  // E99 delphi_package sobre un .zip +R: SYS-029 (decia "reintenta en unos segundos")
  var D99 := Jaula + '\e99';
  CreaCarpeta(D99 + '\src');
  EscribeDos(D99 + '\src\a.txt', 'a'#10);
  var Z99 := D99 + '\out.zip';
  EscribeCrudo(Z99, 'PK'#5#6 + StringOfChar(#0, 18));
  SoloLectura(Z99, True);
  try
    Rechazo('E99 delphi_package sobre un .zip +R: SYS-029', 'delphi_package', ['dir', D99 + '\src', 'outfile', Z99], 'DENIED',
      SR_SOLO_LECTURA_ATRIBUTO_FMT);
  finally
    SoloLectura(Z99, False);
  end;
  // E100 buscar en un fichero de CR sueltos: las lineas como delphi_read
  var D100 := Jaula + '\e100';
  CreaCarpeta(D100);
  EscribeCrudo(D100 + '\cr.txt', 'uno'#13'dos'#13'aguja'#13);
  Dime('delphi_search', ['root', D100, 'query', 'aguja', 'pattern', '*.txt']);
  var LasLineas := Cada(Aciertos(TJson.De(T)), function(const H: TJson): string
    begin
      Result := H['line'].Txt;
    end);
  Check('E100 buscar en un fichero de CR sueltos: linea 3 (el CR suelto es salto)', Iguales(LasLineas, [IntToStr(3)]),
    Format('%s | %s', [Junta(LasLineas), Copy(T, 1, 200)]));
  // E101 //?/ con barras normales es un prefijo de dispositivo como \\?\
  Rechazo('E101 //?/ con barras normales: GUARD-022', 'delphi_read', ['path', '//?/' + Notes.Replace('\', '/')],
    'INVALID_PARAM', SR_GUARD_PREFIJO_DISPOSITIVO_FMT);
  // E102 el salto DOMINANTE en un bloque: en un fichero LF con un CRLF lo nuevo va en LF (el bloque unia con CRLF si habia
  // alguno; una edicion de linea, con LF). Desde la 1.18.2 la linea que no toca conserva su CRLF: antes salia todo en LF (el
  // compositor de todos, test_eol_mixto_1182)
  var D102 := Jaula + '\e102';
  CreaCarpeta(D102);
  var MX := D102 + '\mx.txt';
  EscribeCrudo(MX, 'uno'#10'dos'#13#10'tres'#10'cuatro'#10'cinco'#10);
  Dime('delphi_textedit', ['path', MX, 'edits',
    EnJson(Lista([Obj(['old', 'tres'#10'cuatro', 'new', 'TRES'#10'CUATRO'])]))]);
  var B102 := Crudo(MX);
  Check('E102 un bloque en un fichero LF con un CRLF: lo nuevo en LF y la CRLF que no toca, intacta',
    not Negada and (B102 = 'uno'#10'dos'#13#10'TRES'#10'CUATRO'#10'cinco'#10),
    Format('%s | %s', [Copy(T, 1, 160), Repr(B102)]));
  // E103 un clientInfo que no es un objeto no rompe el initialize
  Manda('{"jsonrpc": "2.0", "id": 21, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": 5}}', '{NUEVA-E103}');
  Check('E103 initialize con clientInfo=5: sesion nueva (era -32603 "Invalid class typecast")', (Code = 200) and
    B.Contains('"result"') and not B.Contains('-32603') and (H.Cabecera('Mcp-Session-Id') <> ''),
    Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  // E104 mover una junction: se mueve el ENLACE, sin copia de lo de detras (la copia de seguridad copiaba el arbol al que
  // apunta; a un antepasado fallaba)
  var D104 := Jaula + '\e104';
  CreaCarpeta(D104);
  var L104 := D104 + '\arriba';
  Ejecuta(['cmd', '/c', 'mklink', '/J', L104, Jaula]);
  if TDirectory.Exists(L104) then
  begin
    var L104b := D104 + '\arriba2';
    Dime('delphi_move', ['path', L104, 'dest', L104b]);
    var EsEnlace_ := EstaElNombre(L104b) and EsEnlace(L104b);
    Check('E104 mover una junction a un antepasado: se mueve el enlace y no hay copia', not Negada and
      not EstaElNombre(L104) and EsEnlace_ and Existe(Notes) and (Copias(D104, 'arriba', CAJON_BORRADOS) = nil),
      Copy(T, 1, 200));
    if EstaElNombre(L104b) then
    begin
      // el enlace, no lo de detras
      QuitaCarpeta(L104b);
    end;
  end
  else
    Check('E104 fixture: mklink /J crea la junction', False, L104);
  // E105 styles delete con child: se borraba el estilo ENTERO. Desde la 1.32.0 (C9) delete con child quita ESA parte; una que
  // no esta se niega por su nombre y el estilo queda (test_styles_partes_132)
  var Ant105 := Crudo(Estilo);
  Rechazo('E105 styles delete con child que no esta: STYLE-037 (borraba el estilo entero)', 'delphi_styles',
    ['command', 'delete', 'path', Estilo, 'style', 'boton', 'child', 'x'], 'NOT_FOUND', SR_STYLE_NO_TIENE_UNA_PARTE_FMT);
  Check('E105 ...el .style sin tocar', Crudo(Estilo) = Ant105, '');
  // E106 git commit con path: commiteaba TODO el indice
  Rechazo('E106 git commit con path: GIT-038 (commiteaba todo el indice)', 'delphi_git',
    ['command', 'commit', 'repo', Norepo, 'message', 'x', 'path', Notes], 'INVALID_PARAM', SR_GIT_NO_VA_CON_COMANDO_FMT);
  // E107 changeset: lo que no va con el comando (CHSET-031) y lo que no va con el kind, diciendo lo que el kind toma
  // (CHSET-030)
  var C107 := Lote;
  Rechazo('E107 changeset commit con kind: CHSET-031 (se ignoraba)', 'delphi_changeset',
    ['command', 'commit', 'id', C107, 'kind', 'edit'], 'INVALID_PARAM', SR_CHANGESET_NO_VA_CON_COMANDO_FMT);
  T := Rechazo('E107 stage create con old: CHSET-030', 'delphi_changeset',
    ['command', 'stage', 'id', C107, 'kind', 'create', 'path', Jaula + '\n107.txt', 'content', 'x', 'old', 'y'],
    'INVALID_PARAM', SR_CHANGESET_NO_ES_DE_KIND_FMT);
  Check('E107 ...y dice lo que toma create (path content)', T.Contains('path content'), Copy(T, 1, 200));
  Suelta(C107);
  // E108 un nombre de mas de 255 caracteres: SYS-009 INTERNAL al escribir
  Rechazo('E108 un nombre de 300 caracteres: GUARD-026', 'delphi_textedit',
    ['path', Jaula + '\' + StringOfChar('n', 300) + '.txt', 'create', True, 'content', 'x'], 'INVALID_PARAM',
    SR_GUARD_NOMBRE_LARGO_FMT);
  // E109 GUARD-010 de "...": sugeria 'Did you mean ""?'
  T := Rechazo('E109 una carpeta "...": GUARD-010', 'delphi_read', ['path', Jaula + '\...\x.txt'], 'INVALID_PARAM',
    SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT);
  Check('E109 ...sin sugerir un nombre vacio', not T.Contains(Format(SF_GUARD_QUIZAS_FMT, [''])), Copy(T, 1, 200));
  // E110 un kind que no existe lo dice antes que la regla de parametros
  Rechazo('E110 kind=project-foo con content: CREATE-011 (CREATE-035 decia lo que toma)', 'delphi_create',
    ['kind', 'project-foo', 'name', 'Foo', 'dir', Jaula + '\foo', 'content', 'x'], 'INVALID_PARAM', SR_CREATE_PROJECT_KIND);
  Rechazo('E110 ...kind=frame-foo: CREATE-021', 'delphi_create',
    ['kind', 'frame-foo', 'name', 'Foo', 'dir', Jaula + '\foo', 'content', 'x'], 'INVALID_PARAM', SR_CREATE_KIND_DEBE_SER_FORM);
  Rechazo('E110 ...y kind=widget: CREATE-034', 'delphi_create',
    ['kind', 'widget', 'name', 'Foo', 'dir', Jaula + '\foo', 'content', 'x'], 'INVALID_PARAM', SR_CREATE_KIND_DEBE_SER_ALL_FMT);
  // E111 delete-line compara old con la regla del motor (sin la sangria en Pascal)
  var D111 := Jaula + '\e111';
  CreaCarpeta(D111);
  var P111 := D111 + '\Dl.pas';
  Escribe(P111, '''
    unit Dl;
    interface
      const X = 1;
    implementation
    end.

    ''');
  var C111 := Lote;
  Apila(C111, 'delete-line', ['path', P111, 'atline', 3, 'old', 'const X = 1;']);
  Ensaya(C111);
  Check('E111 delete-line con old sin la sangria (Pascal): el preview sale limpio', TJson.De(T)['unresolved'].Num = 0,
    Copy(T, 1, 300));
  Aplica(C111);
  Check('E111 ...y el commit borra esa linea', not Negada and (DeAnsi(Crudo(P111)) = '''
    unit Dl;
    interface
    implementation
    end.

    '''), Format('%s | %s', [Copy(T, 1, 160), Repr(DeAnsi(Crudo(P111)))]));
  // E112 el preview ve el ancla como el motor: dos lineas que casan (con y sin sangria) salian limpias en el preview y el
  // commit hacia ROLLBACK EDIT-077
  var P112 := D111 + '\Pr.pas';
  Escribe(P112, '''
    program Pr;
    begin
    Writeln(1);
      Writeln(1);
    end.

    ''');
  var C112 := Lote;
  Apila(C112, 'edit', ['path', P112, 'old', 'Writeln(1);', 'new', 'Writeln(2);']);
  Ensaya(C112);
  Check('E112 un ancla que el motor ve dos veces: el preview no sale limpio', TJson.De(T)['unresolved'].Num = 1,
    Copy(T, 1, 300));
  Suelta(C112);
end;

{ E113 a E117. }
procedure TResultados.MideHttpYStdio;
begin
  // E113 /files: el nombre con tilde en filename*, y la ruta TAL CUAL a las reglas
  var ACC := Jaula + '\canción.txt';
  EscribeDos(ACC, 'x'#10);
  Baja(ACC);
  var Cd := H.Cabecera('Content-Disposition');
  Check('E113 /files de un nombre con tilde: filename* en UTF-8 (llegaba "canci?n")', (Code = 200) and
    Cd.Contains('filename*=UTF-8''''canci%C3%B3n.txt'), Format('%s %s', [Code.ToString, Cd]));
  Baja(Notes + ' ');
  Check('E113 /files con un espacio al final: 400 GUARD-010 (servia el fichero sin el espacio)', (Code = 400) and
    Es(DeUtf8(B), SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT), Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  // E114 protocolo: UNA regla para lo que no se contesta, y lo mal formado es -32600
  Manda('{}');
  Check('E114 {}: -32600 (no recibia nada)', B.Contains('-32600'), Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  Manda('[]');
  Check('E114 []: -32600 (era un 202)', (Code = 200) and B.Contains('-32600'),
    Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  Manda('[{"jsonrpc": "2.0", "id": 31, "method": "tools/list"}]');
  Check('E114 un lote con peticiones: -32600 (era -32700 "no es JSON")', B.Contains('-32600') and not B.Contains('-32700'),
    Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  Manda('{"jsonrpc": "2.0", "id": 32, "result": {}}');
  Check('E114 una respuesta del cliente por HTTP: 202 sin cuerpo', (Code = 202) and (B = ''),
    Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  Manda('[{"jsonrpc": "2.0", "method": "notifications/x"}]');
  Check('E114 un lote solo de notificaciones: 202', (Code = 202) and (B = ''),
    Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  // E172 (1.7.2) lo mal formado SIN id tambien se contesta: {"method":5} sin id no es una notificacion (JSON-RPC pide -32600
  // con id null); se callaba
  Manda('{"jsonrpc": "2.0", "method": 5}');
  Check('E172 {"method":5} sin id: -32600 con id null y SYS-032 (era un 202 mudo)', (Code = 200) and B.Contains('-32600') and
    Es(B, SR_SYS_METODO_NO_TEXTO) and B.Replace(' ', '').Contains('"id":null'),
    Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  Manda('{"jsonrpc": "2.0", "id": 7, "method": "notifications/initialized"}');
  Check('E172 notifications/initialized como PETICION: lleva result {} (contestaba sin result)', (Code = 200) and
    MismoJson(TJson.De(B)['result'], TJson.De('{}')), Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  var Std := Arranca(['DELPHI_MCP_ROOTS='], 120, '', '', 'e114');
  Std.Di('{"jsonrpc": "2.0", "id": 33, "result": {}}');
  Std.Di('{"jsonrpc": "2.0", "id": 34, "method": "tools/list"}');
  var Vistos := Std.HastaLa(34, 60);
  Check('E114 ...y por stdio la misma regla: sin respuesta (contestaba SYS-032)', MatchStr('34', Vistos) and
    not MatchStr('33', Vistos), Junta(Vistos));
  Cierra(TCliente(Std));
  Srv := Cli;
  // E115 una sesion muerta: un initialize que falla no la devuelve en la cabecera, y el GET sin flujo tambien es 404
  Manda('{"jsonrpc": "2.0", "id": 1.5, "method": "initialize", "params": {}}', '{MUERTA-E115}');
  Check('E115 un initialize que falla con una sesion muerta: no la devuelve en la cabecera', B.Contains('-32600') and
    (H.Cabecera('Mcp-Session-Id') <> '{MUERTA-E115}'),
    Format('%s %s %s', [Code.ToString, H.Cabecera('Mcp-Session-Id'), Copy(B, 1, 160)]));
  Pide(Cli.Url, 'application/json', '{MUERTA-E115}');
  Check('E115 el GET sin event-stream con una sesion muerta es 404 (era 200 sin puerta)', Code = 404, Code.ToString);
  // E116 un recurso que no existe es -32002, el codigo de MCP (era -32602)
  Manda('{"jsonrpc": "2.0", "id": 41, "method": "resources/read", "params": {"uri": "nope://x"}}');
  Check('E116 resources/read de un recurso que no existe: -32002', B.Contains('-32002'),
    Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  // E117 los enteros se publican como integer (el binder solo acepta enteros)
  var Props := EsquemaDe('delphi_read');
  Check('E117 delphi_read fromline es "integer" en el esquema (decia "number")', Props['fromline']['type'].Txt = 'integer',
    Props['fromline'].Txt);
end;

{ E118 a E125. }
procedure TResultados.MideLoQueNoSeDeshace;
begin
  // E118 un .dproj en LF sigue en LF tras delphi_config (quedaba mezclado)
  var D118 := Jaula + '\e118';
  CreaCarpeta(D118 + '\lib');
  var Lf118 := D118 + '\Lf.dproj';
  Escribe(Lf118, '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <MainSource>Lf.dpr</MainSource>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Base)'!=''">
            <DCC_Namespace>System</DCC_Namespace>
        </PropertyGroup>
    </Project>

    ''');
  Dime('delphi_config', ['command', 'add-searchpath', 'project', Lf118, 'path', 'lib']);
  var B118 := Crudo(Lf118);
  Check('E118 add-searchpath en un .dproj en LF: sigue en LF', not Negada and
    B118.Contains('DCC_UnitSearchPath') and not B118.Contains(#13#10),
    Format('%s | %s', [Copy(T, 1, 160), Copy(B118, 1, 300)]));
  // E119 un borrado que falla no deja copias en deleted\ (nacio cuando el borrado de una unit se llevaba su form y deshacia
  // los dos; desde V19 el par no va solo)
  var D119 := Jaula + '\e119';
  CreaCarpeta(D119);
  var P119 := D119 + '\UFo.pas';
  var F119 := D119 + '\UFo.dfm';
  EscribeDos(P119, '''
    unit UFo;
    interface
    implementation
    {$R *.dfm}
    end.

    ''');
  EscribeDos(F119, 'object Fo: TFo'#10'end'#10);
  var Ant119 := Crudo(F119);
  // leer si; mover no
  var Preso38 := Cogido(P119, True);
  try
    Dime('delphi_delete', ['path', P119]);
  finally
    Preso38.Free;
  end;
  Check('E119 borrar una unit cuyo .pas no se deja mover: fallo, el form ni se toca y SIN copias', Negada and
    Es(T, SR_FICHERO_OCUPADO_FMT) and Existe(P119) and (Crudo(F119) = Ant119) and (Copias(D119, 'UFo.dfm') = nil) and
    (Copias(D119, 'UFo.pas') = nil) and not Existe(D119 + '\' + PAPELERA),
    Format('%s | %s', [Copy(T, 1, 250), Junta(Nombres(D119))]));
  // E121 lo que genera project-test, en ingles
  var D121 := Jaula + '\e121';
  Dime('delphi_create', ['kind', 'project-test', 'name', 'PruebasX', 'dir', D121]);
  var Gen: string := '';
  for var Ruta4 in Debajo(D121) do
  begin
    if ExtractFileName(Ruta4).ToLower.EndsWith('.pas') or ExtractFileName(Ruta4).ToLower.EndsWith('.dpr') then
      Gen := Gen + TextoUtf8(Ruta4);
  end;
  Check('E121 project-test genera en ingles (Skeleton; ni Esqueleto ni "filtro")', not Negada and
    Gen.Contains('Skeleton') and not Gen.Contains('Esqueleto') and not Gen.Contains('filtro'), Copy(T, 1, 200));
  // E122 delphi_package no mete la papelera en el zip
  var D122 := Jaula + '\e122';
  var Src122 := D122 + '\src';
  CreaCarpeta(Src122 + '\' + PAPELERA + '\' + Hoy);
  EscribeDos(Src122 + '\a.txt', 'a'#10);
  EscribeDos(Src122 + '\' + PAPELERA + '\' + Hoy +
    '\a.txt', 'antes'#10);
  var Z122 := D122 + '\p.zip';
  Dime('delphi_package', ['dir', Src122, 'outfile', Z122]);
  var LosNombres: TArray<string>;
  if Existe(Z122) then
    LosNombres := NombresDelZip(Z122)
  else
    LosNombres := nil;
  Check('E122 delphi_package: a.txt dentro y la papelera fuera', not Negada and
    Alguno(LosNombres, function(const N: string): Boolean
    begin
      Result := N.EndsWith('a.txt');
    end) and not Alguno(LosNombres, function(const N: string): Boolean
    begin
      Result := N.Contains(PAPELERA);
    end), Format('%s | %s', [Copy(T, 1, 160), Junta(LosNombres)]));
  // E123 mover una unit con su form: el par va por un comodin (desde V19 el .pas no se lleva su form solo) y todo o nada: si
  // el .dfm no se deja mover, NADA movido. Era MOVE-017, el del par automatico
  var D123 := Jaula + '\e123';
  CreaCarpeta(D123);
  var P123 := D123 + '\UMv.pas';
  var F123 := D123 + '\UMv.dfm';
  EscribeDos(P123, '''
    unit UMv;
    interface
    implementation
    {$R *.dfm}
    end.

    ''');
  EscribeDos(F123, 'object Mv: TMv'#10'end'#10);
  // leer si; mover no
  var Preso39 := Cogido(F123, True);
  try
    Dime('delphi_move', ['path', D123 + '\UMv.*', 'dest', D123 + '\sub']);
  finally
    Preso39.Free;
  end;
  Check('E123 mover UMv.* con el .dfm que no se deja: SYS-027 que lo nombra y NADA movido (ni la carpeta sub)',
    Negada and Abre(T, SR_FICHERO_OCUPADO_FMT) and T.Contains('UMv.dfm') and Existe(P123) and Existe(F123) and
    not Existe(D123 + '\sub'), Format('%s | %s', [Copy(T, 1, 250), Junta(Nombres(D123))]));
  Check('E123 ...y sin copia de seguridad en la papelera', Copias(D123) = nil, Junta(Copias(D123)));
  // E124 el DESTINO de un move con separador final: GUARD-025 (creaba la carpeta)
  var D124 := Jaula + '\e124';
  CreaCarpeta(D124);
  var G124 := D124 + '\g.txt';
  EscribeDos(G124, 'g'#10);
  Rechazo('E124 move a "h.txt\": GUARD-025', 'delphi_move', ['path', G124, 'dest', D124 + '\h.txt' + '\'], 'INVALID_PARAM',
    SR_GUARD_BARRA_FINAL_FMT);
  Check('E124 ...sin carpeta h.txt, el origen sigue y sin copia', not Existe(D124 + '\h.txt') and Existe(G124) and
    (Copias(D124) = nil), Junta(Nombres(D124)));
  // E125 un changeset que crea "n.txt\" se para al apilar (solo lo paraba el preview)
  var C125 := Lote;
  Rechazo('E125 stage create de "n.txt\": GUARD-025 al apilar', 'delphi_changeset',
    ['command', 'stage', 'id', C125, 'kind', 'create', 'path', D124 + '\n.txt' + '\', 'content', 'x'], 'INVALID_PARAM',
    SR_GUARD_BARRA_FINAL_FMT);
  Suelta(C125);
end;

{ E128 a E142. }
procedure TResultados.MideLaNovena;
begin
  // novena revision E128 REGRESION de la octava: una edicion de UNA linea con un new de VARIAS en un fichero CRLF metia sus
  // saltos en LF (el motor unia con el salto del fichero y los de dentro de la linea editada se quedaban). Ninguna bateria
  // miraba los bytes tras un new multilinea; lo cazo EDIT-082 en vivo
  var D128 := Jaula + '\e128';
  CreaCarpeta(D128);
  var P128 := D128 + '\Multi.pas';
  EscribeCrudo(P128, 'unit Multi;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  Dime('delphi_edit', ['path', P128, 'old', 'implementation', 'new', '''
    implementation

    const
      X = 1;
    ''']);
  var B128 := Crudo(P128);
  Check('E128 un new de varias lineas en un fichero CRLF: todo CRLF (quedaba mezclado)', not Negada and
    (B128 = 'unit Multi;'#13#10'interface'#13#10'implementation'#13#10#13#10'const'#13#10'  X = 1;'#13#10'end.'#13#10),
    Format('%s | %s', [Copy(T, 1, 160), Repr(B128)]));
  // E129 registrar una unit en un .dproj en LF lo deja en LF (add-unit y delphi_create con project metian su DCCReference en
  // CRLF)
  D129 := Jaula + '\e129';
  Dime('delphi_create', ['kind', 'project-console', 'name', 'Lf129', 'dir', D129]);
  Dproj129 := D129 + '\Lf129.dproj';
  if Existe(Dproj129) then
  begin
    for var F in [Dproj129, D129 + '\Lf129.dpr'] do
    begin
      // ANTES de abrir para escribir (lo truncaba)
      var Datos := Crudo(F);
      EscribeCrudo(F, Datos.Replace(#13#10, #10));
    end;
    Dime('delphi_create', ['kind', 'unit', 'name', 'UEnLf', 'project', Dproj129]);
    var B129 := Crudo(Dproj129);
    Check('E129 delphi_create unit con project en un .dproj LF: sigue en LF', not Negada and
      B129.Contains('UEnLf') and not B129.Contains(#13#10), Copy(T, 1, 200));
    Escribe(D129 + '\UOtra.pas', '''
      unit UOtra;
      interface
      implementation
      end.

      ''');
    Dime('delphi_config', ['command', 'add-unit', 'project', Dproj129, 'path', D129 + '\UOtra.pas']);
    B129 := Crudo(Dproj129);
    Check('E129 ...y add-unit tambien', not Negada and B129.Contains('UOtra') and not B129.Contains(#13#10),
      Copy(T, 1, 200));
  end
  else
    Check('E129 fixture: el proyecto se crea', False, Copy(T, 1, 200));
  // E130 renombrar una unit cuyos usuarios estan en CR sueltos: nacio cuando el rename reescribia sus referencias (troceaba
  // solo por LF: MOVED y el build caia). Desde V19 nada se reescribe: UUno queda byte a byte y la nota nombra el proyecto que
  // la lista
  var D130 := Jaula + '\e130';
  Dime('delphi_create', ['kind', 'project-console', 'name', 'Cr130', 'dir', D130]);
  var Dproj130 := D130 + '\Cr130.dproj';
  EscribeCrudo(D130 + '\UDos.pas', 'unit UDos;'#13'interface'#13'procedure P;'#13'implementation'#13'procedure ' +
      'P;'#13'begin'#13'end;'#13'end.'#13);
  var Uuno := D130 + '\UUno.pas';
  EscribeCrudo(Uuno, 'unit UUno;'#13'interface'#13'uses UDos;'#13'implementation'#13'procedure Q;'#13'begin'#13'  ' +
      'UDos.P;'#13'end;'#13'end.'#13);
  for var U in ['UDos.pas', 'UUno.pas'] do
  begin
    Llama('delphi_config', ['command', 'add-unit', 'project', Dproj130, 'path', D130 + '\' + U]);
  end;
  var Antes130 := Crudo(Uuno);
  Dime('delphi_move', ['path', D130 + '\UDos.pas', 'dest', D130 + '\UTres.pas']);
  var B130 := Crudo(Uuno);
  Check('E130 renombrar UDos con usuarios en CR sueltos: UUno byte a byte y la nota nombra el .dpr',
    not Negada and (B130 = Antes130) and Es(T, SN_REFERENCIAS_CRUZAN_FMT) and T.Contains('Cr130.dpr ('),
    Format('%s | %s', [Cola(T, 400), Repr(B130)]));
  // E131 un proyecto que otro proceso tiene abierto NO es "ninguno la lista": la unit suelta (.dpr bloqueado) y la carpeta
  // (.dproj bloqueado). Nacio cuando borrar re-apuntaba el proyecto (y se negaba, CFG-111); desde V19 el borrado es el del
  // operador y no lo toca, y la nota dice que no lo pudo leer (MOVE-024: V19 lo callaba)
  D131 := Jaula + '\e131';
  Dime('delphi_create', ['kind', 'project-console', 'name', 'Lk131', 'dir', D131]);
  Dpr131 := D131 + '\Lk131.dpr';
  Dproj131 := D131 + '\Lk131.dproj';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UUnaSuelta', 'project', Dproj131]);
  Llama('delphi_create',
    ['kind', 'unit', 'name', 'UEnMods', 'project', Dproj131, 'dir', 'mods']);
  var Ant131 := Crudo(Dpr131);
  // sin compartir
  var Preso40 := Cogido(Dpr131);
  try
    Dime('delphi_delete', ['path', D131 + '\UUnaSuelta.pas']);
  finally
    Preso40.Free;
  end;
  Check('E131 borrar una unit con su .dpr bloqueado: borrada, el .dpr igual y la nota dice que no lo pudo leer',
    not Negada and not Existe(D131 + '\UUnaSuelta.pas') and (Crudo(Dpr131) = Ant131) and
    Es(T, SN_REFERENCIAS_ILEGIBLES_FMT) and T.Contains('Lk131.dpr ('), Cola(T, 500));
  var Preso41 := Cogido(Dproj131);
  try
    Dime('delphi_delete', ['path', D131 + '\mods']);
  finally
    Preso41.Free;
  end;
  Check('E131 ...y una carpeta con el .dproj bloqueado: borrada, la nota con el .dpr que la lista y el .dproj que no leyo',
    not Negada and not Existe(D131 + '\mods') and (Crudo(Dpr131) = Ant131) and
    Es(T, SN_REFERENCIAS_A_LO_BORRADO_FMT) and Es(T, SN_REFERENCIAS_ILEGIBLES_FMT) and T.Contains('Lk131.dproj ('),
    Cola(T, 600));
  // E132 un \\?\UNC\ leido de un .dpr no se resuelve en el disco (21 s de SMB). El host, de mentira: TEST-NET (era
  // 10.255.255.1, una red privada que puede existir; revisor de baterias de la 1.27), uno que nadie ha usado hoy
  // (mc.host_testnet_nuevo: uno recordado falla sin red), y "sin SMB" se mide en la tabla TCP mientras corre (mc.red_durante):
  // era 192.0.2.1 siempre y menos de 5 s
  var H132 := HostTestnetNuevo;
  var D132 := Jaula + '\e132';
  Dime('delphi_create', ['kind', 'project-console', 'name', 'Unc132', 'dir', D132]);
  var Dpr132 := D132 + '\Unc132.dpr';
  var Dproj132 := D132 + '\Unc132.dproj';
  Llama('delphi_create', ['kind', 'unit', 'name', 'ULocal', 'project', Dproj132]);
  var Txt132 := TextoUtf8(Dpr132);
  EscribeDos(Dpr132, StringReplace(Txt132, 'uses', Format('uses'#10'  ULejos in ''\\?\UNC\%s\share\a~1\ULejos.pas'',', [H132]),
    []));
  var T0 := Segundos;
  var Red := RedDurante(H132,
    procedure
    begin
      Dime('delphi_move', ['path', D132 + '\ULocal.pas', 'dest', D132 + '\ULocal2.pas']);
    end);
  var Dt := Segundos - T0;
  Check(Format('E132 mover una unit con un \\?\UNC\ en el .dpr: en %.1f s, sin SMB', [Dt]), not Fallo(T) and
    not Negada and (Red = nil) and TFile.Exists(D132 + '\ULocal2.pas'), Dice([Copy(T, 1, 200), Junta(Red)]));
  // E133 borrar una unit con .dfm Y .fmx por un comodin, con el .fmx que no se deja: todo o nada, ninguno a la papelera (nacio
  // con el par automatico del move: el .dfm se quedaba en el destino)
  var D133 := Jaula + '\e133';
  CreaCarpeta(D133);
  var Filas2: TArray<TArray<string>> := [
    ['.pas', '''
    unit UF;
    interface
    implementation
    {$R *.dfm}
    end.

    '''],
    ['.dfm', 'object F: TF'#10'end'#10],
    ['.fmx', 'object F: TF'#10'end'#10]];
  for var Fila in Filas2 do
  begin
    var Ext := Fila[0];
    var Txt := Fila[1];
    EscribeDos(D133 + '\' + 'UF' + Ext, Txt);
  end;
  var Preso42 := Cogido(D133 + '\UF.fmx', True);
  try
    Dime('delphi_delete', ['path', D133 + '\UF.*']);
  finally
    Preso42.Free;
  end;
  Check('E133 borrar UF.* con el .fmx bloqueado: SYS-027 que lo nombra, los tres en su sitio y sin copias',
    Negada and Abre(T, SR_FICHERO_OCUPADO_FMT) and T.Contains('UF.fmx') and
    Todos(['.pas', '.dfm', '.fmx'], function(const E: string): Boolean
    begin
      Result := Existe(D133 + '\' + 'UF' + E);
    end) and (Copias(D133) = nil), Format('%s | %s', [Copy(T, 1, 250), Junta(Nombres(D133))]));
  // E134 renombrar una unit +R: nacio cuando el rename reescribia la cabecera (se decia ANTES de mover, SYS-029). Desde V19 se
  // renombra como en el sistema, y el +R viaja
  var D134 := Jaula + '\e134';
  CreaCarpeta(D134);
  var P134 := D134 + '\URo.pas';
  EscribeDos(P134, '''
    unit URo;
    interface
    implementation
    end.

    ''');
  var P134b := D134 + '\URo2.pas';
  SoloLectura(P134, True);
  try
    Dime('delphi_move', ['path', P134, 'dest', P134b]);
    Check('E134 renombrar una unit +R: MOVED, y la renombrada sigue +R', Abre(T, SK_MOVE_MOVIDO_FMT) and not Existe(P134) and
      Existe(P134b) and EsSoloLectura(P134b),
      Format('%s | %s', [Copy(T, 1, 200), Junta(Nombres(D134))]));
  finally
    SoloLectura(P134, False);
  end;
  Escribibles([P134b]);
  // E135 un move que falla no deja las carpetas de destino que creo
  var D135 := Jaula + '\e135';
  CreaCarpeta(D135);
  var F135 := D135 + '\lk.txt';
  EscribeDos(F135, 'x'#10);
  var Preso43 := Cogido(F135);
  try
    Dime('delphi_move', ['path', F135, 'dest', D135 + '\n1\n2\n3\lk.txt']);
  finally
    Preso43.Free;
  end;
  Check('E135 un move que falla: sin n1\n2\n3 (quedaban vacias)', Negada and Es(T, SR_FICHERO_OCUPADO_FMT) and
    not Existe(D135 + '\n1'), Junta(Nombres(D135)));
  // E136 un copy=true que falla a mitad no deja la copia a medias
  var D136 := Jaula + '\e136';
  CreaCarpeta(D136 + '\src\z');
  EscribeDos(D136 + '\src\a.txt', 'a'#10);
  var B136 := D136 + '\src\z\bloqueado.txt';
  EscribeDos(B136, 'b'#10);
  var Preso44 := Cogido(B136);
  try
    Dime('delphi_move', ['path', D136 + '\src', 'dest', D136 + '\dst', 'copy', True]);
  finally
    Preso44.Free;
  end;
  Check('E136 copy=true que falla a mitad: sin la copia a medias (el "repite" daba FILE-025)', Negada and
    Es(T, SR_FICHERO_OCUPADO_FMT) and not Existe(D136 + '\dst'), Copy(T, 1, 200));
  // E137 restaurar de la papelera una unit y su form por un comodin, con la copia del form bloqueada: todo o nada, y las
  // copias CONSERVAN su marca de dueno (otro agente podia purgarlas). Era MOVE-017, el del par automatico
  var D137 := Jaula + '\e137';
  CreaCarpeta(D137);
  EscribeDos(D137 + '\UFicha.pas', '''
    unit UFicha;
    interface
    implementation
    {$R *.dfm}
    end.

    ''');
  EscribeDos(D137 + '\UFicha.dfm', 'object Ficha: TFicha'#10'end'#10);
  Llama('delphi_delete', ['path', D137 + '\UFicha.*']);
  var Cp137 := Copias(D137, 'UFicha.pas', CAJON_BORRADOS);
  var Cf137 := Copias(D137, 'UFicha.dfm', CAJON_BORRADOS);
  if (Cp137 <> nil) and (Cf137 <> nil) and Existe(MarcaDe(Cp137[0])) then
  begin
    var Cajon137 := ExtractFileDir(Cp137[0]);
    var Preso45 := Cogido(Cf137[0], True);
    try
      Dime('delphi_move', ['path', Cajon137 + '\UFicha.*', 'dest', D137]);
    finally
      Preso45.Free;
    end;
    Check('E137 restaurar UFicha.* con la copia del form bloqueada: SYS-027, nada restaurado y las copias CON su marca',
      Negada and Abre(T, SR_FICHERO_OCUPADO_FMT) and not Existe(D137 + '\UFicha.pas') and
      Todos(Cp137 + Cf137, function(const C: string): Boolean
    begin
      Result := Existe(C) and Existe(MarcaDe(C));
    end), Copy(T, 1, 250));
  end
  else
    Check('E137 fixture: el borrado de UFicha.* deja las dos copias con su marca', False, Dice([Junta(Cp137), Junta(Cf137)]));
  // E138 la copia de seguridad de un move de carpeta no sigue sus enlaces (una junction a la raiz dentro: MOVE-012 "nombre
  // demasiado largo")
  var D138 := Jaula + '\e138';
  CreaCarpeta(D138 + '\carpeta');
  EscribeDos(D138 + '\carpeta\propio.txt', 'p'#10);
  var L138 := D138 + '\carpeta\alaraiz';
  Ejecuta(['cmd', '/c', 'mklink', '/J', L138, Jaula]);
  if TDirectory.Exists(L138) then
  begin
    Dime('delphi_move', ['path', D138 + '\carpeta', 'dest', D138 + '\carpeta2']);
    // (desde la 1.30 un renombrado no copia nada: la copia, y que no siga el enlace, la lleva la MEZCLA de abajo; informes de
    // Fable)
    Check('E138 mover una carpeta con una junction a la raiz dentro: se mueve con su enlace, sin copia',
      not Negada and EstaElNombre(D138 + '\carpeta2\alaraiz') and
      (Copias(D138, 'carpeta', CAJON_BORRADOS) = nil), Copy(T, 1, 250));
    CreaCarpeta(D138 + '\carpeta3');
    Dime('delphi_move', ['path', D138 + '\carpeta2', 'dest', D138 + '\carpeta3']);
    var Copia138 := Copias(D138, 'carpeta2', CAJON_BORRADOS);
    Check('E138 ...y su mezcla en una carpeta que existe: su copia no sigue el enlace', not Negada and
      EstaElNombre(D138 + '\carpeta3\alaraiz') and (Length(Copia138) = 1) and Existe(Copia138[0] + '\propio.txt') and
      not Existe(Copia138[0] + '\alaraiz'), Copy(T, 1, 250));
    for var Lk in [D138 + '\carpeta3\alaraiz', D138 + '\carpeta2\alaraiz', L138] do
    begin
      if EstaElNombre(Lk) then
      begin
        // el enlace, no lo de detras
        QuitaCarpeta(Lk);
      end;
    end;
  end
  else
    Check('E138 fixture: mklink /J crea la junction', False, L138);
  // E139 occurrence cuenta con la regla del motor (daba EDIT-062 cuando contaba con otra): desde A15 de la 1.23 "  foo;  " ES
  // la ocurrencia 1 de "foo;", los blancos de los dos extremos no cuentan
  var D139 := Jaula + '\e139';
  CreaCarpeta(D139);
  var P139 := D139 + '\Occ.pas';
  EscribeCrudo(P139, 'unit Occ;'#13#10'interface'#13#10'implementation'#13#10'procedure X;'#13#10'begin'#13#10'  foo;  ' +
      ''#13#10'  foo;'#13#10'end;'#13#10'end.'#13#10);
  Dime('delphi_edit', ['path', P139, 'edits',
    EnJson(Lista([Obj(['old', 'foo;', 'new', 'bar;', 'occurrence', 1])]))]);
  var B139 := Crudo(P139);
  Check('E139 occurrence:1 con la regla del motor: edita "  foo;  ", la primera (era EDIT-062)', not Negada and
    B139.Contains('  bar;'#13#10'  foo;'#13#10), Format('%s | %s', [Copy(T, 1, 200), Repr(B139)]));
  // E140 el create de un changeset normaliza el CR suelto como sus gemelos
  var C140 := Lote;
  var P140 := D139 + '\cr140.txt';
  Apila(C140, 'create', ['path', P140, 'content', 'uno'#13'dos'#13]);
  Ensaya(C140);
  Aplica(C140);
  var B140: string;
  if Existe(P140) then
    B140 := Crudo(P140)
  else
    B140 := '';
  Check('E140 changeset create de "uno\rdos\r": CRLF (salia "uno\rdos\r\r\n")', B140 = 'uno'#13#10'dos'#13#10,
    Format('%s | %s', [Copy(T, 1, 160), Repr(B140)]));
  // E141 el preview avisa del +R tambien para un edit (salia limpio y el commit hacia ROLLBACK)
  var P141 := D139 + '\ro141.txt';
  EscribeDos(P141, 'a'#10'b'#10);
  SoloLectura(P141, True);
  try
    var C141 := Lote;
    Apila(C141, 'edit', ['path', P141, 'old', 'a', 'new', 'z']);
    Ensaya(C141);
    Check('E141 preview de un edit sobre un fichero +R: no sale limpio (SYS-029)', (TJson.De(T)['unresolved'].Num = 1) and
      Es(T, SR_SOLO_LECTURA_ATRIBUTO_FMT), Copy(T, 1, 300));
    Suelta(C141);
  finally
    SoloLectura(P141, False);
  end;
  // E142 GROUP-005 dice lo que FALTA: un grupo sin </Project> (decia que le faltaban un <Projects> y un </PropertyGroup> que
  // si tenia)
  if Existe(DprojPAN) then
  begin
    var G142 := D139 + '\Roto.groupproj';
    EscribeDos(G142, '''
      <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
          <ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid>
        </PropertyGroup>
        <ItemGroup>
          <Projects Include="Otro.dproj">
            <Dependencies/>
          </Projects>
        </ItemGroup>

      ''');
    T := Rechazo('E142 un grupo sin </Project>: GROUP-005', 'delphi_config',
      ['command', 'add-project', 'project', G142, 'path', DprojPAN], 'DENIED', SR_GRUPO_FORMA_FMT);
    Check('E142 ...y nombra lo que falta', T.Contains('</Project>') and not T.Contains('</PropertyGroup>'), Copy(T, 1, 250));
  end;
  // E92b la regla del COMMIT: un +R que aparece DESPUES de un preview limpio lo para el commit (SYS-029), sin copia (E92 ya lo
  // para el preview)
  var R92 := D139 + '\ro92b.txt';
  EscribeDos(R92, 'x'#10);
  var C92b := Lote;
  Apila(C92b, 'delete', ['path', R92]);
  Ensaya(C92b);
  var Limpio := (TJson.De(T)['unresolved'].Num = 0);
  SoloLectura(R92, True);
  try
    Aplica(C92b);
    Check('E92b +R tras un preview limpio: el commit lo para con SYS-029, sin copia', Limpio and Negada and
      Es(T, SR_SOLO_LECTURA_ATRIBUTO_FMT) and Existe(R92) and (Copias(D139, 'ro92b.txt') = nil), Copy(T, 1, 300));
  finally
    SoloLectura(R92, False);
  end;
end;

{ E143 a E153. }
procedure TResultados.MideLaDecima;
begin
  // decima revision E143 el commit de un changeset mueve el atline de lo que viene despues solo por lo que cambio POR ENCIMA
  // (movia por el cambio del fichero entero: COMMIT COMPLETE en la linea equivocada; ya en la 1.6.2)
  var D143 := Jaula + '\e143';
  CreaCarpeta(D143);
  var T143 := D143 + '\blancos.txt';
  Escribe(T143, '''
    uno
    dos
    tres
    cuatro

    seis
    siete
    ocho
    nueve

    once
    doce

    ''');
  var C143 := Lote;
  Apila(C143, 'delete-line', ['path', T143, 'atline', 10]);
  Apila(C143, 'delete-line', ['path', T143, 'atline', 5]);
  Ensaya(C143);
  Aplica(C143);
  var B143 := DeAnsi(Crudo(T143));
  Check('E143 borrar las lineas 10 y luego 5: quedan "cuatro" y "nueve" (borraba la 4)', not Negada and (B143 = '''
    uno
    dos
    tres
    cuatro
    seis
    siete
    ocho
    nueve
    once
    doce

    '''), Format('%s | %s', [Copy(T, 1, 160), Repr(B143)]));
  var X143 := D143 + '\dup.txt';
  Escribe(X143, '''
    a
    x = 1
    b
    x = 1
    c
    fin

    ''');
  var C143b := Lote;
  Apila(C143b, 'edit', ['path', X143, 'old', 'fin', 'new', 'fin'#10'mas1'#10'mas2']);
  Apila(C143b, 'edit', ['path', X143, 'old', 'x = 1', 'new', 'x = 2', 'atline', 2]);
  Ensaya(C143b);
  Aplica(C143b);
  var B143b := DeAnsi(Crudo(X143));
  Check('E143 ...un edit que anade lineas DEBAJO no mueve el atline 2 (editaba la 4)', not Negada and (B143b = '''
    a
    x = 2
    b
    x = 1
    c
    fin
    mas1
    mas2

    '''), Format('%s | %s', [Copy(T, 1, 160), Repr(B143b)]));
  // E144 renombrar una unit de un .dproj LF: nacio cuando el rename re-apuntaba el .dproj (el tercer escritor, que lo pasaba a
  // CRLF). Desde V19 no lo toca: byte a byte
  if Existe(Dproj129) and Existe(D129 + '\UOtra.pas') then
  begin
    var Antes144 := Crudo(Dproj129);
    Dime('delphi_move', ['path', D129 + '\UOtra.pas', 'dest', D129 + '\UOtraBis.pas']);
    Check('E144 renombrar una unit de un .dproj LF: el .dproj byte a byte', not Negada and
      (Crudo(Dproj129) = Antes144), Copy(T, 1, 200));
  end;
  // E145 el preview avisa del +R tambien para un delete-line
  var P145 := D143 + '\ro145.txt';
  // la linea 2 EN BLANCO: sin old, delete-line solo borra una (M-4 del revisor de la noche del 10-oct); asi el preview mide
  // solo el +R
  EscribeDos(P145, '''
    a

    b

    ''');
  SoloLectura(P145, True);
  try
    var C145 := Lote;
    Apila(C145, 'delete-line', ['path', P145, 'atline', 2]);
    Ensaya(C145);
    Check('E145 preview de un delete-line sobre un +R: no sale limpio (SYS-029)', (TJson.De(T)['unresolved'].Num = 1) and
      Es(T, SR_SOLO_LECTURA_ATRIBUTO_FMT), Copy(T, 1, 300));
    Suelta(C145);
  finally
    SoloLectura(P145, False);
  end;
  // E146 renombrar una unit con su .dpr bloqueado: nacio cuando el rename lo re-apuntaba (CFG-111 con SYS-027). Desde V19 se
  // renombra, y la nota dice que no pudo leer el .dpr
  Llama('delphi_create', ['kind', 'unit', 'name', 'UOtraSuelta', 'project', Dproj131]);
  var U146 := D131 + '\UOtraSuelta.pas';
  if Existe(U146) then
  begin
    var Preso46 := Cogido(Dpr131);
    try
      Dime('delphi_move', ['path', U146, 'dest', D131 + '\UOtraSuelta2.pas']);
    finally
      Preso46.Free;
    end;
    Check('E146 renombrar una unit con su .dpr bloqueado: MOVED y la nota dice que no pudo leer el .dpr',
      Abre(T, SK_MOVE_MOVIDO_FMT) and Existe(D131 + '\UOtraSuelta2.pas') and Es(T, SN_REFERENCIAS_ILEGIBLES_FMT) and
      T.Contains('Lk131.dpr ('), Cola(T, 500));
  end
  else
    Check('E146 fixture: la unit se crea', False, Junta(Nombres(D131)));
  // E147 un move que falla no quita una junction ROTA del usuario (el deshacer la tomaba por carpeta creada: TDirectory.Exists
  // dice False de ella)
  var D147 := Jaula + '\e147';
  CreaCarpeta(D147);
  var F147 := D147 + '\f.txt';
  EscribeDos(F147, 'f'#10);
  var Rota := D147 + '\rota';
  // (revisor de baterias, 18-oct-2026) el destino que no existe, DENTRO de la jaula: fuera, desde la 2w de la 1.18.2 la puerta
  // sigue el enlace colgante y lo niega antes de crear nada, y el deshacer que esto vigila no se llegaba a ejercitar
  // (SR_JAIL_LINK_FMT en vez del fallo del move)
  Ejecuta(['cmd', '/c', 'mklink', '/J', Rota, Jaula + '\no_existe_147']);
  if EstaElNombre(Rota) then
  begin
    Dime('delphi_move', ['path', F147, 'dest', Rota + '\g.txt']);
    Check('E147 un move a traves de una junction rota falla EN EL MOVE (no en la puerta) y la junction SIGUE (la quitaba)',
      Negada and not Es(T, SR_JAIL_LINK_FMT) and not Es(T, SR_JAIL_FMT) and EstaElNombre(Rota) and Existe(F147),
      Copy(T, 1, 200));
    // el enlace (el fallo que vigila lo quitaba)
    if EstaElNombre(Rota) then
      QuitaCarpeta(Rota);
  end
  else
    Check('E147 fixture: mklink /J crea la junction rota', False, Rota);
  // E148 EDIT-078 no aconseja un literal Pascal en un fichero de TEXTO (en otra ANSI el ancla con la o con tilde no casa, y el
  // "sin consejo" pasaria por la negativa equivocada: el bloque entero es de la 1252)
  if EnLa1252('E148 y E148b, un fichero CP1252 con su o con tilde') then
  begin
    var T148 := D147 + '\ansi.txt';
    EscribeCrudo(T148, AAnsi('canción'#13#10));
    T := Rechazo('E148 textedit con un caracter que no cabe en CP1252: EDIT-078', 'delphi_textedit',
      ['path', T148, 'old', 'canción', 'new', '日本'], 'DENIED', SR_EDIT_CARACTERES_NO_CABEN_FMT);
    Check('E148 ...sin el consejo del literal Pascal (era para los fuentes)', not T.Contains('#$') and not T.Contains('ChrW'),
      Copy(T, 1, 300));
    // E148b ...y en un FUENTE, un emoji (fuera del BMP): la negativa lo nombra ENTERO y propone su PAR de sustitutos; nombraba
    // U+D83D y proponia ese literal suelto (r5-L1 de la 1.18.0)
    var P148 := D147 + '\UAnsi148.pas';
    EscribeCrudo(P148, AAnsi('unit UAnsi148;'#13#10'interface'#13#10'const C = ' +
        '''canción'';'#13#10'implementation'#13#10'end.'#13#10));
    T := Rechazo('E148b delphi_edit con un emoji en un fuente CP1252: EDIT-078', 'delphi_edit',
      ['path', P148, 'old', 'const C = ''canción'';', 'new', 'const C = ''canción '#$D83D#$DE00''';'], 'DENIED',
      SR_EDIT_CARACTERES_NO_CABEN_FMT);
    Check('E148b ...nombra U+1F600 y propone #$D83D#$DE00 (no el sustituto alto suelto)', T.Contains('U+1F600') and
      T.Contains('#$D83D#$DE00') and T.Contains('ConvertFromUtf32($1F600)') and not T.Contains('U+D83D'), Copy(T, 1, 500));
  end;
  // E148c ...y un sustituto SUELTO (medio emoji) no se escribe en ninguna codificacion: UTF-8 lo escribia como EF BF BD,
  // UTF-32 como U+FFFD y UTF-16 crudo, y solo la ANSI lo negaba (codificacion M1 del revisor de version de la 1.18.0). La
  // negativa no lo lleva crudo ni propone un literal Pascal; el emoji ENTERO si entra (el control: se niega la mitad, no el
  // caracter)
  var P148c := D147 + '\U148c.pas';
  EscribeCrudo(P148c, #$EF#$BB#$BF'unit U148c;'#13#10'interface'#13#10'const C = ''ok'';'#13#10'implementation'#13#10'end.'#13#10);
  var T148c16 := D147 + '\u16.txt';
  EscribeCrudo(T148c16, #$FF#$FE + AUtf16('uno'#13#10));
  var T148c32 := D147 + '\u32.txt';
  EscribeCrudo(T148c32, #$FF#$FE#0#0 + Codifica('uno'#13#10, 'utf-32-le'));
  var Antes148c := DicDe([P148c, T148c16, T148c32], function(F: string): string
    begin
      Result := Crudo(F);
    end);
  T := Rechazo('E148c delphi_edit con un sustituto suelto en un fuente UTF-8: EDIT-078', 'delphi_edit',
    ['path', P148c, 'old', 'const C = ''ok'';', 'new', 'const C = ''a'#$D83D''';'], 'DENIED', SR_EDIT_CARACTERES_NO_CABEN_FMT);
  Check('E148c ...nombra U+D83D sin el caracter crudo ni un literal Pascal, y el fichero no cambia', T.Contains('U+D83D') and
    not T.Contains(#$D83D) and not T.Contains('#$') and (Crudo(P148c) = Antes148c.Debe(P148c).Txt), Copy(T, 1, 300));
  var Filas3: TArray<TArray<string>> := [
    [T148c16, 'UTF-16'],
    [T148c32, 'UTF-32']];
  for var Fila in Filas3 do
  begin
    var F := Fila[0];
    var Cod := Fila[1];
    T := Rechazo('E148c textedit con un sustituto suelto en un ' + Cod + ': EDIT-078', 'delphi_textedit',
      ['path', F, 'old', 'uno', 'new', 'a'#$DE00], 'DENIED', SR_EDIT_CARACTERES_NO_CABEN_FMT);
    Check('E148c ...en ' + Cod + ' el fichero no cambia', Crudo(F) = Antes148c.Debe(F).Txt, Copy(T, 1, 200));
  end;
  Dime('delphi_edit', ['path', P148c, 'old', 'const C = ''ok'';', 'new', 'const C = ''a'#$D83D#$DE00''';']);
  Check('E148c control: el emoji ENTERO en el fuente UTF-8 entra', not Negada and
    Crudo(P148c).Contains(AUtf8(#$D83D#$DE00)), Copy(T, 1, 200));
  // E149 el deshacer de un changeset devuelve el +R: move de un fichero que se pone +R DESPUES del preview (antes lo veia;
  // E169) y edit del destino: el commit se niega. El deshacer no podia borrar el destino +R ni le devolvia el atributo al
  // original: SYS-018 con los dos ficheros, el original sin +R
  var D149 := Jaula + '\e149';
  CreaCarpeta(D149);
  var R149 := D149 + '\ro.txt';
  var R149b := D149 + '\ro2.txt';
  Escribe(R149, 'uno'#10'dos'#10);
  try
    var C149 := Lote;
    Apila(C149, 'move', ['path', R149, 'dest', R149b]);
    Apila(C149, 'edit', ['path', R149b, 'old', 'uno', 'new', 'UNO']);
    Ensaya(C149);
    // tras el preview limpio: el commit se lo encuentra
    SoloLectura(R149, True);
    Aplica(C149);
    Check('E149 changeset move de un +R + edit del destino: deshecho ENTERO (salia SYS-018)', Negada and
      Abre(T, SR_CHANGESET_ROLLED_BACK_FMT) and Existe(R149) and not Existe(R149b) and
      (DeAnsi(Crudo(R149)) = 'uno'#10'dos'#10), Format('%s | %s', [Copy(T, 1, 300), Junta(Nombres(D149))]));
    Check('E149 ...y el original vuelve con su +R (volvia sin el)', Existe(R149) and
      EsSoloLectura(R149), Junta(Nombres(D149)));
  finally
    Escribibles([R149, R149b]);
  end;
  // E150 copy=true de una unit y su form +R por un comodin, con la unit que no se deja leer: todo o nada, ni copia ni carpeta
  // sub (la copia de un +R era +R: TFile.Delete fallaba, SYS-018 y se quedaba). Era MOVE-017, el del par automatico; el +R va
  // en el .dfm, que va PRIMERO, para que el deshacer tenga algo que quitar
  var D150 := Jaula + '\e150';
  CreaCarpeta(D150);
  var P150 := D150 + '\URc.pas';
  var F150 := D150 + '\URc.dfm';
  EscribeDos(P150, '''
    unit URc;
    interface
    implementation
    {$R *.dfm}
    end.

    ''');
  EscribeDos(F150, 'object Rc: TRc'#10'end'#10);
  SoloLectura(F150, True);
  // ni leer
  var Preso47 := Cogido(P150);
  try
    Dime('delphi_move', ['path', D150 + '\URc.*', 'dest', D150 + '\sub', 'copy', True]);
  finally
    Preso47.Free;
  end;
  try
    Check('E150 copy=true de URc.* (el .dfm +R) con la unit bloqueada: SYS-027 que la nombra, ni copia ni carpeta sub',
      Negada and Abre(T, SR_FICHERO_OCUPADO_FMT) and T.Contains('URc.pas') and not Existe(D150 + '\sub'),
      Format('%s | %s', [Copy(T, 1, 300), Junta(Nombres(D150))]));
  finally
    Escribibles([F150, D150 + '\sub\URc.dfm']);
  end;
  // E151 mover dos veces una unit y su form +R por un comodin, con la unit que no se deja mover: ninguna copia en la papelera
  // (la copia de seguridad era +R y cada reintento dejaba una). Era MOVE-017, el del par automatico; el +R va en el .dfm, que
  // va PRIMERO
  var D151 := Jaula + '\e151';
  CreaCarpeta(D151);
  var P151 := D151 + '\URm.pas';
  var F151 := D151 + '\URm.dfm';
  EscribeDos(P151, '''
    unit URm;
    interface
    implementation
    {$R *.dfm}
    end.

    ''');
  EscribeDos(F151, 'object Rm: TRm'#10'end'#10);
  SoloLectura(F151, True);
  // leer si; mover no
  var Preso48 := Cogido(P151, True);
  try
    for var X := 0 to 1 do
    begin
      Dime('delphi_move', ['path', D151 + '\URm.*', 'dest', D151 + '\sub']);
    end;
  finally
    Preso48.Free;
  end;
  try
    Check('E151 mover dos veces URm.* (el .dfm +R) con la unit bloqueada: SYS-027 y sin copias en la papelera',
      Negada and Abre(T, SR_FICHERO_OCUPADO_FMT) and Existe(P151) and (Copias(D151) = nil) and
      not Existe(D151 + '\sub'), Format('%s | %s', [Copy(T, 1, 250), Junta(Copias(D151))]));
    Check('E151 ...y el form sigue en su sitio con su +R', Existe(F151) and EsSoloLectura(F151),
      Junta(Nombres(D151)));
  finally
    Escribibles([F151, D151 + '\sub\URm.dfm'] + Copias(D151));
  end;
  // E152 quitar la ULTIMA unit de un paquete o de un programa quita la clausula entera (dejaba la palabra sola: no compila,
  // con OK); y add-unit la vuelve a estrenar en el programa (decia CFG-040)
  var D152 := Jaula + '\e152';
  CreaCarpeta(D152);
  var U152 := D152 + '\USola.pas';
  EscribeDos(U152, '''
    unit USola;

    interface

    implementation

    end.

    ''');
  var Dpk152 := D152 + '\PkSola.dpk';
  EscribeDos(Dpk152, '''
    package PkSola;

    requires
      rtl;

    contains
      USola in 'USola.pas';

    end.

    ''');
  Dime('delphi_config', ['project', Dpk152, 'command', 'remove-unit', 'path', U152]);
  var B152 := DeAnsi(Crudo(Dpk152));
  Check('E152 quitar la ultima unit de un .dpk: sin clausula contains (quedaba "contains" solo)',
    not Negada and (B152 = 'package PkSola;'#13#10#13#10'requires'#13#10'  rtl;'#13#10#13#10'end.'#13#10),
    Format('%s | %s', [Copy(T, 1, 200), Repr(B152)]));
  var Dpr152 := D152 + '\PrSola.dpr';
  EscribeDos(Dpr152, '''
    program PrSola;

    uses
      USola in 'USola.pas';

    begin
    end.

    ''');
  Dime('delphi_config', ['project', Dpr152, 'command', 'remove-unit', 'path', U152]);
  B152 := DeAnsi(Crudo(Dpr152));
  Check('E152 ...y de un .dpr: sin uses (quedaba "uses" solo)', not Negada and
    (B152 = 'program PrSola;'#13#10#13#10'begin'#13#10'end.'#13#10), Format('%s | %s', [Copy(T, 1, 200), Repr(B152)]));
  Dime('delphi_config', ['project', Dpr152, 'command', 'add-unit', 'path', U152]);
  B152 := DeAnsi(Crudo(Dpr152));
  Check('E152 ...y add-unit la vuelve a estrenar tras la cabecera (decia CFG-040)', not Negada and
    (B152 = 'program PrSola;'#13#10#13#10'uses'#13#10'  USola in ''USola.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10),
    Format('%s | %s', [Copy(T, 1, 200), Repr(B152)]));
  // E153 renombrar una unit no toca su cabecera (V19 de la 1.23; antes se reescribia, MOVE-015, y MOVE-018 si no decia el
  // nombre): la cabecera la arregla el agente, y add-unit lee una con directivas ("unit X platform;": decia que no tenia
  // cabecera)
  var D153 := Jaula + '\e153';
  CreaCarpeta(D153);
  var P153 := D153 + '\UPlat.pas';
  var Q153 := D153 + '\UPlat2.pas';
  EscribeDos(P153, '''
    unit UPlat platform;

    interface

    implementation

    end.

    ''');
  var Antes153 := Crudo(P153);
  Dime('delphi_move', ['path', P153, 'dest', Q153]);
  Check('E153 renombrar "unit UPlat platform;": la cabecera no se toca (byte a byte)', not Negada and
    Existe(Q153) and (Crudo(Q153) = Antes153), Copy(T, 1, 300));
  var Dpr153 := D153 + '\Pl.dpr';
  EscribeDos(Dpr153, '''
    program Pl;

    uses
      System.SysUtils;

    begin
    end.

    ''');
  Dime('delphi_config', ['command', 'add-unit', 'project', Dpr153, 'path', Q153]);
  Check('E153 ...add-unit con la cabecera vieja: CFG-039, que la lee con su directiva (UPlat)', Negada and
    Abre(T, SR_UNIT_HEADER_MISMATCH_FMT) and T.Contains('"unit UPlat;"'), Copy(T, 1, 300));
  Llama('delphi_edit',
    ['path', Q153, 'old', 'unit UPlat platform;', 'new', 'unit UPlat2 platform;']);
  Dime('delphi_config', ['command', 'add-unit', 'project', Dpr153, 'path', Q153]);
  Check('E153 ...y con la cabecera arreglada, add-unit lee "unit UPlat2 platform;" (decia que no tenia cabecera)',
    not Negada and Texto(Dpr153).Contains('UPlat2 in ''UPlat2.pas'''), Copy(T, 1, 200));
end;

{ E155 a E167. }
procedure TResultados.MideLa171;
begin
  // (E154 y E170 miraban la causa de MOVE-017 y MOVE-019 dentro del SYS-018 de DeshaceMove: el par automatico y el re-apuntado
  // salieron con V19 de la 1.23, y con ellos sus textos y ese deshacer) 1.7.1 E155 un bloque que llega a la ULTIMA linea de un
  // fichero SIN salto final no se lo anade (una linea sola lo conservaba; el bloque montaba el sufijo a mano)
  D155 := Jaula + '\e155';
  CreaCarpeta(D155);
  var B155 := D155 + '\bloque.txt';
  EscribeCrudo(B155, 'uno'#13#10'dos'#13#10'tres');
  Dime('delphi_textedit', ['path', B155, 'edits',
    EnJson(Lista([Obj(['old', 'dos'#10'tres', 'new', 'DOS'#10'TRES'])]))]);
  var B155Leido := Crudo(B155);
  Check('E155 un bloque hasta la ultima linea de un fichero SIN salto final: sigue sin el', not Negada and
    (B155Leido = 'uno'#13#10'DOS'#13#10'TRES'), Format('%s | %s', [Copy(T, 1, 120), Repr(B155Leido)]));
  EscribeCrudo(B155, 'uno'#13#10'dos'#13#10'tres'#13#10);
  Dime('delphi_textedit', ['path', B155, 'edits',
    EnJson(Lista([Obj(['old', 'dos'#10'tres', 'new', 'DOS'#10'TRES'])]))]);
  B155Leido := Crudo(B155);
  Check('E155 ...y CON salto final lo conserva', not Negada and
    (B155Leido = 'uno'#13#10'DOS'#13#10'TRES'#13#10), B155Leido);
  // E156 un old de VARIAS lineas en un changeset se niega al apilar (se apilaba y el preview decia NOT FOUND aconsejando
  // atline)
  var T156 := D155 + '\ml.txt';
  Escribe(T156, '''
    a
    b
    c

    ''');
  var C156 := Lote;
  Rechazo('E156 stage de un edit con un old de dos lineas: CHSET-013 al apilar', 'delphi_changeset',
    ['command', 'stage', 'id', C156, 'kind', 'edit', 'path', T156, 'old', 'a'#10'b', 'new', 'A'#10'B'], 'INVALID_PARAM',
    SR_CHANGESET_EDIT_NEEDS);
  Rechazo('E156 ...y un delete-line con un old de dos lineas: CHSET-014', 'delphi_changeset',
    ['command', 'stage', 'id', C156, 'kind', 'delete-line', 'path', T156, 'atline', 1, 'old', 'a'#10'b'], 'INVALID_PARAM',
    SR_CHANGESET_DELLINE_NEEDS);
  Suelta(C156);
  // E157 un edit rechazado por +R no deja la copia DIARIA en la papelera ("Nothing was written" la dejaba: la copia iba antes
  // de la pregunta del escritor)
  var R157 := D155 + '\ro.txt';
  EscribeDos(R157, 'a'#10'b'#10);
  SoloLectura(R157, True);
  try
    Rechazo('E157 textedit sobre un +R: SYS-029', 'delphi_textedit', ['path', R157, 'old', 'a', 'new', 'A'], 'DENIED',
      SR_SOLO_LECTURA_ATRIBUTO_FMT);
    Check('E157 ...y SIN copia diaria en la papelera (la dejaba)', CopiasDiarias(D155, 'ro.txt') = nil,
      Junta(CopiasDiarias(D155, 'ro.txt')));
  finally
    SoloLectura(R157, False);
  end;
  var P157 := D155 + '\URo.pas';
  EscribeCrudo(P157, 'unit URo;'#13#10'interface'#13#10'// x'#13#10'implementation'#13#10'end.'#13#10);
  SoloLectura(P157, True);
  try
    Rechazo('E157 delphi_edit sobre un +R: SYS-029', 'delphi_edit', ['path', P157, 'old', '// x', 'new', '// y'], 'DENIED',
      SR_SOLO_LECTURA_ATRIBUTO_FMT);
    Dime('delphi_edit', ['path', P157, 'edits', EnJson(Lista([Obj(['old', '// x', 'new', '// y'])]))]);
    Check('E157 ...edits= igual: rechazado y sin copia diaria', Negada and Es(T, SR_SOLO_LECTURA_ATRIBUTO_FMT) and
      (CopiasDiarias(D155, 'URo.pas') = nil), Format('%s | %s', [Copy(T, 1, 120), Junta(CopiasDiarias(D155, 'URo.pas'))]));
  finally
    SoloLectura(P157, False);
  end;
  // E158 una unit con .dfm Y .fmx que se mueve sola: el aviso del par nombra a los DOS (la nota del par automatico nombraba
  // solo el ultimo); y el comodin se los lleva luego
  D158 := Jaula + '\e158';
  CreaCarpeta(D158);
  EscribeDos(D158 + '\UDos.pas', '''
    unit UDos;
    interface
    implementation
    {$R *.dfm}
    end.

    ''');
  EscribeDos(D158 + '\UDos.dfm', 'object Dos: TDos'#10'end'#10);
  EscribeDos(D158 + '\UDos.fmx', 'object Dos: TDos'#10'end'#10);
  Dime('delphi_move', ['path', D158 + '\UDos.pas', 'dest', D158 + '\sub\UDos.pas']);
  Check('E158 move de una unit con .dfm y .fmx: el aviso del par (FILE-051) nombra los dos designers',
    not Negada and Es(T, SN_FILE_PAR_PARTIDO_FMT) and T.Contains('UDos.dfm') and T.Contains('UDos.fmx'),
    Cola(T, 600));
  Dime('delphi_move', ['path', D158 + '\UDos.*', 'dest', D158 + '\sub']);
  Check('E158 ...y UDos.* se los lleva con ella, sin aviso del par', not Negada and
    not Es(T, SN_FILE_PAR_PARTIDO_FMT) and Existe(D158 + '\sub\UDos.dfm') and Existe(D158 + '\sub\UDos.fmx'), Cola(T, 400));
  // E159 textedit con old y SIN new deja la linea en blanco y lo DICE (TEXT-016, como delphi_edit EDIT-089; contestaba "OK
  // line")
  var S159 := D155 + '\sinnew.txt';
  Escribe(S159, 'a'#10'b'#10);
  Dime('delphi_textedit', ['path', S159, 'old', 'a']);
  Check('E159 textedit con old y sin new: BLANKED (TEXT-016), la linea queda vacia', not Negada and
    Abre(T, SK_TEXT_BLANQUEADA_LINEA_FMT) and (Crudo(S159) = #10'b'#10), Copy(T, 1, 200));
  // E160 copy=true de una unit +R: la copia es del agente, sin el +R (a otro nombre daba SYS-029 sobre el ORIGEN, que no se
  // toca; al mismo nombre salia +R)
  var D160 := Jaula + '\e160';
  CreaCarpeta(D160);
  var P160 := D160 + '\URc.pas';
  EscribeCrudo(P160, 'unit URc;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  SoloLectura(P160, True);
  try
    Dime('delphi_move', ['path', P160, 'dest', D160 + '\URc2.pas', 'copy', True]);
    var C160 := D160 + '\URc2.pas';
    Check('E160 copy=true de una unit +R a OTRO nombre: COPIED byte a byte (V19) y la copia escribible',
      not Negada and Existe(C160) and not EsSoloLectura(C160) and
      (Crudo(C160) = Crudo(P160)), Copy(T, 1, 300));
    Dime('delphi_move', ['path', P160, 'dest', D160 + '\sub\URc.pas', 'copy', True]);
    var C160b := D160 + '\sub\URc.pas';
    Check('E160 ...y al MISMO nombre: la copia sale sin el +R', not Negada and Existe(C160b) and
      not EsSoloLectura(C160b), Copy(T, 1, 200));
  finally
    SoloLectura(P160, False);
  end;
  // E161 el esquema Bearer no distingue mayusculas (RFC 9110); el token si
  var Init161 := Dic(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params',
    Obj(['protocolVersion', '2025-03-26', 'capabilities', Obj([]), 'clientInfo', Obj(['name', 'e161', 'version', '1'])])]);
  var R161 := PostSuelto(Cli.Url, Init161.Txt, '', '', 'application/json', 120, ['Authorization: bearer ' + TOK]);
  Check('E161 Authorization: bearer <token> (minusculas) entra (daba 401)', (R161.Codigo = 200) and R161.Cuerpo.Contains('serverInfo'),
    Format('%s %s', [R161.Codigo.ToString, Copy(R161.Cuerpo, 1, 120)]));
  R161 := PostSuelto(Cli.Url, Init161.Txt, '', '', 'application/json', 120, ['Authorization: Bearer ' + TOK.ToUpper]);
  Check('E161 ...y el TOKEN si distingue mayusculas', R161.Codigo = 401, Format('%s %s', [R161.Codigo.ToString, Copy(R161.Cuerpo, 1, 120)]));
  // E162 un nombre reservado de Windows (CON, NUL...) es INVALID_PARAM (GUARD-027): en este Windows 11 CON.txt se creaba como
  // fichero normal
  Rechazo('E162 crear CON.txt: GUARD-027', 'delphi_textedit', ['path', D155 + '\CON.txt', 'create', True, 'content', 'x'],
    'INVALID_PARAM', SR_GUARD_NOMBRE_RESERVADO_FMT);
  Check('E162 ...y nada en disco', not EstaElNombre(D155 + '\CON.txt'), Junta(Nombres(D155)));
  Rechazo('E162 leer NUL: GUARD-027', 'delphi_read', ['path', D155 + '\NUL'], 'INVALID_PARAM', SR_GUARD_NOMBRE_RESERVADO_FMT);
  Rechazo('E162 una carpeta COM1 en el camino: GUARD-027', 'delphi_read', ['path', D155 + '\COM1\a.txt'], 'INVALID_PARAM',
    SR_GUARD_NOMBRE_RESERVADO_FMT);
  Dime('delphi_textedit', ['path', D155 + '\console.txt', 'create', True, 'content', 'x']);
  Check('E162 ...y "console.txt" no es reservado', not Fallo(T) and not Negada and
    TFile.Exists(D155 + '\console.txt'), Copy(T, 1, 160));
  // E163 insert rutina-global de una rutina que YA existe: se AVISA (EDIT-116), no se niega (dcc dira si es la misma; no somos
  // la ninera) - se insertaba a ciegas
  var U163 := D155 + '\UDup.pas';
  EscribeCrudo(U163, 'unit UDup;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      'Foo;'#13#10#13#10'implementation'#13#10#13#10'procedure Foo;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
  Dime('delphi_edit', ['path', U163, 'insert', 'rutina-global', 'code', 'procedure Foo;'#10'begin'#10'end;']);
  Check('E163 insert rutina-global de una Foo que ya existe: escrita CON aviso EDIT-116 y su linea',
    not Negada and Es(T, SN_EDIT_RUTINA_YA_EXISTE_FMT) and T.Contains('line 5') and
    (Veces('procedure Foo;', Crudo(U163)) = 3), Copy(T, 1, 400));
  // E164 delphi_edit sobre un .pas con bytes NUL: TEXT-008 (la puerta binaria solo la usaban delphi_read y delphi_textedit;
  // este motor lo editaba)
  var U164 := D155 + '\UBin.pas';
  var A164 := 'unit UBin;'#13#10#0#0'interface'#13#10'implementation'#13#10'end.'#13#10;
  EscribeCrudo(U164, A164);
  Rechazo('E164 delphi_edit de un .pas con bytes NUL: TEXT-008', 'delphi_edit',
    ['path', U164, 'old', 'interface', 'new', 'interface // x'], 'DENIED', SR_TEXT_PARECE_BINARIO_FMT);
  Check('E164 ...intacto', Crudo(U164) = A164);
  // E165 los enteros del esquema llevan minimum 0 (el binder rechaza negativos en todos)
  var Props165 := EsquemaDe('delphi_read');
  Check('E165 delphi_read fromline lleva minimum 0 en el esquema', Props165['fromline']['minimum'].Num = 0,
    Props165['fromline'].Txt);
  // E167 copy=true de una carpeta con una junction a un ANTEPASADO del destino: el enlace no se sigue (se copiaba a si misma
  // hasta agotar la ruta y el move caia)
  var D167 := Jaula + '\e167';
  var S167 := D167 + '\src';
  CreaCarpeta(S167);
  EscribeDos(S167 + '\f.txt', 'f'#10);
  var Up167 := S167 + '\up';
  Ejecuta(['cmd', '/c', 'mklink', '/J', Up167, D167]);
  if EstaElNombre(Up167) then
  begin
    Dime('delphi_move', ['path', S167, 'dest', D167 + '\copia', 'copy', True]);
    Check('E167 copy=true con una junction al antepasado del destino: COPIED, el enlace no seguido',
      not Negada and Es(T, SN_COPY_LINKS_NOT_FOLLOWED_FMT) and Existe(D167 + '\copia\f.txt') and
      not EstaElNombre(D167 + '\copia\up'), Format('%s | %s', [Copy(T, 1, 300), Junta(Nombres(D167))]));
    QuitaCarpeta(Up167);
  end
  else
    Check('E167 fixture: mklink /J', False, Up167);
end;

{ E168. }
procedure TResultados.MideLoQueNoVa;
begin
  // E168 lo que no es del comando se dice tambien en test, designer, adb y paserver
  Rechazo('E168 delphi_test discover con filter: TEST-025', 'delphi_test',
    ['command', 'discover', 'path', D155, 'filter', 'x'], 'INVALID_PARAM', SR_TEST_NO_VA_CON_COMANDO_FMT);
  Rechazo('E168 delphi_designer tree con class: DSGN-047', 'delphi_designer',
    ['command', 'tree', 'path', D158 + '\sub\UDos.dfm', 'class', 'TX'], 'INVALID_PARAM', SR_DESIGNER_NO_VA_CON_COMANDO_FMT);
  Rechazo('E168 delphi_adb devices con key: ADB-028', 'delphi_adb', ['command', 'devices', 'key', 'back'], 'INVALID_PARAM',
    SR_ADB_NO_VA_CON_COMANDO_FMT);
  Rechazo('E168 delphi_paserver platforms con sdk: PAS-051', 'delphi_paserver', ['command', 'platforms', 'sdk', 'x'],
    'INVALID_PARAM', SR_PASERVER_NO_VA_CON_COMANDO_FMT);
  // ...y en delphi_desktop, que lo tragaba: sin command la llamada es una captura, y siete key/tap/type con command FUERA de
  // sus argumentos fueron siete capturas (perfil opus-5 de Hermes, 19-oct-2026). El perfil no existe: la guarda habla antes
  // que el destino
  var SINCmd168 := SF_DESKTOP_SIN_COMANDO.Trim;
  T := Rechazo('E168 delphi_desktop SIN command con code: DESK-025 (era una captura callada)', 'delphi_desktop',
    ['profile', 'e168-no-existe', 'code', '1'], 'INVALID_PARAM', SR_DESKTOP_NO_VA_CON_COMANDO_FMT);
  Check('E168 ...y dice que no llego command y que el defecto es screenshot', T.Contains(SINCmd168), Copy(T, 1, 300));
  T := Rechazo('E168 delphi_desktop screenshot con x,y: DESK-025', 'delphi_desktop',
    ['command', 'screenshot', 'profile', 'e168-no-existe', 'x', '10', 'y', '10'], 'INVALID_PARAM',
    SR_DESKTOP_NO_VA_CON_COMANDO_FMT);
  Check('E168 ...con command dado no dice que faltaba, y nombra tap y type para x,y', not T.Contains(SINCmd168) and
    T.Contains('tap') and T.Contains('type'), Copy(T, 1, 300));
  Rechazo('E168 delphi_desktop key con text: DESK-025', 'delphi_desktop',
    ['command', 'key', 'profile', 'e168-no-existe', 'code', '1', 'text', 'hola'], 'INVALID_PARAM',
    SR_DESKTOP_NO_VA_CON_COMANDO_FMT);
  Dime('delphi_desktop', ['command', 'key', 'profile', 'e168-no-existe', 'code', '1']);
  Check('E168 ...y key con lo suyo pasa la guarda (lo para el destino, no DESK-025)', (T <> '') and
    not Abre(T, SR_DESKTOP_NO_VA_CON_COMANDO_FMT), Copy(T, 1, 200));
  // drag (1.28): pide sus DOS puntos, y tox/toy no van con otro gesto
  Rechazo('E168 delphi_desktop drag sin tox,toy: DESK-026', 'delphi_desktop',
    ['command', 'drag', 'profile', 'e168-no-existe', 'x', '10', 'y', '10'], 'INVALID_PARAM', SR_DESKTOP_DRAG_NEEDXY);
  Rechazo('E168 delphi_desktop tap con tox: DESK-025', 'delphi_desktop',
    ['command', 'tap', 'profile', 'e168-no-existe', 'x', '10', 'y', '10', 'tox', '20'], 'INVALID_PARAM',
    SR_DESKTOP_NO_VA_CON_COMANDO_FMT);
  Dime('delphi_desktop', ['command', 'drag', 'profile', 'e168-no-existe', 'x', '10', 'y', '10', 'tox', '20',
    'toy', '20']);
  Check('E168 ...y drag con sus dos puntos pasa la guarda (lo para el destino, no DESK-025 ni DESK-026)', (T <> '') and
    not Abre(T, SR_DESKTOP_NO_VA_CON_COMANDO_FMT) and not Abre(T, SR_DESKTOP_DRAG_NEEDXY), Copy(T, 1, 200));
  // ...y en help, docs y report, las ultimas de varios comandos sin la guarda: se tragaban name con conventions, offset con
  // search, title con list (20-oct-2026)
  Rechazo('E168 delphi_help conventions con name: HELP-009', 'delphi_help', ['command', 'conventions', 'name', 'delphi_edit'],
    'INVALID_PARAM', SR_HELP_NO_VA_CON_COMANDO_FMT);
  Rechazo('E168 delphi_docs read con limit: DOCS-017', 'delphi_docs',
    ['command', 'read', 'id', 'e168:NoExiste.htm', 'limit', 5], 'INVALID_PARAM', SR_DOCS_NO_VA_CON_COMANDO_FMT);
  Rechazo('E168 delphi_report list con title: REPORT-013', 'delphi_report', ['command', 'list', 'title', 'no va con list'],
    'INVALID_PARAM', SR_REPORT_NO_VA_CON_COMANDO_FMT);
  Dime('delphi_report', ['command', 'list', 'agent', 'e168']);
  Check('E168 ...report list con agent pasa (la regla 12 de help lo pide en CADA llamada)',
    not Abre(T, SR_REPORT_NO_VA_CON_COMANDO_FMT) and not Negada, Copy(T, 1, 200));
  Dime('delphi_help', ['command', 'tool', 'name', 'delphi_edit']);
  Check('E168 ...help tool con name pasa', not Abre(T, SR_HELP_NO_VA_CON_COMANDO_FMT) and not Negada,
    Copy(T, 1, 160));
  Dime('delphi_docs', ['id', 'e168:NoExiste.htm', 'query', 'x']);
  Check('E168 ...docs SIN command, con id y query: el query de al lado se tolera (lo promete la descripcion)', (T <> '') and
    not Abre(T, SR_DOCS_NO_VA_CON_COMANDO_FMT), Copy(T, 1, 200));
  Dime('delphi_designer', ['command', 'tree', 'path', D158 + '\sub\UDos.dfm']);
  Check('E168 ...y una llamada con lo suyo sigue funcionando (designer tree)', not Fallo(T) and not Negada,
    Copy(T, 1, 160));
end;

{ E169. }
procedure TResultados.MideElEnsayo;
begin
  // E169 el preview ENSAYA con el motor lo que el commit va a comprobar (copiaba tres reglas del commit y le faltaban las
  // demas: decia Clean y el commit caia)
  var D169 := Jaula + '\e169';
  CreaCarpeta(D169);
  if EnLa1252('E169 un fichero CP1252 con su o con tilde') then
  begin
    var A169 := D169 + '\ansi.txt';
    EscribeCrudo(A169, AAnsi('canción'#13#10));
    var C169 := Lote;
    Apila(C169, 'edit', ['path', A169, 'old', 'canción', 'new', '日本']);
    Ensaya(C169);
    Check('E169 preview de un new que NO CABE en cp1252: no sale limpio (EDIT-078)', (TJson.De(T)['unresolved'].Num = 1) and
      Es(T, SR_EDIT_CARACTERES_NO_CABEN_FMT), Copy(T, 1, 300));
    Suelta(C169);
  end;
  var R169 := D169 + '\ro.txt';
  Escribe(R169, 'uno'#10'dos'#10);
  SoloLectura(R169, True);
  try
    var C169 := Lote;
    Apila(C169, 'move', ['path', R169, 'dest', D169 + '\ro2.txt']);
    Apila(C169, 'edit', ['path', D169 + '\ro2.txt', 'old', 'uno', 'new', 'UNO']);
    Ensaya(C169);
    Check('E169 ...move de un +R y edit del destino: el preview ve el +R por el ORIGEN del move (decia pending)',
      (TJson.De(T)['unresolved'].Num = 1) and Es(T, SR_SOLO_LECTURA_ATRIBUTO_FMT), Copy(T, 1, 300));
    Suelta(C169);
  finally
    SoloLectura(R169, False);
  end;
  var M169 := D169 + '\mv.txt';
  Escribe(M169, 'uno'#10'dos'#10);
  var C169 := Lote;
  Apila(C169, 'move', ['path', M169, 'dest', D169 + '\mv2.txt']);
  Apila(C169, 'edit', ['path', D169 + '\mv2.txt', 'old', 'uno', 'new', 'UNO']);
  Ensaya(C169);
  var J169 := TJson.De(T);
  var Ops169 := J169['operations'];
  Check('E169 ...y sin +R el ancla se resuelve contra el origen del move: ok en la linea 1 (era "pending")',
    (J169['unresolved'].Num = 0) and (Ops169.Debe('[1]')['anchor'].Txt = 'ok') and (Ops169.Debe('[1]')['atline'].Num = 1),
    Copy(T, 1, 300));
  Aplica(C169);
  Check('E169 ...y el commit lo hace', not Negada and (Crudo(D169 + '\mv2.txt') = 'UNO'#10'dos'#10),
    Copy(T, 1, 200));
end;

{ E170 a E177 y E77. }
procedure TResultados.MideLa172;
begin
  // 1.7.2 E170 mover una unit cuyo proyecto no se deja tocar (+R): nacio cuando el move re-apuntaba el proyecto (TODO O NADA,
  // MOVE-019; salia MOVED con el .dpr re-apuntado, el .dproj no y "nothing was written" en una nota, 28-sep-2026). Desde V19
  // el move es el del operador: se hace, los proyectos ni se tocan y la nota los nombra
  var D170 := Jaula + '\e170';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pm', 'dir', D170]);
  var Dpr170 := D170 + '\Pm.dpr';
  var Dproj170 := D170 + '\Pm.dproj';
  Dime('delphi_create', ['kind', 'unit', 'name', 'UMov', 'project', Dproj170]);
  var U170 := D170 + '\UMov.pas';
  Check('E170 fixture: un proyecto con una unit registrada', Existe(U170) and Existe(Dproj170), Copy(T, 1, 200));
  var Ant170 := Cada([Dpr170, Dproj170, U170], function(F: string): string
    begin
      Result := Crudo(F);
    end);
  var N170 := D170 + '\sub\UNuevo.pas';
  SoloLectura(Dproj170, True);
  try
    Dime('delphi_move', ['path', U170, 'dest', N170]);
  finally
    SoloLectura(Dproj170, False);
  end;
  Check('E170 move con el .dproj +R: MOVED byte a byte, el .dpr y el .dproj como estaban y la nota nombra el .dpr',
    Abre(T, SK_MOVE_MOVIDO_FMT) and Existe(N170) and not Existe(U170) and (Crudo(N170) = Ant170[2]) and
    Iguales(Cada([Dpr170, Dproj170], function(F: string): string
    begin
      Result := Crudo(F);
    end), Copy(Ant170, 0, 2)) and Es(T, SN_REFERENCIAS_CRUZAN_FMT) and T.Contains('Pm.dpr ('),
  Format('%s | %s', [Cola(T, 500), Junta(Nombres(D170))]));
  // de vuelta, para E171
  Llama('delphi_move', ['path', N170, 'dest', U170]);
  // E171 DOS proyectos la listan y el segundo es +R: nacio con el re-apuntado (el primero volvia, la foto del move cubria los
  // dos). Desde V19: MOVED, los dos como estaban y la nota nombra los DOS
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pn', 'dir', D170]);
  var Dpr171 := D170 + '\Pn.dpr';
  var Dproj171 := D170 + '\Pn.dproj';
  Dime('delphi_config', ['command', 'add-unit', 'project', Dproj171, 'path', U170]);
  Check('E171 fixture: la unit en dos proyectos', not Negada and Existe(U170) and
    Crudo(Dpr171).Contains('UMov'), Copy(T, 1, 200));
  var Ant171 := Cada([Dpr170, Dproj170, Dpr171, Dproj171], function(F: string): string
    begin
      Result := Crudo(F);
    end);
  SoloLectura(Dproj171, True);
  try
    Dime('delphi_move', ['path', U170, 'dest', N170]);
  finally
    SoloLectura(Dproj171, False);
  end;
  Check('E171 el segundo proyecto +R: MOVED, los DOS proyectos como estaban y la nota los nombra',
    Abre(T, SK_MOVE_MOVIDO_FMT) and Existe(N170) and not Existe(U170) and
    Iguales(Cada([Dpr170, Dproj170, Dpr171, Dproj171], function(F: string): string
    begin
      Result := Crudo(F);
    end), Ant171) and T.Contains('Pm.dpr (') and T.Contains('Pn.dpr ('), Cola(T, 600));
  // E173 (1.7.2) 1.0 es un entero (JSON Schema): se rechazaba con SYS-016; 1.5 sigue sin serlo. Y changeset status no lleva id
  // (su tabla decia que si y SP_CHANGESET_ID que no)
  Dime('delphi_read', ['path', Notes, 'fromline', 1.0, 'toline', 1.0]);
  // y LEE: un -32602 de protocolo no lleva SYS-016 y pasaba (revisor de baterias)
  Check('E173 fromline=1.0 se acepta como entero (era SYS-016)', not Fallo(T) and not Negada and
    not Es(T, SR_SYS_PARAM_VALUE_FMT) and T.Contains('First line.'), Copy(T, 1, 200));
  Dime('delphi_read', ['path', Notes, 'fromline', 1.5]);
  Check('E173 ...y 1.5 sigue siendo SYS-016', Negada and Es(T, SR_SYS_PARAM_VALUE_FMT), Copy(T, 1, 200));
  var C173 := Lote;
  Dime('delphi_changeset', ['command', 'status', 'id', C173]);
  Check('E173 changeset status con id: no va con el comando (su tabla lo admitia)', Negada and
    Es(T, SR_CHANGESET_NO_VA_CON_COMANDO_FMT), Copy(T, 1, 200));
  Suelta(C173);
  // E174 una ruta mas larga que MAX_PATH menos el sufijo del escritor: GUARD-028 a la entrada, sin fichero ni carpetas (era
  // SYS-009 INTERNAL "Cannot create file" con las carpetas ya creadas); LEERLA sigue valiendo
  var D174 := Jaula + '\e174';
  // 250 caracteres justos: mas de 232 (no se escribe) y menos de 260 (se lee)
  var P174 := D174 + '\' + StringOfChar('x', (250 - Length(D174)) - 7) + '\f.txt';
  Rechazo(Format('E174 crear en una ruta de %d caracteres: GUARD-028 (era SYS-009 INTERNAL)', [Length(P174)]),
    'delphi_textedit', ['path', P174, 'create', True, 'content', 'x'], 'INVALID_PARAM', SR_GUARD_RUTA_LARGA_FMT);
  Check('E174 ...y no deja carpetas por el camino', not Existe(D174), D174);
  CreaCarpeta(ExtractFileDir(P174));
  EscribeDos(P174, 'largo'#10);
  Dime('delphi_read', ['path', P174]);
  Check('E174 ...leer una ruta larga sigue valiendo', not Negada and T.Contains('largo'), Copy(T, 1, 200));
  Dime('delphi_textedit', ['path', P174, 'old', 'largo', 'new', 'corto']);
  Check('E174 ...editarla: GUARD-028, sin tocarla', Negada and Abre(T, SR_GUARD_RUTA_LARGA_FMT) and
    (Texto(P174) = 'largo'#10), Copy(T, 1, 200));
  // E175 la negativa de una tool exenta del enmascarado (textedit) que CITA lineas del disco: las lineas citadas van tal cual
  // (con su D:\), lo demas de la negativa enmascarado. Una pista enmascarada no servia de ancla
  var D175 := Jaula + '\e175';
  CreaCarpeta(D175);
  var P175 := D175 + '\rutas.txt';
  Escribe(P175, '''
    uno
    x := 'D:\Datos\algo.txt';
    tres

    ''');
  Dime('delphi_textedit', ['path', P175, 'old', '''D:\Datos', 'new', 'y']);
  Check('E175 la pista EDIT-095 cita la linea con su D:\ sin enmascarar', Negada and Es(T, SN_ANCLA_CONTIENEN) and
    T.Contains('2|x := ''D:\Datos\algo.txt'';') and not T.Contains('srvd:\Datos'), Copy(T, 1, 300));
  // E176 git: las tablas de "lo que no va" por SUBcomando (stash list con message, worktree list con path): eran por comando
  Rechazo('E176 git stash list con message: no va con el subcomando', 'delphi_git',
    ['command', 'stash', 'action', 'list', 'repo', Norepo, 'message', 'x'], 'INVALID_PARAM', SR_GIT_NO_VA_CON_COMANDO_FMT);
  Rechazo('E176 git worktree list con path: no va con el subcomando', 'delphi_git',
    ['command', 'worktree', 'action', 'list', 'repo', Norepo, 'path', Notes], 'INVALID_PARAM', SR_GIT_NO_VA_CON_COMANDO_FMT);
  // E174b la regla de la ruta larga NO abre la jaula: una ruta larga FUERA de las raices sigue negada al leer, listar y
  // descargar (la 1.7.2 la servia: GUARD-028 salia de PathDenied antes de la jaula y la lectura lo perdonaba; undecima
  // revision, r11a/r11c)
  var F174 := Base + '\fuera174';
  var P174b := F174 + '\' + StringOfChar('x', (250 - Length(F174)) - 7) + '\f.txt';
  CreaCarpeta(ExtractFileDir(P174b));
  EscribeDos(P174b, 'SECRETO fuera de la jaula'#10);
  Dime('delphi_read', ['path', P174b]);
  Check('E174b leer una ruta LARGA fuera de la jaula: GUARD-002, no el contenido', Negada and
    Abre(T, SR_JAIL_FMT) and not T.Contains('SECRETO'), Copy(T, 1, 200));
  Dime('delphi_list', ['root', ExtractFileDir(P174b), 'pattern', '*.txt']);
  Check('E174b ...ni se lista', Negada and Abre(T, SR_JAIL_FMT), Copy(T, 1, 200));
  Baja(P174b);
  Check('E174b .../files tampoco la sirve (403 GUARD-002)', (Code = 403) and Es(DeUtf8(B), SR_JAIL_FMT) and
    not B.Contains('SECRETO'), Format('%s %s', [Code.ToString, Copy(B, 1, 160)]));
  // E174c ...y las rutas que el servidor COMPONE (la copia de la papelera, la carpeta del dia) no se miden con el tope del
  // escritor: un delete a 200 y un edit a 215 caracteres siguen yendo (la 1.7.2 los negaba desde 191)
  var D174c := Jaula + '\e174c';
  var P174c := D174c + '\' + StringOfChar('y', (200 - Length(D174c)) - 7) + '\b.txt';
  CreaCarpeta(ExtractFileDir(P174c));
  EscribeDos(P174c, 'b'#10);
  Dime('delphi_delete', ['path', P174c]);
  Check(Format('E174c borrar un fichero de %d caracteres va (su copia en la papelera pasa de 232)', [Length(P174c)]),
    not Negada and not Existe(P174c), Copy(T, 1, 200));
  var P174d := D174c + '\' + StringOfChar('z', (215 - Length(D174c)) - 7) + '\a.txt';
  CreaCarpeta(ExtractFileDir(P174d));
  Escribe(P174d, 'uno'#10);
  Dime('delphi_textedit', ['path', P174d, 'old', 'uno', 'new', 'dos']);
  Check(Format('E174c editar un fichero de %d caracteres va (la carpeta del dia pasa de 232)', [Length(P174d)]),
    not Negada and (Texto(P174d) = 'dos'#10), Copy(T, 1, 200));
  // E177 una unit que se NOMBRA a si misma (un comentario "UMv") y la listan DOS proyectos, el segundo +R: nacio con el re-
  // apuntado (el rename del primero reescribia la unit por segunda vez y, si el segundo fallaba, el deshacer dejaba la unit
  // vieja con la cabecera nueva; undecima revision, r11a H3). Desde V19: MOVED, la unit byte a byte (cabecera y comentario) y
  // los proyectos como estaban
  var D177 := Jaula + '\e177';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pq', 'dir', D177]);
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pr', 'dir', D177]);
  var DPQ := D177 + '\Pq.dproj';
  var Dpr177 := D177 + '\Pr.dproj';
  Dime('delphi_create', ['kind', 'unit', 'name', 'UMv', 'project', DPQ, 'content', '''
    unit UMv;

    { UMv: helpers; see UMv.Foo }

    interface

    implementation

    end.

    ''']);
  var U177 := D177 + '\UMv.pas';
  Llama('delphi_config', ['command', 'add-unit', 'project', Dpr177, 'path', U177]);
  var Proy177: TArray<string> := [D177 + '\Pq.dpr', DPQ, D177 + '\Pr.dpr', Dpr177];
  var Ant177 := Cada([U177] + Proy177, function(F: string): string
    begin
      Result := Crudo(F);
    end);
  Check('E177 fixture: la unit se nombra a si misma y la listan dos proyectos', Ant177[0].Contains('see UMv.Foo') and
    Ant177[3].Contains('UMv'), Copy(Ant177[0], 1, 80));
  var N177 := D177 + '\UMw.pas';
  SoloLectura(Dpr177, True);
  try
    Dime('delphi_move', ['path', U177, 'dest', N177]);
  finally
    SoloLectura(Dpr177, False);
  end;
  Check('E177 el segundo proyecto +R: MOVED, la unit BYTE A BYTE (cabecera y comentario) y los proyectos como estaban',
    Abre(T, SK_MOVE_MOVIDO_FMT) and not Existe(U177) and Existe(N177) and
    Iguales(Cada([N177] + Proy177, function(F: string): string
    begin
      Result := Crudo(F);
    end), Ant177), Format('%s | %s', [Cola(T, 400), Repr((if Existe(N177) then Copy(Crudo(N177), 1, 60) else ''))]));
  // E77 una tanda y un changeset que no cambian nada lo DICEN: contestaban APPLIED / COMMIT COMPLETE prometiendo copias que no
  // existian
  var SIN := Jaula + '\e77';
  CreaCarpeta(SIN);
  var T77 := SIN + '\igual.txt';
  Escribe(T77, 'uno'#10'dos'#10);
  Dime('delphi_textedit', ['path', T77, 'edits',
    EnJson(Lista([Obj(['old', 'uno', 'new', 'uno']), Obj(['old', 'dos', 'new', 'dos'])]))]);
  Check('E77 tanda en la que nada cambia: UNCHANGED y sin papelera', not Negada and
    Abre(T, SN_PATCH_EDITS_SIN_CAMBIOS_FMT) and not Existe(SIN + '\' + PAPELERA), Copy(T, 1, 200));
  Dime('delphi_textedit', ['path', T77, 'fragment', 'no', 'new', 'no', 'atline', 1]);
  Check('E77 ...y fragment == new: la misma nota (era un error EDIT-009)', not Negada and
    Abre(T, SN_EDIT_SIN_CAMBIOS_FMT), Copy(T, 1, 200));
  var Cid := Lote;
  Apila(Cid, 'edit', ['path', T77, 'old', 'uno', 'new', 'uno']);
  Ensaya(Cid);
  Aplica(Cid);
  Check('E77 ...y un changeset que no cambia nada: UNCHANGED', not Negada and
    Abre(T, SN_CHANGESET_SIN_CAMBIOS_FMT) and not Existe(SIN + '\' + PAPELERA), Copy(T, 1, 200));
end;

{ E127 y E7. }
procedure TResultados.MideAlFinal;
begin
  // E127 la sesion que se cierra para hacer sitio lo dice (SYS-033): decia "el servidor se reinicio". Al final: se lleva
  // tambien la de la bateria
  var Tope := EnteroDelFuente('Server/Lsp.Identidad.pas', 'SESIONES_MAX');
  var Primera := SesionNueva('e127-primera');
  for var I := 0 to Tope + 4 - 1 do
    SesionNueva(Format('e127-%d', [I]));
  Contesta(PostSuelto(Cli.Url, EnJson(Obj(['jsonrpc', '2.0', 'id', 51, 'method', 'tools/list'])), TOK,
    Primera, 'application/json'));
  Check(Format('E127 una sesion cerrada para hacer sitio (%d): 404 SYS-033', [Tope]), (Primera <> '') and (Code = 404) and
    Es(B, SR_SESSION_EXPULSADA_FMT), Format('%s %s', [Code.ToString, Copy(B, 1, 200)]));
  // un segundo servidor al MISMO puerto que el que ya escucha
  var Segundo := Ejecuta([Exe, '--http', Port.ToString], ExtractFileDir(Exe), nil, 60);
  var Err := Segundo.Texto;
  Check('E7 un puerto ocupado dice cual, por que y que hacer (issue #5)', (Segundo.Codigo <> 0) and
    Err.Contains(Format('port %d', [Port])) and Err.Contains('already in use') and Err.Contains('Port='), Cola(Err, 400));
end;

initialization
  Apunta('resultados', 'test_resultados', TResultados);

end.
