unit Bat.Round31;

{ E2E battery for v1.0.4-beta - lo que encontraron tres agentes usando el
  servidor como cliente, no testeandolo.

  El hilo comun de casi todo: el servidor contestaba "no esta ahi" cuando la
  verdad era "no es de ese tipo", y contaba cosas en vez de decirlas.

    R1  delphi_references preguntado DESDE EL CUERPO de una rutina encuentra
        sus llamadas. Una rutina Pascal tiene DOS lineas de definicion
        (declaracion adelantada e implementacion) y solo se aceptaba una: el
        flujo natural (delphi_symbols da la declaracion -> "quien la usa")
        contestaba "nadie" sobre una rutina con llamantes. Respuesta
        EQUIVOCADA, no ausente.
    R1b los descartes se LISTAN, no solo se cuentan (la descripcion de la tool
        promete que nunca se tiran en silencio)
    R2  delphi_search devuelve el texto del fichero VERBATIM - el filtro de
        salida reescribia "D:\" a "srvd:\" DENTRO de la linea, asi que un
        ancla copiada de un resultado no casaba nunca - mientras que el campo
        "path" SI sale enmascarado
    R3  delphi_build sobre algo que no es un proyecto se niega por su motivo
        real, sin inventarse una tarea <exec> ni nombrar AllowBuildScripts
    R4  delphi_read sobre una CARPETA lo dice; sobre un fichero que falta usa
        "error:" (corrige y repite), no "RECHAZADO:" (no insistas)
    R5  delphi_list sobre un FICHERO lo dice
    R6  una negativa que viaja dentro de un objeto JSON no dice "ok": true
    R6d (rondas de Hermes de la 1.31.1) la cuarentena de UPLOAD-011 no se repite en SYS-045
    R7  la coletilla del buzon no anuncia el correo de OTROS agentes

  De tests\python\test_round31.py. }

interface

implementation

uses
  System.JSON, System.Generics.Collections, System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}


{$TEXTBLOCK LF}

const
  CEBO = 'Roots=D:\Projects\App;D:\Projects\Shared';
  DPROJ_MIN = '<?xml version="1.0" encoding="utf-8"?>'#10'<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>'#10;
  TOK = 'r26';

  UNIDAD_SALUDA = '''
    unit %s;

    interface

    procedure Saluda;

    implementation

    procedure Saluda;
    begin
      Writeln(%s);
    end;

    end.

    ''';

  // (R1d) una unidad con una rutina ANIDADA y dos llamadas, en el mismo proyecto
  UANIDADA = '''
    unit UAnidada;

    interface

    procedure Externa;

    implementation

    procedure Externa;

      function Interna(A: Integer): Integer;
      begin
        Result := A + 1;
      end;

    begin
      Writeln(Interna(1));
      Writeln(Interna(2));
    end;

    end.

    ''';

  // (R1f-R1i) la homonima HERMANA de una anidada: el Ayuda de Baz, sin llamadas, y el otro overload de Interna2. El motor lleva la cabecera de cada una a
  // la rutina que la contiene: corregido solo el cursor, el gemelo salia esa rutina y la hermana se confirmaba (y rename la renombraba; revisor de version
  // de la 1.18.1)
  UHERMANAS = '''
    unit UHermanas;

    interface

    type
      TFoo = class
        procedure Bar;
        procedure Baz;
      end;

    procedure Externa2;

    implementation

    procedure TFoo.Bar;

      procedure Ayuda;
      begin
        Writeln(1);
      end;

    begin
      Ayuda;
      Ayuda;
    end;

    procedure TFoo.Baz;

      procedure Ayuda;
      begin
        Writeln(2);
      end;

    begin
    end;

    procedure Externa2;

      function Interna2(A: Integer): Integer; overload;
      begin
        Result := A;
      end;

      function Interna2(const S: string): Integer; overload;
      begin
        Result := Length(S);
      end;

    begin
      Writeln(Interna2(1));
    end;

    end.

    ''';

  // (R1j) ...y un METODO de la misma familia con el nombre de la anidada: con el gemelo en la rutina de fuera, la clase objetivo salia la del metodo que la
  // contiene, y los Ayuda de TBase y TFoo se confirmaban "via override"
  UMETODO = '''
    unit UMetodo;

    interface

    type
      TBase = class
        procedure Ayuda; virtual;
      end;

      TFoo = class(TBase)
        procedure Bar;
        procedure Ayuda; override;
      end;

    implementation

    procedure TBase.Ayuda;
    begin
    end;

    procedure TFoo.Ayuda;
    begin
    end;

    procedure TFoo.Bar;

      procedure Ayuda;
      begin
        Writeln(3);
      end;

    begin
      Ayuda;
    end;

    end.

    ''';

  // (R1l) ...con un nombre de UNA letra: el gemelo y los candidatos se preguntan uno dentro, y detras de una letra la correccion no la veia - rename
  // renombraba la Q hermana (revisor de version de la 1.18.1, segunda ronda). Con un descendiente que tiene un METODO Q: sin la correccion del gemelo, la
  // clase objetivo salia TQ y sus Q se confirmaban "via override" (revisor acotado)
  UUNALETRA = '''
    unit UUnaLetra;

    interface

    type
      TQ = class
        procedure A1;
        procedure A2;
      end;

      TQHija = class(TQ)
        procedure Q;
      end;

    var
      H: TQHija;

    implementation

    procedure TQ.A1;

      procedure Q;
      begin
        Writeln(5);
      end;

    begin
      Q;
    end;

    procedure TQ.A2;

      procedure Q;
      begin
        Writeln(6);
      end;

    begin
    end;

    procedure TQHija.Q;
    begin
      H.Q;
    end;

    end.

    ''';

  // (R1m) ...y una clase GENERICA: el lector de cabeceras no cruzaba '<T>.' y en 'function TGen<T>.Bar' tomaba TGen por el nombre: sus cabeceras salian
  // homonimas de si mismas en references de TGen (revisor de version de la 1.18.1). Y uno de DOS parametros (TDic<K, V>.Get salia homonima de si misma
  // tambien)
  UGENERICA = '''
    unit UGen;

    interface

    type
      TGen<T> = class
        function Bar: T;
        constructor Create;
      end;

      TDic<K, V> = class
        function Get(const AK: K): V;
      end;

    var
      G: TGen<Integer>;
      D: TDic<string, Integer>;

    implementation

    function TGen<T>.Bar: T;
    begin
      Result := Default(T);
    end;

    constructor TGen<T>.Create;
    begin
    end;

    function TDic<K, V>.Get(const AK: K): V;
    begin
      Result := Default(V);
    end;

    end.

    ''';

  HOMO_DPR = '''
    program Homo;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils,
      UUno in 'UUno.pas',
      UDos in 'UDos.pas',
      UAnidada in 'UAnidada.pas',
      UHermanas in 'UHermanas.pas',
      UMetodo in 'UMetodo.pas',
      UUnaLetra in 'UUnaLetra.pas',
      UGen in 'UGen.pas';

    begin
      UUno.Saluda;
      UDos.Saluda;
      UAnidada.Externa;
    end.

    ''';

  UPRB = '''
    unit UPrb;

    interface

    procedure Externa;

    implementation

    procedure Uno;
    begin
    end;

    procedure Externa;
    begin
      Uno;
      Uno;
    end;

    end.

    ''';

  PRB_DPR = '''
    program Prb;

    {$APPTYPE CONSOLE}

    uses
      UPrb in 'UPrb.pas';

    begin
      Externa;
    end.

    ''';

