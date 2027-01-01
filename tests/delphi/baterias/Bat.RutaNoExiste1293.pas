unit Bat.RutaNoExiste1293;

{ Una ruta que el agente nombra y no existe: TODOS los "no existe" dicen como seguir, con UN texto
  (SF_RUTA_NO_EXISTE_SALIDA, Lsp.Texts) - A2 de la 1.29.3, C4/W3 de la 1.29.2.

  Medido en el state.db de Hermes (solo lectura, hq_friccion.py): desde la candidata (17-nov 22:48), tras un
  WS-008 ("... does not exist: there is no folder and no file with that path.") necesito dos intentos o mas la
  mitad de las veces, y tras un LSP-011 (el unico que decia "delphi_list root=<folder> shows what is really there,
  and delphi_search finds it by content") casi siempre acerto a la primera. Habia ~25 textos de "no existe", cada
  uno con su frase.

    R0 LA regla del catalogo (gramatica PROPIA, declarada aqui: no hay juez que diga que texto nombra una ruta):
       toda constante NOT_FOUND con "<%s> does not exist" / "does not exist: %s" / "not found: %s" lleva la salida
       entera, salvo las EXCEPCIONES de abajo, cada una con su motivo. Una nueva que nazca sin ella falla aqui
    R1 ...y el comprobador sabe fallar: una constante plantada sin la salida sale, una con ella no
    R2-R8 en vivo, una ruta que no existe en search (WS-008), list, edit, edits (EDIT-027), textedit (TEXT-007),
       designer y git (GIT-026): la respuesta trae la salida (ROJOS contra el build sin A2)
    R9 control: delphi_read (LSP-011), que ya la decia, la sigue diciendo igual

  De tests\python\test_ruta_no_existe_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts, FormRender.Textos;

type
  TRutaNoExiste1293 = class(TPrueba)
  strict private
    Excepciones: TJson;
    NOExiste: string;
    Salida: string;
    function SinSalida(const Cat: TJson): TArray<string>;
    function Lleva(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TRutaNoExiste1293.SinSalida(const Cat: TJson): TArray<string>;
begin
  Result := Ordena(LosQue(Cat.Textos, function(const N: string): Boolean
begin
  Result := Cat.Debe(N).Trae('NOT_FOUND]') and TRegEx.Match(Cat.Debe(N).Txt, NOExiste).Success and
    not Cat.Debe(N).Trae(Salida) and not Excepciones.Trae(N);
end));
end;

function TRutaNoExiste1293.Lleva(const R: string): Boolean;
begin
  Result := R.Replace('\"', '"').Contains(Salida) and (Resultado(R) = 'NOT_FOUND');
end;

procedure TRutaNoExiste1293.Mide;
var
  R: string;
begin
  // los "no existe" que NO llevan la salida, y por que (si una deja de serlo, sale de aqui)
  Excepciones := Dic(['SR_BUILD_DPROJ_NO_EXISTE_FMT', 'su salida propia: delphi_projects lista los .dproj de las raices',
    'SR_CFG_NO_EXISTE_NO_PUDO_GENERAR_FMT', 'el .deployproj que el servidor intento generar: no lo nombra el agente',
    'SR_CHANGESET_VIRT_MISSING_FMT', 'su salida propia: el orden de las operaciones del mismo lote',
    'SR_CONFIG_DEPLOY_MISSING_FMT', 'su salida propia: delphi_list en la zona de librerias', 'SR_CONFIG_PATH_MISSING_FMT',
    'su salida propia: delphi_list en la zona de librerias', 'SR_GRUPO_SIN_DPROJ_FMT',
    'su salida propia: un proyecto entra en un grupo por su .dproj', 'SR_JOB_NO_EXISTE_FMT',
    'una ruta del DESTINO (lanzador): delphi_list no la ve', 'SR_PASERVER_NO_PROFILE_FMT', 'un perfil, no una ruta',
    'SR_PROFILE_NO_EXISTE_FMT', 'un perfil, no una ruta', 'SR_PROJECTS_NO_ROOT_FMT',
    'su salida propia: delphi_workspace dice las carpetas reales', 'SR_RENDER_NO_EXISTE_FMT',
    'del renderizador, con la ruta que le da el servidor', 'SR_STYLES_MISSING_FMT',
    'su salida propia: delphi_list pattern=*.style', 'SR_SYS_METODO_NO_EXISTE_FMT', 'un metodo del protocolo, no una ruta',
    'SR_SYS_RECURSO_NO_EXISTE_FMT', 'un recurso del protocolo, no una ruta', 'SR_SYS_TOOL_NOT_FOUND_FMT', 'una tool, no una ruta',
    'SR_TEST_CONFIG_FMT', 'una configuracion, no una ruta', 'SR_VAULT_NOTA_EXISTE_FMT', 'una nota del vault: delphi_list no la ve',
    'SR_VAULT_NOTA_EXISTE_VAULT_APPEND_FMT', 'una nota del vault: delphi_list no la ve',
    'SR_VAULT_NOTA_EXISTE_VAULT_LOCALIZALA_FMT', 'una nota del vault: su salida propia, vault_search',
    'SR_VAULT_PROMPT_NO_EXISTE_FMT', 'un prompt del vault, no una ruta', 'SR_VAULT_SUBCARPETA_NO_EXISTE_FMT',
    'una carpeta del vault: delphi_list no la ve']);
  NOExiste := '%s[^.:'']{0,14}does not exist|does not exist: %s|not found: %s';
  Salida := SF_RUTA_NO_EXISTE_SALIDA.Trim;
  var Faltan := SinSalida(Catalogo);
  Check('R0 todo "no existe" de una ruta lleva la salida, salvo las excepciones declaradas', Faltan = nil, Junta(Faltan));
  var Sobran := Ordena(LosQue(Excepciones.Textos, function(const N: string): Boolean
begin
  Result := not Catalogo.Trae(N) or Catalogo[N].Trae(Salida);
end));
  Check('R0b ...y ninguna excepcion sobra (ya no existe, o ya lleva la salida)', Sobran = nil, Junta(Sobran));
  var Plantado := Dic(['SR_A_FMT', '[X-1 NOT_FOUND] %s does not exist.', 'SR_B_FMT', '[X-2 NOT_FOUND] %s does not exist.' +
    ' ' + Salida, 'SR_C_FMT', '[X-3 NOT_FOUND] Directory not found: %s']);
  Check('R1 el comprobador sabe fallar: las plantadas sin la salida salen, la que la lleva no',
    Iguales(SinSalida(Plantado), ['SR_A_FMT', 'SR_C_FMT']), Junta(SinSalida(Plantado)));
  var Nada := Jaula + '\NoEsta';
  Arranca;
  var LosNombre1: TArray<string> := ['R2 delphi_search root que no existe (WS-008)', 'R3 delphi_list root que no existe',
    'R4 delphi_edit de un .pas que no existe', 'R5 delphi_edit edits de un .pas que no existe (EDIT-027)',
    'R6 delphi_textedit de un .txt que no existe (TEXT-007)', 'R7 delphi_designer tree de un .fmx que no existe',
    'R8 delphi_git status de una carpeta que no existe (GIT-026)'];
  var LosTool1: TArray<string> := ['delphi_search', 'delphi_list', 'delphi_edit', 'delphi_edit', 'delphi_textedit',
    'delphi_designer', 'delphi_git'];
  var LosArgs1: TArray<TJson> := [Dic(['root', Nada, 'query', 'x']), Dic(['root', Nada]),
    Dic(['path', Nada + '\U.pas', 'old', 'a', 'new', 'b']),
    Dic(['path', Nada + '\U.pas', 'edits', Lista([Obj(['old', 'a', 'new', 'b'])])]),
    Dic(['path', Nada + '\a.txt', 'old', 'a', 'new', 'b']), Dic(['command', 'tree', 'path', Nada + '\F.fmx']),
    Dic(['command', 'status', 'repo', Nada])];
  for var N1 := 0 to 6 do
  begin
    var Nombre := LosNombre1[N1];
    var Tool := LosTool1[N1];
    var Args := LosArgs1[N1];
    R := Llama(Tool, Con(Args, []));
    Check(Nombre + ': NOT_FOUND con la salida (ROJO sin A2)', Lleva(R), Copy(R, 1, 400));
  end;
  R := Llama('delphi_read', ['path', Nada + '\U.pas']);
  Check('R9 control: delphi_read (LSP-011) la sigue diciendo', Es(R, SR_LSP_NO_FILE_FMT) and Lleva(R), Copy(R, 1, 400));
end;

initialization
  Apunta('ruta_no_existe_1293', 'una ruta que no existe dice como seguir 1.29.3 (A2)', TRutaNoExiste1293);

end.
