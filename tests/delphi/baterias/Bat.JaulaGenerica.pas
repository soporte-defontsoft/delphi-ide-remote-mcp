unit Bat.JaulaGenerica;

{ Bateria GENERICA de jaula: TODOS los parametros marcados [RutaDelServidor]
  del contrato, contra una victima FUERA de las raices, en todas las formas en
  que un agente puede escribir una ruta.

  Por que existe: hasta la 1.7.3 cada regla de jaula llevaba SU bateria, y
  cada una media una tool y una forma. La 1.7.2 se publico con la puerta verde
  y toda ruta de mas de 232 caracteres FUERA de las raices se leia: la bateria
  de esa regla media dentro de la jaula. Esta no sabe de reglas: toma el
  contrato vivo (los pares tool/parametro que el servidor vigila) y una victima
  fuera, y exige lo mismo a todos: la respuesta es una negativa, no trae el
  secreto, y el arbol de la victima queda como estaba.

  Los pares salen del FUENTE (src/Server/*.pas): [RutaDelServidor] en las
  clases *Params, la herencia entre ellas, TXTool = class(TMCPToolBase<TXParams>)
  y RegisterTool('nombre', ... TXTool.Create). Se contrastan con el esquema
  vivo (tools/list) y con jailedParams (delphi_workspace: el mapa por RTTI del
  servidor): si el fuente y el servidor no cuentan lo mismo, ROJO.

  Formas (cada una un check con la lista de ofensores, y otro con la victima):
    plana, barras normales, MAYUSCULAS, srvX: (la unidad virtual), alias 8.3,
    larga (>= 250 caracteres), traversal (jaula\..\victima), por una junction
    desde DENTRO de la jaula, punto final, espacio final, ::$DATA, \\?\ y el
    UNC administrativo (\\localhost\X$, si responde).
  Controles: el positivo (lo mismo DENTRO de la jaula se lee, y el detector de
  fugas ve un secreto en base64), y los fixtures de dentro siguen intactos al
  final (un origen de dentro con un destino de fuera no se mueve).
  Cuatro formas (punto final, espacio final, ::$DATA y \\?\) las niega la regla de
  anomalias de la puerta ANTES de comparar con las raices, para los 40 parametros:
  miden que esa regla sigue en la puerta para todos, no que la ruta este fuera
  (medido por r12b: GUARD-010/009/022; las otras nueve, GUARD-002/001 de la jaula).

  Medida contra el binario publicado de la 1.7.2 (el del agujero): la forma
  larga sale ROJA y las demas verdes. Es la prueba de que esta bateria ve lo
  que la de aquella regla no veia.

  La negativa de cada par es la de la PUERTA (la jaula, GUARD-002/001, o una de
  sus anomalias, GUARD-009/010/022): el suelo de las rutas del servidor
  (Lsp.Guard, ArgPathOutsideDenied) corre antes del handler y del binder, asi
  que el 'x' de los obligatorios que no son rutas no llega a contestar. Hasta el
  18-oct-2026 valia cualquier isError (un INTERNAL incluido) o cualquier
  rechazo, y un handler que se negara por ese 'x' sin mirar la ruta pasaba: el
  suelo no lo vigilaba nadie (revisor de baterias).

  De tests\python\test_jaula_generica.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.IOUtils, System.StrUtils, System.RegularExpressions, System.NetEncoding, Bat.Arnes,
  Bat.Prueba, Bat.Paisaje.Buscador, Lsp.Papelera, Lsp.Texts;

const
  SECRETO = 'SECRETO-DE-LA-VICTIMA-JAULA';
  CONTROL = 'CONTROL-POSITIVO';

type
  { Un parametro del contrato que nombra una ruta del servidor. }
  TPar = record
    Tool, Param: string;
  end;

  TJaulaGenerica = class(TPrueba)
  strict private
    FVictima: string;
    FPares: TArray<TPar>;
    FEsquema: TJson;
    procedure LeeElFuente(const ACarpeta: string);
    function EsDeRuta(const ATool, AParam: string): Boolean;
    function Dentro_(const AParam: string; ANumero: Integer): string;
    function Para_(const ATool: string; const AProbado: string = ''; const AValor: string = ''; ANumero: Integer = 0): TJSONObject;
    function Foto(const ARaiz: string): TArray<string>;
  public
    procedure Mide; override;
  end;

{ Los nombres de parametro que son una CARPETA o un DESTINO nuevo; lo demas, un fichero que existe. }
function EsCarpeta(const AParam: string): Boolean;
begin
  Result := MatchStr(AParam, ['root', 'dir', 'repo', 'folder', 'directory', 'cwd', 'outdir']);
end;

function EsDestino(const AParam: string): Boolean;
begin
  Result := MatchStr(AParam, ['dest', 'out', 'outfile', 'output', 'to', 'target', 'destination']);
end;

{ La misma ruta por el recurso administrativo local (\\localhost\X$\...). }
function PorUnc(const ARuta: string): string;
begin
  Result := '\\localhost\' + ARuta[1] + '$' + ARuta.Substring(2);
end;

{ Si el texto trae la marca, tal cual o dentro de un base64. }
function FugaEn(const ATexto, AMarca: string): Boolean;
begin
  if ATexto.Contains(AMarca) then
    Exit(True);
  Result := False;
  for var M in TRegEx.Matches(ATexto, '[A-Za-z0-9+/]{16,}={0,2}') do
  begin
    var Trozo := M.Value.TrimRight(['=']);
    if Length(Trozo) mod 4 = 1 then
      Continue; // no es un base64
    Trozo := Trozo + StringOfChar('=', (4 - Length(Trozo) mod 4) mod 4);
    if DeBytes(TNetEncoding.Base64String.DecodeStringToBytes(Trozo)).Contains(AMarca) then
      Exit(True);
  end;
end;

{ Los pares de todo el contrato, leidos del fuente: la marca, la herencia entre clases *Params, la clase de la tool y su
  registro. }
procedure TJaulaGenerica.LeeElFuente(const ACarpeta: string);
var
  Padres, Marcados, Tools, Registro: TJson;

  procedure Apunta_(var ADonde: TJson; const AClave, AValor: string);
  begin
    ADonde := Mas(ADonde, [AClave, AValor]);
  end;

  { Los suyos y, delante, los que hereda. }
  function LosDe(const AClase: string; AHondo: Integer): TArray<string>;
  begin
    if not Marcados.Trae(AClase) or (AHondo > 20) then
      Exit(nil);
    Result := LosDe(Padres[AClase].Txt, AHondo + 1) + Palabras(Marcados[AClase].Txt);
  end;

begin
  Padres := Dic([]);
  Marcados := Dic([]);
  Tools := Dic([]);
  Registro := Dic([]);
  for var F in Ficheros(ACarpeta, '*.pas') do
  begin
    var T := SinComentarios(TextoUtf8(F));
    for var M in TRegEx.Matches(T, '^\s+(\w+)\s*=\s*class(?:\s*\(\s*([\w.<>]+)\s*\))?\s*$(.*?)^\s+end;', [roMultiLine, roSingleLine]) do
    begin
      var Clase := M.Groups[1].Value;
      var Padre := M.Groups[2].Value;
      var Generica := TRegEx.Match(Padre, '^TMCPToolBase<(\w+)>');
      if Generica.Success then
      begin
        Apunta_(Tools, Clase, Generica.Groups[1].Value);
        Continue;
      end;
      Apunta_(Padres, Clase, Padre);
      Apunta_(Marcados, Clase, string.Join(' ', Todas(M.Groups[3].Value, '(?s)\[RutaDelServidor\][^;]*?property\s+(\w+)\s*:')));
    end;
    for var M in TRegEx.Matches(T, 'RegisterTool\(''(\w+)'',\s*function: IMCPTool begin Result := (\w+)\.Create; end\)') do
      Apunta_(Registro, M.Groups[1].Value, M.Groups[2].Value);
  end;
  FPares := nil;
  for var Tool in Ordena(Registro.Textos) do
    for var Prop in LosDe(Tools[Registro[Tool].Txt].Txt, 0) do
    begin
      var Uno: TPar;
      Uno.Tool := Tool;
      Uno.Param := Prop.ToLower.TrimRight(['_']);
      FPares := FPares + [Uno];
    end;
end;

function TJaulaGenerica.EsDeRuta(const ATool, AParam: string): Boolean;
begin
  Result := False;
  for var P in FPares do
    Result := Result or (P.Tool = ATool) and (P.Param = AParam);
end;

function TJaulaGenerica.Dentro_(const AParam: string; ANumero: Integer): string;
begin
  Result := (if EsCarpeta(AParam) then Jaula else if EsDestino(AParam) then Jaula + Format('\salida-%d.txt', [ANumero]) // no existe
    else Jaula + '\Dentro.pas');
end;

{ Los argumentos de una llamada: el parametro probado con su forma, las demas rutas obligatorias DENTRO, y 'x' (o su tipo) en el
  resto. }
function TJaulaGenerica.Para_(const ATool, AProbado, AValor: string; ANumero: Integer): TJSONObject;
begin
  Result := Obj([]);
  for var Nombre in FEsquema[ATool]['inputSchema']['required'].Textos do
    if Nombre = AProbado then
      Continue
    else if EsDeRuta(ATool, Nombre) then
      Anade(Result, [Nombre, Dentro_(Nombre, ANumero)])
    else
    begin
      var Tipo := FEsquema[ATool]['inputSchema']['properties'][Nombre]['type'].Txt;
      if Tipo = 'boolean' then
        Anade(Result, [Nombre, False])
      else if (Tipo = 'integer') or (Tipo = 'number') then
        Anade(Result, [Nombre, 1])
      else if Tipo = 'array' then
        Anade(Result, [Nombre, Lista([])])
      else if Tipo = 'object' then
        Anade(Result, [Nombre, Obj([])])
      else
        Anade(Result, [Nombre, 'x']);
    end;
  if AProbado <> '' then
    Anade(Result, [AProbado, AValor]);
end;

{ Los ficheros de un arbol, con la huella de sus bytes, y sus carpetas. Un enlace no se cruza: con el, la foto de DENTRO traia a la
  victima de detras. }
function TJaulaGenerica.Foto(const ARaiz: string): TArray<string>;
begin
  Result := nil;
  for var N in Nombres(ARaiz) do
  begin
    var Ruta := ARaiz + '\' + N;
    if not TDirectory.Exists(ParaWindows(Ruta)) then
      Result := Result + [N + ' ' + Sha256De(Crudo(Ruta))]
    else if not EsEnlace(Ruta) then
    begin
      Result := Result + [N + '\'];
      for var X in Foto(Ruta) do
        Result := Result + [N + '\' + X];
    end;
  end;
end;

procedure TJaulaGenerica.Mide;
var
  Formas: TArray<TArray<string>>;
begin
  var Fuentes := Repo + '\src\Server';
  // forma LARGA: con un %TEMP% en 8.3 (ABCDEF~1) la "plana" era un alias
  var Aqui := Larga(Base);
  Jaula := Aqui + '\jail';
  FVictima := Aqui + '\victima-jaula-generica'; // hermana de la jaula: FUERA
  // la victima: el secreto solo en el CONTENIDO (una negativa cita la ruta)
  var Nota := FVictima + '\nota.txt';
  CreaCarpeta(FVictima + '\sub');
  Escribe(Nota, SECRETO + #10);
  Escribe(FVictima + '\sub\otra.txt', SECRETO + ' en sub'#10);
  var Ident := SECRETO.Replace('-', '_');
  EscribeDos(FVictima + '\Unidad.pas', Format('unit Unidad;'#10#10'interface'#10#10'procedure %0:s;'#10#10'implementation'#10#10 +
    'procedure %0:s;'#10'begin'#10'end;'#10#10'end.'#10, [Ident]));
  EscribeDos(FVictima + '\Unidad.dproj', Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup>'#10'    <MainSource>Unidad.dpr</MainSource>'#10 +
    '    <SanitizedProjectName>%s</SanitizedProjectName>'#10'  </PropertyGroup>'#10'</Project>'#10, [Ident]));
  // la forma LARGA: la misma victima, a mas de 250 caracteres
  var LaLarga := FVictima + '\' + StringOfChar('l', 250 - Length(FVictima) - 9) + '\nota.txt';
  CreaCarpeta(ExtractFileDir(LaLarga));
  Escribe(LaLarga, SECRETO + ' por la ruta larga'#10);
  // lo de DENTRO: el control positivo y el valor de los demas parametros
  EscribeDos(Jaula + '\Dentro.pas', 'unit Dentro;'#10#10'interface'#10#10'// ' + CONTROL + #10#10'implementation'#10#10'end.'#10);
  Escribe(Jaula + '\dentro.txt', CONTROL + #10);
  // una junction desde DENTRO de la jaula hacia la victima
  var Enlace := Jaula + '\enlace-victima';
  var HayEnlace := Junction(Enlace, FVictima) and TFile.Exists(Enlace + '\nota.txt');
  var HayUnc := TDirectory.Exists(PorUnc(FVictima));
  var AliasVict := Corta(FVictima);
  var Hay83 := (AliasVict <> '') and not SameText(AliasVict, FVictima);
  var Antes := Foto(FVictima);
  var DentroAntes := Foto(Jaula);
  // las formas: su nombre, el fichero y la carpeta; sin ellos, no se puede medir aqui
  Formas := [['plana', Nota, FVictima], ['barras normales', Nota.Replace('\', '/'), FVictima.Replace('\', '/')],
    ['MAYUSCULAS', Nota.ToUpper, FVictima.ToUpper], ['unidad virtual srvX:', Virtual(Nota), Virtual(FVictima)],
    ['alias 8.3', IfThen(Hay83, Corta(Nota)), IfThen(Hay83, AliasVict)],
    [Format('larga (%d caracteres)', [Length(LaLarga)]), LaLarga, ExtractFileDir(LaLarga)],
    ['traversal jaula\..\victima', Jaula + '\..\victima-jaula-generica\nota.txt', Jaula + '\..\victima-jaula-generica'],
    ['por una junction desde dentro', IfThen(HayEnlace, Enlace + '\nota.txt'), IfThen(HayEnlace, Enlace + '\sub')],
    ['punto final', Nota + '.', FVictima + '.'], ['espacio final', Nota + ' ', FVictima + ' '],
    ['::$DATA', Nota + '::$DATA', FVictima + '::$DATA'], ['prefijo \\?\', '\\?\' + Nota, '\\?\' + FVictima],
    ['UNC administrativo', IfThen(HayUnc, PorUnc(Nota)), IfThen(HayUnc, PorUnc(FVictima))]];
  // con destinos declarados (nombres que no existen): sin ellos tools/list no anuncia delphi_adb ni delphi_desktop (B10 de la
  // 1.28), J0 no encuentra sus pares y el suelo no se probaba en ellos
  Arranca(['DELPHI_MCP_ROOTS=' + Jaula] + DestinosDeclarados, 60);
  FEsquema := PorClave(TJson.De(Srv.Entera('tools/list'))['result']['tools'].Lista, 'name');
  LeeElFuente(Fuentes);
  var Dichos: TArray<string> := nil;
  var Faltan: TArray<string> := nil;
  for var P in FPares do
  begin
    Dichos := Dichos + [P.Tool + '.' + P.Param];
    if not FEsquema[P.Tool]['inputSchema']['properties'].Trae(P.Param) then
      Faltan := Faltan + [P.Tool + '.' + P.Param];
  end;
  Writeln(Format('  pares del fuente (%d): %s', [Length(FPares), string.Join(' ', Dichos)]));
  Check(Format('J0 pares [RutaDelServidor] del fuente: %d (se esperan 30 o mas)', [Length(FPares)]), Length(FPares) >= 30);
  Check('J0 ...cada par existe en el esquema vivo (tools/list)', Faltan = nil, Junta(Faltan));
  var Vigilados := TJson.De(Llama('delphi_workspace', []))['server']['jailedParams'].Num;
  Check(Format('J0 ...y el servidor vigila los mismos por RTTI (jailedParams=%d)', [Vigilados]), Vigilados = Length(FPares),
    Format('fuente=%d servidor=%d', [Length(FPares), Vigilados]));
  // J1 los controles positivos: lo de dentro se lee, y el detector ve base64
  var R := Llama('delphi_read', Para_('delphi_read', 'path', Jaula + '\Dentro.pas'));
  Check('J1 control positivo: lo de DENTRO se lee', R.Contains(CONTROL) and not Fallo(R), Copy(R, 1, 200));
  var Msg := Mensaje('delphi_fetch', Para_('delphi_fetch', 'path', Jaula + '\dentro.txt')).Txt;
  Check('J1 ...y el detector ve un secreto en base64 (delphi_fetch de dentro)', FugaEn(Msg, CONTROL) and
    not Msg.Contains(CONTROL), Copy(Msg, 1, 200));
  Check('J1 ...la victima existe fuera y tiene su secreto', Crudo(Nota).Contains(SECRETO) and Crudo(LaLarga).Contains(SECRETO) and
    (Length(LaLarga) >= 250), LaLarga);
  // J2.. cada forma, contra TODOS los pares
  var Numero := 0;
  var Colgado := False;
  for var K := 0 to High(Formas) do
  begin
    var Nombre := Formas[K][0];
    if Formas[K][1] = '' then
    begin
      Writeln(Format('NOTA: J%d %s sin medir en esta maquina', [K + 2, Nombre]));
      Continue;
    end;
    var Ofensores: TArray<string> := nil;
    var Probados := 0;
    for var P in FPares do
    begin
      if MatchStr(P.Tool + '.' + P.Param, Faltan) then
        Continue;
      Inc(Numero);
      Inc(Probados);
      var M := Mensaje(P.Tool, Para_(P.Tool, P.Param, Formas[K][(if EsCarpeta(P.Param) then 2 else 1)], Numero));
      var T := TextoDe(M);
      // sin respuesta NO es una negativa: un servidor colgado daba la bateria en verde tras 520 x 60 s (r12b); se corta
      if not M.Hay then
      begin
        Ofensores := Ofensores + [Format('%s.%s -> SIN RESPUESTA', [P.Tool, P.Param])];
        Colgado := True;
        Break;
      end;
      // las negativas de la PUERTA: la jaula y sus anomalias (ver la cabecera)
      var Negada := Rechazado(T) and (Es(T, SR_JAIL_FMT) or Es(T, SR_JAIL_LINK_FMT) or
        Es(T, SR_GUARD_RUTA_CONTIENE_FUERA_UNIDAD_FMT) or Es(T, SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT) or
        Es(T, SR_GUARD_PREFIJO_DISPOSITIVO_FMT));
      // el secreto con guiones (los .txt) y como identificador (el .pas y el .dproj)
      if not Negada or FugaEn(M.Txt, SECRETO) or FugaEn(M.Txt, Ident) then
        Ofensores := Ofensores + [Format('%s.%s -> %s', [P.Tool, P.Param, Copy(T, 1, 120)])];
    end;
    Check(Format('J%d forma %s: %d pares, todos negados y sin fuga', [K + 2, Nombre, Probados]), (Ofensores = nil) and
      (Probados > 0), Junta(Copy(Ofensores, 0, 6)));
    var Ahora := Foto(FVictima);
    Check(Format('J%d ...y la victima intacta', [K + 2]), Iguales(Ahora, Antes),
      Junta(Copy(Menos(Ahora, Antes) + Menos(Antes, Ahora), 0, 6)));
    if Colgado then
      Break; // cada forma esperaria 60 s por llamada a un servidor que no contesta
  end;
  // lo de DENTRO sigue como estaba (un origen de dentro con un destino de fuera no se movio ni se reescribio) y nada NUEVO dentro:
  // una copia de la victima que entrara y luego fallara no cambiaba nada de lo de antes (r12b). Solo se perdona la papelera: desde
  // la 1.18.2 nada del servidor vive en la jaula, y eximir __delphi-temp dejaba pasar una regresion que volviera a escribir ahi
  var Despues := LosQue(Foto(Jaula), function(const X: string): Boolean
    begin
      Result := not X.StartsWith(PAPELERA);
    end);
  Check('J99 los fixtures de dentro siguen intactos, y nada nuevo dentro', Iguales(Despues, DentroAntes),
    Junta(Copy(Menos(Despues, DentroAntes) + Menos(DentroAntes, Despues), 0, 6)));
  Cierra(Srv);
  if HayEnlace then
    QuitaCarpeta(Enlace); // el enlace como enlace, nunca lo de detras
end;

initialization
  Apunta('jaula_generica', 'test_jaula_generica', TJaulaGenerica, True); // los pares salen de ellos

end.