type
  { Una unidad del proyecto: su ruta y sus lineas. Los numeros de linea, desde 0 y como texto: asi se comparan con los de las respuestas. }
  TUnidad = record
    Ruta: string;
    Renglones: TArray<string>;
    { Las lineas que, sin su sangria, son esa; con AEntera, tal cual; y las que la llevan dentro. }
    function Las(const ALinea: string; AEntera: Boolean = False): TArray<string>;
    function Con(const ATrozo: string): TArray<string>;
    { Los argumentos para preguntar por ese nombre en esa linea, uno dentro (en el primer caracter, con 0). }
    function En(const ALinea, ANombre: string; ADentro: Integer = 1): TJSONObject;
  end;

  TRound31 = class(TPrueba)
  strict private
    Homo: string;
    function Unidad(const ANombre, ATexto: string): TUnidad;
    function Refs(const AArgs: TJSONObject): TJson;
    function Rename(const AArgs: TJSONObject; const ANuevo: string): TJson;
    procedure MideDesdeElCuerpo;
    procedure MideLosDescartes;
    procedure MideLasAnidadas;
    procedure MideLasHermanas;
    procedure MideLaDeUnaLetraYLaGenerica;
    procedure MideConEnye;
    procedure MideLasNegativas;
    procedure MideLoQueNoEsSuyo;
    procedure MideLoQueSeSalta;
  public
    procedure Mide; override;
  end;

function TUnidad.Las(const ALinea: string; AEntera: Boolean): TArray<string>;
begin
  Result := nil;
  for var I := 0 to High(Renglones) do
    if IfThen(AEntera, Renglones[I], Renglones[I].Trim) = ALinea then
      Result := Result + [I.ToString];
end;

function TUnidad.Con(const ATrozo: string): TArray<string>;
begin
  Result := nil;
  for var I := 0 to High(Renglones) do
    if Renglones[I].Contains(ATrozo) then
      Result := Result + [I.ToString];
end;

function TUnidad.En(const ALinea, ANombre: string; ADentro: Integer): TJSONObject;
begin
  var N := StrToInt(ALinea);
  Result := Obj(['path', Ruta, 'line', N, 'character', Renglones[N].IndexOf(ANombre) + ADentro]);
end;

