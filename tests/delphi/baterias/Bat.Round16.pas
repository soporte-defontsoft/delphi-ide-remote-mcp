unit Bat.Round16;

{ E2E battery for v0.77.0-beta - hermes' release audit P1.5: compact outputs.

  Measured walls (hermes, 2026-08-26, live runtime over a real project):
  `delphi_config view` answered 11.7k chars and `delphi_symbols` 37.5k chars for
  a 912-line unit - a small model drowned before doing anything. Now:

    - delphi_config view defaults to a SUMMARY (framework, configurations,
      enabled platforms, counts) and `section=platforms|searchpaths|deploy|
      units|all` brings each detail on demand.
    - delphi_symbols on a FILE: big trees answer with a compact skeleton
      (mode summary, auto above 6k chars of full tree), `mode=full` keeps the
      old complete tree, and `filter=name` finds symbols without the tree.

    C1..C7  config sections
    S1..S5  symbols modes and filter

  De tests\python\test_round16.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRound16 = class(TPrueba)
  strict private
    function UnidadGrande(N: Integer = 60): string;
    function Jload(const S: string): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound16.SitioDelExe: string;
begin
  Result := '';
end;

{ Una unidad GRANDE con la forma de una de verdad: rutinas con su nota, valores por defecto, const/out, constantes de array, un enumerado, un record y clases con metodos y propiedades; PathDenied y ReadPathDenied para el filtro de S4; NINGUNA sobrecarga (LSP-022, la nota de S1). }
function TRound16.UnidadGrande(N: Integer = 60): string;
var
  M: Integer;
begin
  var I: TArray<string> := ['unit Big;', '', '{ Unidad GRANDE generada por test_round16: la forma de una de verdad, sin',
    '  depender de ninguna (ver la nota de S1). }', '', 'interface', '', 'type',
    '  TMotivo = (moNinguno, moFuera, moLectura, moEnlace, moAnomalia);', '', '  TPar = record', '    Nombre: string;',
    '    Valor: Integer;', '  end;', ''];
  var Im: TArray<string> := nil;
  for var C := 0 to 2 do
  begin
    I := I + [Format('  { La familia %d: un objeto con estado, metodos y propiedades. }', [C]),
      Format('  TFamilia%d = class', [C]), '  private', '    FNombre: string;', '    FCuenta: Integer;',
      '    function GetActivo: Boolean;', '  public',
      Format('    constructor Create(const ANombre: string; ACuenta: Integer = %d);', [C + 1])];
    for M := 0 to 5 do
      I := I + [Format('    function Paso%d(const AValor: string; ATope: Integer = %d): string;', [M, 10 * M + C])];
    I := I + ['    property Nombre: string read FNombre write FNombre;', '    property Cuenta: Integer read FCuenta;',
      '    property Activo: Boolean read GetActivo;', '  end;', ''];
    Im := Im + [Format('constructor TFamilia%d.Create(const ANombre: string; ACuenta: Integer);', [C]), 'begin',
      '  inherited Create;', '  FNombre := ANombre;', '  FCuenta := ACuenta;', 'end;', '',
      Format('function TFamilia%d.GetActivo: Boolean;', [C]), 'begin', '  Result := FCuenta > 0;', 'end;', ''];
    for M := 0 to 5 do
      Im := Im + [Format('function TFamilia%d.Paso%d(const AValor: string; ATope: Integer): string;', [C, M]), 'begin',
        '  if Length(AValor) > ATope then', '    Result := Copy(AValor, 1, ATope)', '  else',
        '    Result := AValor + FNombre;', 'end;', ''];
  end;
  I := I + ['const', '  NOMBRES: array [0 .. 4] of string = (''uno'', ''dos'', ''tres'', ''cuatro'', ''cinco'');',
    '  TOPE_MAXIMO = 4096;', '', '{ La puerta: '''' si se permite, o el motivo de la negativa. }',
    'function PathDenied(const APath: string; AEscribe: Boolean = True): string;', '{ La misma puerta para leer. }',
    'function ReadPathDenied(const APath: string; APermiteGit: Boolean = False): string;'];
  Im := Im + ['function PathDenied(const APath: string; AEscribe: Boolean): string;', 'begin', '  if APath = '''' then',
    '    Exit(''vacia'');', '  Result := '''';', 'end;', '',
    'function ReadPathDenied(const APath: string; APermiteGit: Boolean): string;', 'begin',
    '  Result := PathDenied(APath, False);', 'end;', ''];
  for var K := 0 to N - 1 do
  begin
    I := I + [Format('{ La rutina %d: hace una cosa con su entrada y devuelve el resultado; los', [K]),
      '  valores por defecto viajan en la declaracion. }',
      Format('function Rutina%d(const AEntrada: string; ATope: Integer = %d;', [K, K + 1]),
      '  const ASeparador: string = '';''; out AMotivo: TMotivo): string;'];
    Im := Im + [Format('function Rutina%d(const AEntrada: string; ATope: Integer;', [K]),
      '  const ASeparador: string; out AMotivo: TMotivo): string;', 'var', '  Trozos: TArray<string>;', 'begin',
      '  AMotivo := moNinguno;', '  Trozos := AEntrada.Split([ASeparador]);', '  if Length(Trozos) > ATope then', '  begin',
      '    AMotivo := moFuera;', '    Exit('''');', '  end;', '  Result := string.Join(''|'', Trozos);', 'end;', ''];
  end;
  Result := string.Join(#10, I + ['', 'implementation', '', 'uses', '  System.SysUtils;', ''] + Im + ['end.', '']);
end;

function TRound16.Jload(const S: string): TJson;
begin
  try
    Exit(TJson.Cargado(S));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TRound16.Mide;
begin
  // a big unit for the symbols wall (typ. >30k chars of full tree), GENERATED here since 9-oct-2026 (why: the note of S1,
  // below)
  EscribeDos(Base + '\Big.pas', UnidadGrande);
  EscribeDos(Base + '\Small.pas', '''
    unit Small;
    interface
    procedure Uno;
    implementation
    procedure Uno;
    begin
    end;
    end.

    ''');
  // S6: la unidad minima medida el 8-oct-2026 (vault, decisions/delphilsp- sobrecargas-sin-proyecto): dos sobrecargas de igual
  // aridad que solo difieren en TArray<string> frente a string. Fuera de un proyecto el motor revienta (-32603); en una raiz
  // SUYA, sin .dproj por encima (FindDproj sube hasta el borde de la jaula)
  var Suelta := OtraCarpeta('round16-suelta');
  var Umini := string.Join(#10, ['unit UMini;', '', 'interface', '',
    'function WalkFiles(const ADir: string; const AMasks: TArray<string>;',
    '  AConPapelera: Boolean = False): TArray<string>; overload;', 'function WalkFiles(const ADir, AMask: string;',
    '  AConPapelera: Boolean = False): TArray<string>; overload;', '', 'implementation', '',
    'function WalkFiles(const ADir: string; const AMasks: TArray<string>;', '  AConPapelera: Boolean): TArray<string>;',
    'begin', '  Result := nil;', 'end;', '', 'function WalkFiles(const ADir, AMask: string;',
    '  AConPapelera: Boolean): TArray<string>;', 'begin',
    '  Result := WalkFiles(ADir, TArray<string>.Create(AMask), AConPapelera);', 'end;', '', 'end.', '']);
  EscribeDos(Suelta + '\UMini.pas', Umini);
  Arranca(['DELPHI_MCP_ROOTS=' + Base + ';' + Suelta]);
  Sleep(300);
  // config sections
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'SecCfg', 'dir', Base]);
  Check('scaffold para config', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Dproj := Ficheros(Base, 'SecCfg.dproj', True)[0];
  var Rsum := Llama('delphi_config', ['project', Dproj]);
  var J := Jload(Rsum);
  Check('C1 view por defecto = summary (marco, configs, plataformas, counts)', J['frameworkType'].Hay and
    J.Trae('configurations') and J.Trae('platformsEnabled') and J.Trae('counts') and J.Trae('sections'), Copy(Rsum, 1, 300));
  Check('C1 el summary NO arrastra el detalle (ni units ni searchPaths ni platforms)', not J.Trae('units') and
    not J.Trae('searchPaths') and not J.Trae('platforms'), Junta(J.Textos));
  J := Jload(Llama('delphi_config', ['project', Dproj, 'section', 'units']));
  Check('C2 section=units trae las units y solo eso', J['units'].EsLista and not J.Trae('counts') and
    not J.Trae('searchPaths'), Junta(J.Textos));
  J := Jload(Llama('delphi_config', ['project', Dproj, 'section', 'platforms']));
  Check('C3 section=platforms trae el detalle por plataforma', J['platforms'].EsLista and
    Todos(J.Debe('platforms').Textos, function(const P: string): Boolean
begin
  Result := P.Contains('enabled') and P.Contains('canTarget');
end), Junta(J.Textos));
  // hermes' blind eval (v0.79): one merged flag asked two questions and a small model heard "a Build needs a profile". Now two
  // names, two questions.
  Check('C3b needsSDKForBuild y needsProfileForDeploy sustituyen al flag mezclado', J['platforms'].Algo and
    Todos(J.Debe('platforms').Textos, function(const P: string): Boolean
begin
  Result := P.Contains('needsSDKForBuild') and P.Contains('needsProfileForDeploy') and not P.Contains('needsRemoteProfile');
end), J['platforms'].Debe('[0]').Txt);
  J := Jload(Llama('delphi_config', ['project', Dproj, 'section', 'searchpaths']));
  Check('C4 section=searchpaths responde su area', J.Trae('searchPaths') or J.Trae('searchPathsNote'), Junta(J.Textos));
  var Rall := Llama('delphi_config', ['project', Dproj, 'section', 'all']);
  J := Jload(Rall);
  Check('C5 section=all lo trae todo junto (la vista antigua)', J.Trae('units') and J.Trae('platforms') and
    (J.Trae('searchPaths') or J.Trae('searchPathsNote')) and J['frameworkType'].Hay, Junta(J.Textos));
  Check('C6 el summary pesa bastante menos que all', Length(Rsum) < Length(Rall), Dice([Length(Rsum), Length(Rall)]));
  R := Llama('delphi_config', ['project', Dproj, 'section', 'Marte']);
  Check('C7 section invalida se rechaza con la lista', MatchStr(Resultado(R), ['INVALID_PARAM', 'NOT_FOUND']) and
    Es(R, SR_CFG_SECTION_DEBE_SER_SUMMARY) and R.Contains('summary') and R.Contains('units'), R);
  // symbols modes
  var Big := Base + '\Big.pas';
  var Small := Base + '\Small.pas';
  var Rbig := Llama('delphi_symbols', ['path', Big]);
  J := Jload(Rbig);
  Check('S1 arbol grande por defecto = summary compacto con secciones', (J['mode'].Txt = 'summary') and
    J['sections'].EsLista and (J['totalSymbols'].Num(0) > 50) and J.Trae('autoNote'), Copy(Rbig, 1, 260));
  // the fixture was Lsp.Guard.pas itself and grew with the server (a frozen copy on 8-oct-2026, a GENERATED unit since 9-oct,
  // see below): compact relative to a ceiling, not to a size. El techo subio de 12k a 14k el 2026-09-20, A PROPOSITO y medido:
  // desde la v1.0.7 el resumen da la declaracion REAL del fuente en vez de la firma que renderiza DelphiLSP, que se come los
  // valores por defecto y los rangos de los arrays. La verdad es mas larga. Medido sobre Lsp.Guard.pas: 11.9k antes, 17.3k sin
  // acotar, 12.9k con el tope de 110 por etiqueta y sin el ';' final. O sea que decir la verdad cuesta un 7%, y el arbol
  // completo sigue pasando de 38k. No se sube el techo para callar el fallo: se sube porque el trato cambio y este es su
  // precio. Y de 14k a 16k el 2026-09-21, por un motivo distinto: esta vez no cambio el trato sino el FIXTURE. Lsp.Guard
  // crecio de verdad con la auditoria (TMotivoVeto y PathDenied con motivo, BorraArbol, la purga con instancia unica). Medido:
  // 14.198 justo despues. El margen es para que la unidad respire sin que cada release toque este numero. Y de 16k a 18k el
  // 2026-09-25, por el mismo motivo que la anterior: el FIXTURE crecio de verdad. ReadOnlyRoots (WorkspaceReadOnlyRoots,
  // ReadOnlyRootOf) y la clasificacion de git en una funcion (GitCommandIsQuery), sacada de ToolCallDenied para que la
  // compartan la credencial de solo lectura y los proyectos de referencia. Medido: 16.163. Y el 2026-09-25 (noche), a
  // PROPORCION: el techo fijo se quedo corto por tercera vez por el mismo motivo - el fixture es Lsp.Guard y crece con la
  // puerta (MueveArbol y compania: 18.370). Un numero que hay que subir cada vez que la unidad crece no mide nada. Lo que
  // importa es que el resumen sea COMPACTO frente al arbol completo, y eso no depende del tamano de la unidad. Medido ese dia:
  // 18.210 frente a 111.608 (16%). Techo: 25%. (David: 'la proporcion, adelante'.) Y el 2026-10-08, CONGELADO: la proporcion
  // habia subido EN SILENCIO del 16% al 24,3% desde la 1.13.0 (el arbol completo adelgazo: el selectionRange igual al range ya
  // no viaja), y la limpieza de la 1.18.0 la llevo al 25,2% sacando cuerpos de Lsp.Guard: el check medía DOS cosas,
  // delphi_symbols y la forma de la unidad. Ese dia el fixture paso a ser una COPIA en fichero del Lsp.Guard.pas del commit
  // 6544a95 (base 24,3%, techo 30%). Y el 2026-10-09, GENERADO: la copia congelada era una segunda casa del codigo de la jaula
  // dentro del repo (salia en cada delphi_search y habia que vigilarla), y lo que S1 necesita no es Lsp.Guard sino una unidad
  // GRANDE con la forma de una de verdad. unidad_grande() la escribe aqui, como Small.pas, y es determinista: 200 simbolos.
  // Base medida el 8 y el 9-oct-2026 con el exe de la rama de la 1.18.0 (dice 1.17.0): 17.627 frente a 64.340 = 27,4%. Techo:
  // 30% (David: '30 y asi revisamos si rojo'): un rojo es una alarma para mirar la forma de la respuesta, no un numero que se
  // sube. Lo que S1 tiene AL LADO cuenta: Big.pas comparte carpeta con el SecCfg.dproj que crea el scaffold de C1, y DelphiLSP
  // sin proyecto revienta (LSP-022) con una unidad que tenga dos sobrecargas de igual aridad que solo difieren en
  // TArray<string> frente a string; con proyecto la lee (medido el 8-oct: vault, decisions/delphilsp-sobrecargas-sin-
  // proyecto-2026-10-08). El Guard de la v1.17.0 las tenia (WalkFiles): por eso S1 paso en verde de la 1.13.1 a la 1.17.0 sin
  // declararlo. La unidad generada NO lleva sobrecargas, y aun asi sola, sin el .dproj al lado, la respuesta lleva LSP-021
  // detras del JSON y S1 y S4 no la leen: el SecCfg.dproj es parte de la medida. Quien cambie unidad_grande() la mide SOLA y
  // junto al .dproj antes de fiarse de S1, y pone aqui la base nueva.
  var Rfull := Llama('delphi_symbols', ['path', Big, 'mode', 'full']);
  Check('S1 y de verdad es compacto (el resumen pesa < 30% del arbol completo; base del generado 27,4%)',
    (Length(Rfull) > 0) and (Length(Rbig) < 0.3 * Length(Rfull)), Dice([Length(Rbig), Length(Rfull)]));
  // 1.13.0: el selectionRange igual al range ya no viaja (revisor de tokens); el rango, si
  Check('S2 mode=full conserva el arbol completo con rangos', Rfull.TrimLeft.StartsWith('[') and Rfull.Contains('"range"') and
    (Length(Rfull) > 20000), IntToStr(Length(Rfull)));
  // hermes (2026-08-26): full must stay byte-stable on an unchanged unit - the compaction is additive, never a rewrite of the
  // full tree.
  var Rfull2 := Llama('delphi_symbols', ['path', Big, 'mode', 'full']);
  Check('S2b mode=full es byte-estable sobre una unit invariante', Rfull2 = Rfull, Dice([Length(Rfull), Length(Rfull2)]));
  var Rsmall := Llama('delphi_symbols', ['path', Small]);
  Check('S3 un arbol pequeno sigue viniendo entero sin pedirlo', Rsmall.TrimLeft.StartsWith('[') and
    Rsmall.Contains('"range"'), Copy(Rsmall, 1, 200));
  J := Jload(Llama('delphi_symbols', ['path', Big, 'filter', 'pathdenied']));
  var Ms := J['matches'];
  Check('S4 filter encuentra el simbolo con kind, linea y contenedor', (J['total'].Num(0) >= 2) and Ms.Algo and
    Todos(Ms.Lista, function(const M: TJson): Boolean
begin
  Result := M.Debe('name').Txt.ToLower.Contains('pathdenied') and M.Trae('line');
end) and Alguno(Ms.Textos, function(const M: string): Boolean
begin
  Result := M.Contains('in');
end), Copy(J.Txt, 1, 260));
  R := Llama('delphi_symbols', ['path', Big, 'mode', 'arbol']);
  Check('S5 mode invalido se rechaza explicando los validos', MatchStr(Resultado(R), ['INVALID_PARAM', 'NOT_FOUND']) and
    Es(R, SR_LSP_MODE_DEBE_SER_SUMMARY) and R.Contains('summary') and R.Contains('full'), R);
  // S6 la unidad minima SIN proyecto se lee: sin NINGUNOS ajustes el motor revienta con ella (-32603), y desde el 24-dic-2026
  // (1.38) recibe los de una unidad sin proyecto. Hasta entonces se media que el error lo explicase (LSP-036)
  R := Llama('delphi_symbols', ['path', Suelta + '\UMini.pas']);
  Check('S6 una unidad sin proyecto se lee entera, y dice que ningun proyecto la compila (LSP-021)',
    (Veces('WalkFiles', R) >= 4) and not Es(R, SR_LSP_ERROR_FMT) and Es(R, SN_LSP_NO_SETTINGS_WARNING), Copy(R, 1, 300));
  EscribeDos(Base + '\UMini.pas', Umini);
  R := Llama('delphi_symbols', ['path', Base + '\UMini.pas']);
  Check('S6b junto a su .dproj la misma unidad contesta, sin LSP-022 ni LSP-036', not Es(R, SR_LSP_ERROR_FMT) and
    not Es(R, SN_LSP_HINT_SIN_PROYECTO) and R.Contains('WalkFiles'), Copy(R, 1, 300));
  Cierra(Srv);
end;

initialization
  Apunta('round16', 'round-16 battery', TRound16);

end.