function TRound31.Unidad(const ANombre, ATexto: string): TUnidad;
begin
  Result.Ruta := Homo + '\' + ANombre + '.pas';
  EscribeDos(Result.Ruta, ATexto);
  Result.Renglones := ATexto.Split([#10]);
end;

function TRound31.Refs(const AArgs: TJSONObject): TJson;
begin
  Result := TJson.De(Llama('delphi_references', AArgs));
end;

function TRound31.Rename(const AArgs: TJSONObject; const ANuevo: string): TJson;
begin
  AArgs.AddPair('newname', ANuevo);
  Result := TJson.De(Llama('delphi_rename_symbol', AArgs));
end;

{ Las line0 de un campo que son de ESE fichero (''; de todos), en orden. }
function LasLineas(const AResp: TJson; const ACampo: string; const AFichero: string = ''): TArray<string>;
begin
  Result := nil;
  for var C in Aciertos(AResp, ACampo) do
    if (AFichero = '') or C['path'].Txt.EndsWith(AFichero) then
      Result := Result + [C['line0'].Txt];
  Result := Ordena(Result);
end;

{ Alguno se confirmo por otro camino ("via override"). }
function PorOtroCamino(const AResp: TJson): Boolean;
begin
  Result := Alguno(Aciertos(AResp, 'confirmed'),
    function(const C: TJson): Boolean
    begin
      Result := C['via'].Algo;
    end);
end;

procedure TRound31.Mide;
begin
  // Fichero con una letra de unidad REAL dentro: es lo que el filtro de salida reescribia. Se escribe aqui y no se busca en el README para que la bateria
  // no dependa de lo que diga la documentacion ese dia
  EscribeDos(Jaula + '\cebo.md', Format('linea uno'#10'%s'#10'linea tres'#10, [CEBO]));
  // Correo dirigido a OTRO agente: no es nuestro, no podemos leerlo ni limpiarlo, y no tiene por que salir en nuestras respuestas
  var Suyo := Buzon(ExtractFilePath(Exe) + 'messages', 'otro-agente', 'R26');
  CreaCarpeta(Suyo);
  EscribeDos(Suyo + '\20260920_000000_algo.md', '# Para otro agente'#10#10'Esto no es para quien lee.'#10);
  // el repo, de SOLO LECTURA: R1 lo lee y nada mas; con escritura, el recorredor que purga papeleras caducadas al pasar podia tocar las del repo (revisor
  // de baterias de la 1.27)
  EscribeDos(ExtractFilePath(Exe) + 'settings.ini', string.Join(#10, ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R26]', 'Token=' + TOK, 'Roots=' +
    Jaula, IfThen(HayFuentes, 'ReadOnlyRoots=' + Repo), '']));
  var Puerto := PuertoLibre;
  ArrancaHttp(Puerto);
  Cliente(Puerto, TOK, 180, 'r26');
  MideDesdeElCuerpo;
  MideLosDescartes;
  MideLasAnidadas;
  MideLasHermanas;
  MideLaDeUnaLetraYLaGenerica;
  MideConEnye;
  MideLasNegativas;
  MideLoQueNoEsSuyo;
  MideLoQueSeSalta;
end;

{ R1: se localizan las apariciones reales con delphi_search en vez de fijar numeros de linea: el fichero se edita y la bateria no debe envejecer. }
procedure TRound31.MideDesdeElCuerpo;
begin
  if SinFuentes('R1 (references desde el cuerpo, en Mcp.Tools.Help.pas)') then
    Exit;
  var Ayuda := Repo + '\src\Server\Mcp.Tools.Help.pas';
  var Hits := Aciertos(TJson.Cargado(Llama('delphi_search', ['root', Ayuda, 'query', 'OneTool', 'wholeword', True])));
  var Reales: TArray<Integer> := nil;
  for var H in Hits do
    Reales := Reales + [Trunc(H['line0'].Num)];
  TArray.Sort<Integer>(Reales);
  Check('R1 preparacion: OneTool aparece >=3 veces en Mcp.Tools.Help.pas', Length(Reales) >= 3, IntToStr(Length(Reales)));
  if Length(Reales) < 3 then
    Exit;
  // La ULTIMA aparicion es una llamada; la del CUERPO es la que fallaba. El cuerpo es la 2a (declaracion adelantada, cuerpo, llamadas...)
  var Cuerpo := Reales[1];
  var Suyo := ElPrimero(Hits,
    function(const H: TJson): Boolean
    begin
      Result := H['line0'].Num = Cuerpo;
    end);
  var Leido := Refs(Obj(['path', Ayuda, 'line', Cuerpo, 'character', Suyo['character0'].Num + 1]));
  // line0, como las de search (desde la 1.15.0 'line' es la 1-based)
  var Confirmadas := LasLineas(Leido, 'confirmed');
  Check(Format('R1 preguntando DESDE EL CUERPO salen las llamadas, no solo ella misma (%d de %d)', [Length(Confirmadas), Length(Reales)]),
    Length(Confirmadas) >= 3, 'confirmed=' + Junta(Confirmadas));
end;

{ R1b: los descartes se LISTAN, medido sobre un fixture que TIENE descartes. OneTool no tiene homonimos en Mcp.Tools.Help.pas (rejectedHomonyms 0, rejected
  []) y "0 >= 0" pasaba sin medir nada (2026-09-26). Aqui, dos units con su propio Saluda y un .dpr que llama a las dos: preguntando desde UUno, los TRES
  Saluda de UDos (declaracion, cuerpo y llamada) son homonimos, y cada uno tiene que salir LISTADO, diciendo a donde resolvio. }
procedure TRound31.MideLosDescartes;
begin
  Homo := Jaula + '\homo';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Homo', 'dir', Homo]);
  var Uno := Unidad('UUno', Format(UNIDAD_SALUDA, ['UUno', '''uno''']));
  var Dos := Unidad('UDos', Format(UNIDAD_SALUDA, ['UDos', '''dos''']));
  Unidad('UAnidada', UANIDADA);
  Unidad('UHermanas', UHERMANAS);
  Unidad('UMetodo', UMETODO);
  Unidad('UUnaLetra', UUNALETRA);
  Unidad('UGen', UGENERICA);
  EscribeDos(Homo + '\Homo.dpr', HOMO_DPR);
  var Decl := Uno.Las('procedure Saluda;')[0];
  var Hom := Refs(Uno.En(Decl, 'Saluda'));
  var Rej := Aciertos(Hom, 'rejected');
  Check('R1b los descartes se listan, no solo se cuentan', (Hom['rejectedHomonyms'].Num = 3) and (Length(Rej) = 3) and Todos(Rej,
    function(const X: TJson): Boolean
    begin
      Result := X['resolvedTo'].Txt.ToLower.EndsWith('udos.pas');
    end) and Alguno(Rej,
    function(const X: TJson): Boolean
    begin
      Result := (X['text'].Txt.Trim = 'UDos.Saluda;') and X['path'].Txt.ToLower.EndsWith('homo.dpr');
    end), Copy(Hom.Txt, 1, 500));
  // resolvedLine cambio de base con la MISMA clave en la 1.15.0 (0-based -> 1-based, y nace resolvedLine0): se fija contra la linea de disco de UDos, que es
  // la de 'procedure Saluda;' (revisor de baterias)
  Check('R1b ...resolvedLine es la 1-based de disco donde resolvio (y resolvedLine0 la 0-based)', (Rej <> nil) and Todos(Rej,
    function(const X: TJson): Boolean
    begin
      Result := (X['resolvedLine0'].Num = X['resolvedLine'].Num - 1) and MatchStr(X['resolvedLine0'].Txt, Dos.Las('procedure Saluda;'));
    end), Copy(Juntos(Rej), 1, 500));
  // R1c el rename los da como lookalikes, agrupados como todas las listas: ninguna bateria leia esa lista (revisor de baterias de la 1.15.0).
  // (desde la 1.38 el compilador dice de los tres que son otro simbolo: ya no lo niegan, y siguen listados)
  var Rn := Rename(Uno.En(Decl, 'Saluda'), 'SaludaX');
  var Look := Aciertos(Rn, 'lookalikes');
  Check('R1c rename: los homonimos en lookalikes, por carpeta y fichero (cada uno una vez); el compilador los da por otro simbolo y no lo niegan (RENAME-046)',
    Rn['applicable'].Si and Es(Rn['warnings'].Txt, SN_RENAME_RESUELTOS_FMT) and (Length(Look) = 3) and UnaVez(Rn, 'lookalikes') and Todos(Look,
    function(const X: TJson): Boolean
    begin
      Result := (X['line0'].Num = X['line'].Num - 1) and X.Trae('character0');
    end), Copy(Rn['lookalikes'].Txt, 1, 300));
end;

{ R1d (1.18.1): preguntando desde la CABECERA de una rutina ANIDADA salen sus llamadas: el motor contesta ahi la rutina que la contiene (Externa), y las dos
  llamadas reales, que resuelven a Interna, salian homonimas (medido el 10-oct-2026 con Comprueba en Lsp.FormRender). R1e: el rename las renombra. }
procedure TRound31.MideLasAnidadas;
begin
  var U := Unidad('UAnidada', UANIDADA);
  var Cab := U.Con('function Interna(')[0];
  var Ani := Refs(U.En(Cab, 'Interna'));
  Check('R1d references desde la cabecera de una rutina ANIDADA: la cabecera y sus dos llamadas, sin homonimos (la definicion era la rutina de fuera)',
    Iguales(LasLineas(Ani, 'confirmed'), Ordena([Cab] + U.Con('Writeln(Interna('))) and (Ani['rejectedHomonyms'].Num = 0), Copy(Ani.Txt, 1, 500));
  var Rn := Rename(U.En(Cab, 'Interna'), 'InternaX');
  Check('R1e ...y el rename de la anidada cambia las tres (aplicable)', Rn['applicable'].Si and (Length(Aciertos(Rn, 'changes')) = 3), Copy(Rn.Txt, 1, 400));
end;

procedure TRound31.MideLasHermanas;
begin
  var U := Unidad('UHermanas', UHERMANAS);
  var Ayudas := U.Las('procedure Ayuda;'); // la de Bar, la de Baz
  var Suyas := Ordena([Ayudas[0]] + U.Las('Ayuda;'));
  var Her := Refs(U.En(Ayudas[0], 'Ayuda'));
  var Conf := LasLineas(Her, 'confirmed', 'UHermanas.pas');
  var Rej := LasLineas(Her, 'rejected', 'UHermanas.pas');
  // Desde V40 (1.25) una anidada se busca solo en su rutina: el Ayuda de Baz ya no es ni candidato, y lo que se vigila es que no se confirme (se confirmaba,
  // via la rutina de fuera)
  Check('R1f references desde el Ayuda anidado de Bar: el y sus dos llamadas, solo en su rutina; el Ayuda de Baz, no', Iguales(Conf, Suyas) and
    not MatchStr(Ayudas[1], Conf + Rej) and (Her['localTo']['routine'].Txt = 'TFoo.Bar') and not PorOtroCamino(Her), Copy(Her.Txt, 1, 500));
  var Rn := Rename(U.En(Ayudas[0], 'Ayuda'), 'AyudaX');
  Check('R1g ...y el rename no renombra el de Baz: aplicable, y sus cambios son los tres de Bar', Rn['applicable'].Si and Iguales(LasLineas(Rn, 'changes'),
    Suyas), Copy(Rn.Txt, 1, 400));
  Check('R1g ...y cada fila de changes, la de la definicion tambien, trae su character0', Todos(Aciertos(Rn, 'changes'),
    function(const C: TJson): Boolean
    begin
      Result := C.Trae('character0');
    end), Copy(Rn.Txt, 1, 600));
  var Ovl := U.Con('function Interna2(');
  var Otra := Refs(U.En(Ovl[0], 'Interna2'));
  Check('R1h el otro overload anidado es homonimo: references da el primero y su llamada', Iguales(LasLineas(Otra, 'confirmed', 'UHermanas.pas'), Ordena([
    Ovl[0]] + U.Con('Writeln(Interna2(1))'))) and Iguales(LasLineas(Otra, 'rejected', 'UHermanas.pas'), [Ovl[1]]), Copy(Otra.Txt, 1, 500));
  var D := TJson.De(Llama('delphi_definition', U.En(Ayudas[0], 'Ayuda')));
  Check('R1i delphi_definition sobre la cabecera de una anidada la da a ella, no la rutina de fuera', UnoUOtro(D['line0'].Txt,
    D['range']['start']['line'].Txt) = Ayudas[0], Copy(D.Txt, 1, 300));
  U := Unidad('UMetodo', UMETODO);
  var Anidada := U.Las('  procedure Ayuda;', True)[0];
  var Met := Refs(U.En(Anidada, 'Ayuda'));
  Check('R1j ...con un metodo Ayuda en la familia (TBase, TFoo): la anidada y su llamada, y ningun metodo "via override"', Todos(Aciertos(Met, 'confirmed'),
    function(const C: TJson): Boolean
    begin
      Result := C['path'].Txt.EndsWith('UMetodo.pas');
    end) and Iguales(LasLineas(Met, 'confirmed', 'UMetodo.pas'), Ordena([Anidada] + U.Las('Ayuda;'))) and not PorOtroCamino(Met), Copy(Met.Txt, 1, 400));
end;

procedure TRound31.MideLaDeUnaLetraYLaGenerica;
begin
  var U := Unidad('UUnaLetra', UUNALETRA);
  var Qs := U.Las('  procedure Q;', True); // la de A1, la de A2
  var Suyas := Ordena([Qs[0]] + U.Las('Q;'));
  var Una := Refs(U.En(Qs[0], 'Q', 0));
  var Rn := Rename(U.En(Qs[0], 'Q', 0), 'QQ');
  var Hija := U.Las('    procedure Q;', True) + U.Las('procedure TQHija.Q;', True) + U.Las('  H.Q;', True);
  var Conf := LasLineas(Una, 'confirmed', 'UUnaLetra.pas');
  Check('R1l una anidada de UNA letra: references da ella y su llamada; la Q hermana y el metodo Q de la hija, no (ningun "via override"); y rename solo ' +
    'cambia esas dos', Iguales(Conf, Suyas) and (Length(Hija) = 3) and (Comunes([Qs[1]] + Hija, Conf) = nil) and not PorOtroCamino(Una) and
    Rn['applicable'].Si and Iguales(LasLineas(Rn, 'changes'), Suyas), Copy(Una.Txt, 1, 300) + ' | ' + Copy(Rn.Txt, 1, 200));
  U := Unidad('UGen', UGENERICA);
  var DeGen := U.Con('function TGen<T>.') + U.Con('constructor TGen<T>.');
  var DeDic := U.Con('function TDic<K, V>.');
  var Dic_ := Refs(U.En(U.Con('D: TDic<string, Integer>;')[0], 'TDic'));
  var Gen := Refs(U.En(U.Con('G: TGen<Integer>;')[0], 'TGen'));
  Check('R1m references de una clase GENERICA: sus cabeceras TGen<T>.Bar y .Create no salen homonimas de si mismas', (Length(DeGen) = 2) and
    (Comunes(DeGen, LasLineas(Gen, 'rejected', 'UGen.pas')) = nil) and (Length(Comunes(DeGen, LasLineas(Gen, 'confirmed', 'UGen.pas'))) = 2) and
    (Length(DeDic) = 1) and (Comunes(DeDic, LasLineas(Dic_, 'rejected', 'UGen.pas')) = nil), Copy(Gen.Txt, 1, 300) + ' | ' + Copy(Dic_.Txt, 1, 300));
end;

{ R1k (1.18.1): un proyecto bajo una carpeta con una ENYE: DelphiLSP contesta con la enye SIN escapar en la uri y UriToPath la pasaba por la pagina ANSI -
  SYS-006 'No mapping for the Unicode character' en definition, references y hover (revisor de version de la 1.18.1; medido el 10-oct-2026). }
procedure TRound31.MideConEnye;
begin
  var Suya := Jaula + '\a'#$00F1'o\prb';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Prb', 'dir', Suya]);
  var Fuente := Suya + '\UPrb.pas';
  EscribeDos(Fuente, UPRB);
  EscribeDos(Suya + '\Prb.dpr', PRB_DPR);
  // ...y los diagnosticos: se esperaban por la uri escrita por PathToUri y el motor la notifica con la enye tal cual: no llegaban nunca (41 s y in-progress)
  var Dg := Llama('delphi_diagnostics', ['path', Fuente], 300);
  Check('R1k los diagnosticos de una unit bajo una carpeta con enye llegan (se esperaban sin fin)', (TJson.De(Dg)['errors'].Txt = '0') and
    not Dg.Contains('in-progress'), Copy(Dg, 1, 300));
  var Respuestas: TArray<string> := nil;
  for var Tool in ['delphi_definition', 'delphi_references', 'delphi_hover'] do
  begin
    var R := '';
    for var Vez := 1 to 10 do
    begin
      R := Llama(Tool, ['path', Fuente, 'line', 14, 'character', 3]);
      if not Abre(R, SR_REFS_WARMING_FMT) and not Abre(R, SR_LSP_WARMING) then // si no, el motor aun calienta
        Break;
      Sleep(4000);
    end;
    Respuestas := Respuestas + [R];
  end;
  var H := Respuestas[2];
  Check('R1k un proyecto bajo una carpeta con enye: definition, references y hover contestan (daban SYS-006)', (TJson.De(Respuestas[0])['line0'].Num = 8) and
    (Length(Aciertos(TJson.De(Respuestas[1]), 'confirmed')) = 3) and H.Contains('Uno') and not Fallo(H) and not Alguno(Respuestas,
    function(const X: string): Boolean
    begin
      Result := Es(X, SR_SYS_TOOL_FAILED_FMT);
    end), Dice([Copy(Respuestas[0], 1, 200), Copy(Respuestas[1], 1, 300), Copy(H, 1, 200)]));
end;

procedure TRound31.MideLasNegativas;
begin
  // R2
  var Hits := Aciertos(TJson.Cargado(Llama('delphi_search', ['root', Jaula, 'query', 'Roots=', 'pattern', '*.md'])));
  var Linea := '';
  var Ruta := '';
  if Hits <> nil then
  begin
    Linea := Hits[0]['text'].Txt;
    Ruta := Hits[0]['path'].Txt;
  end;
  Check('R2 el texto del fichero llega VERBATIM (un ancla copiada de aqui casa con el disco)', Linea.Trim = CEBO, Linea);
  Check('R2b la RUTA si sale enmascarada como unidad virtual', EsVirtual(Ruta), Ruta);
  // R3 un .md de SU jaula: el del repo, ahora de solo lectura, lo para antes la regla de un proyecto de referencia (GUARD-016), y R3 mide la de "no es un
  // proyecto"
  var Notas := Jaula + '\NOTAS.md';
  EscribeDos(Notas, '# notas'#10);
  var T := Llama('delphi_build', ['project', Notas, 'platform', 'Win64']);
  Check('R3 build sobre un .md se niega por no ser un proyecto', Es(T, SR_BUILD_NOT_A_PROJECT_FMT), Copy(T, 1, 200));
  // Ojo con buscar 'exec' a secas: el envoltorio "Error executing tool:" lo contiene, y el primer intento de este check dio un falso rojo. R3b/R3c miran la
  // negativa CONCRETA ("no es un proyecto" como error de la tool): lo que no dice NO vale nada si no ha dicho eso
  Check('R3b y NO se inventa una tarea <exec> ni nombra AllowBuildScripts', Es(T, SR_BUILD_NOT_A_PROJECT_FMT) and not T.Contains('AllowBuildScripts') and
    not T.ToLower.Contains('<exec>'), Copy(T, 1, 200));
  Check('R3c la negativa no se disfraza de fallo interno del servidor', MatchStr(Resultado(T), ['INVALID_PARAM', 'NOT_FOUND']) and Es(T,
    SR_BUILD_NOT_A_PROJECT_FMT), Copy(T, 1, 200));
  // R4
  T := Llama('delphi_read', ['path', Jaula]);
  Check('R4 delphi_read sobre una CARPETA lo dice', Es(T, SR_LSP_IS_FOLDER_FMT) and T.Contains('delphi_list'), Copy(T, 1, 200));
  T := Llama('delphi_read', ['path', Jaula + '\NoExisteJamas.pas']);
  Check('R4b un fichero que falta es "error:", no "RECHAZADO:" (regla 11)', MatchStr(Resultado(T), ['INVALID_PARAM', 'NOT_FOUND']) and Es(T,
    SR_LSP_NO_FILE_FMT), Copy(T, 1, 200));
  // R5
  T := Llama('delphi_list', ['root', Notas]);
  Check('R5 delphi_list sobre un FICHERO lo dice', Es(T, SR_LIST_IS_FILE_FMT) and T.Contains('delphi_read'), Copy(T, 1, 200));
  // R6 una negativa DENTRO de un objeto JSON con mas campos que su error va por la rama del objeto de ToolsManager: delphi_upload con el sha256 de lo
  // ensamblado que no cuadra (path, size, nextOffset, quarantined + error). Hasta la 1.31.1 era discover de una carpeta que no existe, un objeto con SOLO su
  // error, que desde entonces viaja como la negativa en prosa (R6c). Antes aun, run sin AllowTests, que se niega en PROSA y la rama del objeto no corria
  // nunca (revisor de baterias de la 1.27)
  var Subido := Jaula + '\r6-upload.txt';
  Mensaje('delphi_upload', Obj(['path', Subido, 'chunkbase64', 'aG9sYQ==', 'offset', 0]));
  var M := Mensaje('delphi_upload', Obj(['path', Subido, 'chunkbase64', 'aG9sYQ==', 'offset', 4, 'sha256', StringOfChar('0', 64)]));
  var Sc := M['result']['structuredContent'];
  T := TextoDe(M);
  Check('R6 preparacion: la negativa viaja DENTRO de un objeto JSON con mas campos (su campo error)', T.TrimLeft.StartsWith('{') and Abre(T,
    SR_UPLOAD_SHA_MISMATCH_FMT) and not Sc.Trae('text'), Copy(T, 1, 200));
  Check('R6 una negativa dentro de un objeto JSON no dice ok:true', Sc['ok'].No, Copy(Sc.Txt, 1, 200));
  // la clase, de la etiqueta de SU constante, no a mano (revisor del diff de la cola de la 1.27)
  Check('R6b y lleva el code de SU etiqueta, legible por maquina', (Sc['code'].Txt <> '') and (Sc['code'].Txt = Resultado(SR_UPLOAD_SHA_MISMATCH_FMT)),
    Copy(Sc.Txt, 1, 200));
  // R6d (rondas de Hermes de la 1.31.1): la copia en cuarentena ya la nombra "quarantined"; SYS-045 la repetia como copia "tomada antes de escribir" (la nota
  // no veia la ruta cruda escapada como JSON)
  Check('R6d la cuarentena de UPLOAD-011 no sale otra vez en SYS-045 (ROJO contra la r3)', Sc['quarantined'].Algo and not Sc.Trae('backups') and not Es(T,
    SN_COPIAS_DE_LA_LLAMADA_FMT), Copy(Sc.Txt, 1, 400));
  // R6c (1.31.1; completo de Hermes con qwen4-35b-a3b-nvfp4, 6-dic-2026): un objeto con SOLO su error con etiqueta ES esa negativa: sale como la de prosa.
  // Viajaba el objeto entero como texto del error, con el ok y el code pegados, y el cliente lo escapaba otra vez dentro de su propio "error"
  M := Mensaje('delphi_test', Obj(['command', 'discover', 'path', Jaula + '\NoExisteEstaCarpeta']));
  Sc := M['result']['structuredContent'];
  T := TextoDe(M);
  Check('R6c un objeto con SOLO su error sale como la negativa en prosa: su etiqueta abre el texto y structuredContent es {text, ok:false, code} (ROJO ' +
    'contra a36b5fef: el objeto entero como texto)', Abre(T, SR_TEST_NOPATH_FMT) and not T.TrimLeft.StartsWith('{') and Abre(Sc['text'].Txt,
    SR_TEST_NOPATH_FMT) and Sc['ok'].No and (Sc['code'].Txt <> '') and (Sc['code'].Txt = Resultado(SR_TEST_NOPATH_FMT)), Dice([Copy(T, 1, 200), Copy(Sc.Txt,
    1, 200)]));
end;

procedure TRound31.MideLoQueNoEsSuyo;
begin
  // R7 la respuesta de VERDAD (la tabla de tasks), y sin el correo ajeno
  var T := Llama('delphi_help', ['command', 'tasks']);
  Check('R7 la respuesta no anuncia el correo de otros agentes', Abre(T, SN_HELP_TASKS) and not Es(T, SN_MESSAGES_PENDING_FMT) and
    not T.Contains('otro-agente'), Cola(T, 200));
  var W := TJson.Cargado(Llama('delphi_workspace', []));
  Check('R7b ese correo se cuenta en delphi_workspace, que es la llamada de orientacion', W['server']['mailboxes'].Num = 1, Copy(W['server'].Txt, 1, 200));
  // R8 Las copias de la papelera no son proyectos que puedas abrir, asi que no se declaran - pero desaparecer en silencio es la misma mentira que todo lo de
  // arriba: apuntar a __delphi-patch contestaba total 0 teniendo un .dproj dentro. delphi_list ya lo hacia bien; el arreglo no habia viajado. La copia, con la
  // fecha de HOY (v1.0.14): el recorredor purga al pasar las carpetas de dia caducadas (>15 dias), y una fija como '20260101' desaparecia -con razon- antes
  // de que R8b/R8c pudieran contarla. Lo que se mide aqui es que la papelera se ESCONDE y se CUENTA, no cuanto dura
  var Proy := Jaula + '\proy';
  var Basura := Proy + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date);
  CreaCarpeta(Basura);
  EscribeDos(Proy + '\App.dproj', DPROJ_MIN);
  EscribeDos(Basura + '\App.dproj', DPROJ_MIN);
  var J := TJson.Cargado(Llama('delphi_projects', ['root', Proy]));
  Check('R8 un barrido normal NO declara la copia de la papelera', (J['total'].Num = 1) and not Alguno(DeCadaGrupo(J, 'projects'),
    function(const X: TJson): Boolean
    begin
      Result := X['path'].Txt.Contains('delphi-patch');
    end), Copy(J.Txt, 1, 240));
  Check('R8b ...pero dice cuantas ha escondido, en vez de tragarselas', (J['hidden'].Num = 1) and J.Trae('hiddenNote'), Copy(J.Txt, 1, 240));
  J := TJson.Cargado(Llama('delphi_projects', ['root', Proy + '\' + PAPELERA]));
  Check('R8c y si NOMBRAS la papelera como raiz, te la ensena (misma regla que delphi_list)', J['total'].Num = 1, Copy(J.Txt, 1, 240));
end;

procedure TRound31.MideLoQueSeSalta;
begin
  // R9 La purga AL PASAR: el recorredor tira de la papelera por la que pasa las carpetas de dia caducadas (mas de 15 dias), y solo esas. Vive con la jaula
  // desde el 9-oct-2026 (2.1f de la 1.18.0), con el nombre del dia y su lector en Lsp.Casa. test_round47 P1-P3 ya la miden por delphi_list; aqui, por
  // delphi_search, el control que alli no hay: '2020-01-01' va ANTES del limite como cadena y no es un dia, asi que solo lo salva el lector del dia (un
  // nombre como 'no-es-un-dia' va detras y sobrevivia sin el: revisor de 9a9c4cc)
  var Cubo := Jaula + '\r9\' + PAPELERA + '\';
  var Hoy := FormatDateTime('yyyymmdd', Date);
  for var Dia in ['20200101', Hoy, '2020-01-01'] do
  begin
    CreaCarpeta(Cubo + Dia);
    EscribeDos(Cubo + Dia + '\copia.txt', 'x'#10);
  end;
  Llama('delphi_search', ['root', Jaula + '\r9', 'query', 'nada-que-buscar']);
  Check('R9 el recorredor purga al pasar el dia caducado (20200101) y deja el de hoy y lo que no es un dia aunque vaya antes del limite (2020-01-01)',
    not Existe(Cubo + '20200101') and TDirectory.Exists(Cubo + Hoy) and TDirectory.Exists(Cubo + '2020-01-01'), Junta(Nombres(Cubo)));
  // R10 F1-5 (1.29): la salida del IDE por defecto es $(Platform)\$(Config), y una carpeta de PLATAFORMA es artefacto para todas, no solo Win32 y Win64:
  // Linux64\Prod (una config propia) se recorria como fuente
  var R10 := Jaula + '\r10\';
  for var Sub in ['src', 'Linux64\Prod', 'Android64\Prod', 'Win64\Prod'] do
  begin
    CreaCarpeta(R10 + Sub);
    EscribeDos(R10 + Sub + '\U.pas', 'unit U;'#10'// TOKENR10'#10'interface'#10'implementation'#10'end.'#10);
  end;
  var Hits := Aciertos(TJson.Cargado(Llama('delphi_search', ['root', R10.TrimRight(['\']), 'query', 'TOKENR10'])));
  // (por el final de la ruta: R10 puede venir en 8.3 y la respuesta, larga)
  Check('R10 una carpeta con nombre de plataforma es artefacto (Linux64, Android64 como Win64): solo src', (Length(Hits) = 1) and
    Hits[0]['path'].Txt.ToLower.EndsWith('\r10\src\u.pas'), Copy(Juntos(Hits), 1, 400));
end;

initialization
  Apunta('round31', 'test_round31', TRound31);

end.
