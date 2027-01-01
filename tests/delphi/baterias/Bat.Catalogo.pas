unit Bat.Catalogo;

{ Los catalogos de mensajes, SIN servidor: la forma de sus etiquetas. Decision de David (27-sep-2026): cada mensaje EMPIEZA por
  [AREA-NNN] o, si es un rechazo, [AREA-NNN RESULTADO]; las baterias y el servidor lo reconocen por el id y no por la frase, asi
  el texto se puede traducir sin romper nada. De tests\python\test_catalogo.py.

  C0  el comprobador SABE fallar: un catalogo de ejemplo con un fallo de cada clase, y los encuentra todos
  C2  todo lo que PARECE una etiqueta lo es (nada de [CFG-07] o [CFG-007 DENEGADO])
  C3  ningun id se repite, y cada mensaje lleva una como mucho
  C4  la etiqueta ABRE el mensaje, y todo SR_/SK_/SN_ la lleva
  C5  un rechazo (SR_) declara su resultado; un resultado bueno (SK_) o una nota (SN_) no; las descripciones (SD_, SP_), el log
      (SL_), las excepciones (SE_) y los trozos (SF_) no llevan etiqueta
  C6  un rechazo que dice que FALTA un parametro o que uno no vale declara INVALID_PARAM ("corrige la llamada y repite"); la
      revision del 27-sep encontro 70 que decian DENIED ("no insistas")
  C7  el catalogo esta en ingles (palabras que solo son castellano)
  C8  un SR_ no va en un campo JSON que no sea "error": ahi nadie lo lee y la respuesta sale como exito
  C9  todo uso de un mensaje pasa por su helper
  C10 lo que el servidor quita de la salida del nodo son notas, y existen
  C11 ninguna constante se queda sin uso: al retirar un mensaje se quita, y su id queda en un comentario

  C1, que el patron de las baterias es el del servidor, aqui no hace falta: es la misma constante (MSG_TAG_REGEX). }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, System.Generics.Collections, Bat.Arnes,
  Bat.Ide, Bat.Paisaje.Buscador, Lsp.Texts;

type
  TMala = (mMalFormada, mVarias, mAlMedio, mReglas, mRepetida);
  TMalas = array[TMala] of TArray<string>;

{ El resultado que declara la etiqueta que abre ese texto. }
function Declara(const ATexto: string): string;
begin
  var M := TRegEx.Match(ATexto, '\A\s*' + MSG_TAG_REGEX);
  Result := '';
  if M.Success and (M.Groups.Count > 2) then
    Result := M.Groups[2].Value;
end;

{ Lo que esta mal en las etiquetas de un catalogo. }
function Problemas(ACatalogo: TCatalogo): TMalas;
begin
  Result := Default(TMalas);
  var Vistos: TArray<string> := nil;
  var Etiqueta := TRegEx.Create(MSG_TAG_REGEX, [roCompiled]);
  var Parece := TRegEx.Create('\[[A-Z]{1,8}-\d+[^\]\n]*\]', [roCompiled]);
  for var C in ACatalogo do
  begin
    if MatchStr(C.Key, ['MSG_TAG_REGEX', 'SL_MSG_UNTAGGED_FMT']) then
      Continue;
    for var E in Parece.Matches(C.Value) do
      if Etiqueta.Match(E.Value).Value <> E.Value then
        Result[mMalFormada] := Result[mMalFormada] + [C.Key + ': ' + E.Value];
    var Suyas := Etiqueta.Matches(C.Value);
    if Suyas.Count > 1 then
      Result[mVarias] := Result[mVarias] + [C.Key];
    for var T in Suyas do
    begin
      if MatchStr(T.Groups[1].Value, Vistos) then
        Pon(Result[mRepetida], T.Groups[1].Value);
      Vistos := Vistos + [T.Groups[1].Value];
      if not C.Value.TrimLeft([' ', #13, #10]).StartsWith(T.Value + ' ') then
        Result[mAlMedio] := Result[mAlMedio] + [C.Key];
      var Prefijo := C.Key.Substring(0, 3);
      var Dicho := '';
      if T.Groups.Count > 2 then
        Dicho := T.Groups[2].Value;
      if (Prefijo = 'SR_') and (Dicho = '') then
        Result[mReglas] := Result[mReglas] + [C.Key + ': un rechazo sin resultado']
      else if MatchStr(Prefijo, ['SK_', 'SN_']) and (Dicho <> '') then
        Result[mReglas] := Result[mReglas] + [Format('%s: %s declara %s', [C.Key, Prefijo, Dicho])]
      else if MatchStr(Prefijo, ['SD_', 'SP_', 'SL_', 'SE_', 'SF_']) then
        Result[mReglas] := Result[mReglas] + [Format('%s: %s no lleva etiqueta', [C.Key, Prefijo])];
    end;
  end;
end;

function DeEjemplo(const APares: array of string): TCatalogo;
begin
  Result := TCatalogo.Create;
  for var I := 0 to Length(APares) div 2 - 1 do
    Result.Add(TPair<string, string>.Create(APares[2 * I], APares[2 * I + 1]));
end;

procedure SabeFallar;
begin
  var E := DeEjemplo(['SR_A', '[CFG-07 DENIED] a.',  // mal formada
    'SR_B', '[CFG-001 DENIED] b.',
    'SR_C', '[CFG-001 DENIED] c.',                   // id repetido
    'SN_D', '[EDIT-001] nota y [EDIT-002]',          // dos, y la segunda en medio
    'SR_E', '[CFG-002] e.',                          // rechazo sin resultado
    'SN_F', '[EDIT-003 DENIED] nota.',               // nota que declara
    'SD_G', '[EDIT-004] descripcion.']);             // descripcion con etiqueta
  try
    var P := Problemas(E);
    Check('C0 el comprobador encuentra cada fallo plantado', Mismos(P[mMalFormada], ['SR_A: [CFG-07 DENIED]']) and
      Mismos(P[mRepetida], ['CFG-001']) and Mismos(P[mVarias], ['SN_D']) and Mismos(P[mAlMedio], ['SN_D']) and
      (Length(P[mReglas]) = 3), Junta(P[mMalFormada] + P[mRepetida] + P[mVarias] + P[mAlMedio] + P[mReglas]));
  finally
    E.Free;
  end;
end;

{ Los rechazos por un parametro que falta o no vale y no declaran INVALID_PARAM. }
function ParametrosSinDecirlo(ACatalogo: TCatalogo): TArray<string>;
const
  PARAMETRO = '(^Missing "|^"\w+" is missing|\bneeds? "|\bis not a valid\b|^\w+ must be\b|^Command must be)';
begin
  Result := nil;
  for var C in ACatalogo do
    // SR_STYLES_VALUE_LINE lo PARECE y no lo es: la llamada es buena y la tool no hace eso
    if C.Key.StartsWith('SR_') and (C.Key <> 'SR_STYLES_VALUE_LINE') and
       TRegEx.IsMatch(Copy(TRegEx.Replace(C.Value, '^\s*\[[^\]]+\]\s*', ''), 1, 100), PARAMETRO, [roIgnoreCase]) and
       (Declara(C.Value) <> 'INVALID_PARAM') then
      Result := Result + [C.Key + ' ' + Declara(C.Value)];
end;

procedure SusEtiquetas(ACatalogo: TCatalogo);
const
  CASTELLANO = '\b(el|los|las|del|que|una|unas|por|para|con|esta|este|pero|como|donde|hay|puede|fichero|carpeta|pude|enviad[oa]|' +
    'devolvio|simbolos|abierta|sesion|nada|todo|cuando|tambien|aqui|antes|despues|linea|lineas|falta|debe|necesita)\b';
begin
  var P := Problemas(ACatalogo);
  Check('C2 todo lo que parece una etiqueta lo es', P[mMalFormada] = nil, Junta(P[mMalFormada]));
  Check('C3 ningun id repetido', P[mRepetida] = nil, Junta(P[mRepetida]));
  Check('C3b una etiqueta por mensaje como mucho', P[mVarias] = nil, Junta(P[mVarias]));
  Check('C4 la etiqueta ABRE el mensaje', P[mAlMedio] = nil, Junta(P[mAlMedio]));
  Check('C5 rechazos con resultado; notas y buenos sin el; descripciones, log, excepciones y trozos sin etiqueta',
    P[mReglas] = nil, Junta(P[mReglas]));

  var Sin: TArray<string> := nil;
  var Ajenas: TArray<string> := nil;
  for var C in ACatalogo do
  begin
    if MatchStr(C.Key.Substring(0, 3), ['SR_', 'SK_', 'SN_']) and not TRegEx.IsMatch(C.Value, '\A[ \r\n]*' + MSG_TAG_REGEX) then
      Sin := Sin + [C.Key];
    // (una sigla en MAYUSCULAS no es prosa castellana: CON es el dispositivo de Windows)
    for var M in TRegEx.Matches(C.Value, CASTELLANO, [roIgnoreCase]) do
      if M.Value <> M.Value.ToUpper then
        Ajenas := Ajenas + [C.Key + ': ' + M.Value];
  end;
  Check('C4b todo SR_/SK_/SN_ lleva su etiqueta', Sin = nil, Junta(Sin));
  var Mal := ParametrosSinDecirlo(ACatalogo);
  Check('C6 un parametro que falta o no vale es INVALID_PARAM', Mal = nil, Junta(Mal));
  var E := DeEjemplo(['SR_X', '[CFG-001 DENIED] Missing "path".']);
  Mal := ParametrosSinDecirlo(E);
  E.Free;
  Check('C6 ...y el comprobador sabe fallar', Mismos(Mal, ['SR_X DENIED']), Junta(Mal));
  Check('C7 el catalogo esta en ingles', Ajenas = nil, Junta(Ajenas));
end;

{ C8 y C9: como los usa el codigo. }
procedure SusUsos(ACatalogo: TCatalogo; const AFuentes: TArray<TFuente>);
const
  { screenshotError, un GESTO hecho cuya captura fallo; isError, el campo del PROTOCOLO; firstError, el primer error del
    compilador (success=false no es un fallo de la llamada); ideSeatError, lo escrito cuyo asiento en el registro del IDE no se
    pudo escribir: lo hecho si se hizo, y lo dicen al lado }
  CAMPOS_DECLARADOS: TArray<string> = ['screenshotError', 'isError', 'firstError', 'ideSeatError'];
  { NotaDeRecorte, PlazoDelCliente, NoExisteConFuenteParecida y CarpetaQueNoEs componen por MsgFmt; delante del mensaje, hasta
    dos argumentos }
  HELPERS = '\b(MsgText|MsgFmt|MsgEnvuelve|MsgConCausa|HasMsg|EsMsg|MsgTag|NotaDeRecorte|PlazoDelCliente|' +
    'NoExisteConFuenteParecida|CarpetaQueNoEs)\(\s*([\w.]+,\s*){0,2}%s\b';
begin
  var Mensajes := TDictionary<string, Boolean>.Create;
  try
    for var C in ACatalogo do
      if MatchStr(C.Key.Substring(0, 3), ['SR_', 'SN_', 'SK_']) then
        Mensajes.AddOrSetValue(C.Key.Split(['@'])[0], True);
    var Fuera: TArray<string> := nil;
    var Directas: TArray<string> := nil;
    for var F in AFuentes do
    begin
      // hasta el ';' o el SIGUIENTE AddPair: entre las dos ramas de un if-then-else no hay ';'
      for var M in TRegEx.Matches(F.Codigo,
        '(?:AddPair|PonResultado)\(''(\w+)''(?:(?!AddPair|PonResultado)[^;])*?\b(SR_[A-Z0-9_]+)') do
        if M.Groups[1].Value <> 'error' then
          Fuera := Fuera + [Format('%s: %s <- %s', [F.Nombre, M.Groups[1].Value, M.Groups[2].Value])];
      // ...y cualquier campo que se LLAME error sin serlo: el fallo metido en una variable no lleva SR_ en la misma sentencia
      for var M in TRegEx.Matches(F.Codigo, '(?:AddPair|PonResultado)\(''(\w*[Ee]rror)''') do
        if not MatchStr(M.Groups[1].Value, CAMPOS_DECLARADOS + ['error']) then
          Fuera := Fuera + [Format('%s: campo %s', [F.Nombre, M.Groups[1].Value])];
      for var M in TRegEx.Matches(F.Codigo, '\bS[RNK]_[A-Z0-9_]+\b') do
        if Mensajes.ContainsKey(M.Value) and
           not TRegEx.IsMatch(F.Linea(F.LineaDe(M.Index - 1)), Format(HELPERS, [M.Value])) then
          Directas := Directas + [Format('%s: %s', [F.Nombre, Copy(F.Linea(F.LineaDe(M.Index - 1)).Trim, 1, 120)])];
    end;
    Check('C8 un fallo (SR_) solo va en el campo "error" de un JSON', Fuera = nil, Junta(Fuera));
    Check('C9 todo mensaje sale por su helper (MsgText/MsgFmt/...)', Directas = nil, Junta(Directas));
  finally
    Mensajes.Free;
  end;
end;

{ C10: lo que el servidor quita de la salida del nodo se nombra por los ids de SU catalogo (NodeProtocolo.inc: NODO_RUTINA, el
  arranque de cada vez; NODO_USO, el uso de consola). Cada uno tiene que existir y ser una nota: una accion (SK_) o un fallo (SR_)
  en esas listas se le esconderia al agente. }
procedure LoQueSeCallaDelNodo(ANodo: TCatalogo);

  function Malas(const AIds: TArray<string>): TArray<string>;
  begin
    Result := nil;
    for var I in AIds do
    begin
      var EsNota := False;
      for var C in ANodo do
        EsNota := EsNota or (C.Key.StartsWith('SN_') and C.Value.Contains('[' + I + ']'));
      if not EsNota then
        Result := Result + [I];
    end;
  end;

begin
  var Proto := TFile.ReadAllText(Repo + '\src\DesktopNode\NodeProtocolo.inc');
  for var L in ['NODO_RUTINA', 'NODO_USO'] do
  begin
    var Ids := '';
    for var M in TRegEx.Matches(TRegEx.Match(Proto, '\b' + L + '\s*=\s*((?:\s*''[^'']*''\s*\+?)+);').Value, '''([^'']*)''') do
      Ids := Ids + M.Groups[1].Value;
    var Suyos := Ids.Split([' '], TStringSplitOptions.ExcludeEmpty);
    Check(Format('C10 %s se lee de NodeProtocolo.inc', [L]), Suyos <> nil, Ids);
    Check(Format('C10 cada id de %s es una nota (SN_) del catalogo del nodo', [L]), (Suyos <> nil) and (Malas(Suyos) = nil),
      Junta(Malas(Suyos)));
  end;
  Check('C10 ...y el comprobador sabe fallar (un id que no existe, una accion SK_)',
    Mismos(Malas(['NODE-999', 'NODE-014']), ['NODE-999', 'NODE-014']), Junta(Malas(['NODE-999', 'NODE-014'])));
end;

{ C11: cuantas veces sale cada nombre en MAYUSCULAS. }
procedure Cuenta(const ACodigo: string; ACuentas: TDictionary<string, Integer>);
begin
  for var M in TRegEx.Matches(ACodigo, '\b[A-Z][A-Z0-9_]+\b') do
  begin
    var N := 0;
    ACuentas.TryGetValue(M.Value, N);
    ACuentas.AddOrSetValue(M.Value, N + 1);
  end;
end;

{ Las constantes de ese catalogo que nadie nombra: ni otro fuente ni otra constante suya. }
function SinUso(ACatalogo: TCatalogo; AFuente: TFuente; AFuera: TDictionary<string, Integer>): TArray<string>;
begin
  Result := nil;
  var Dentro := TDictionary<string, Integer>.Create;
  try
    Cuenta(AFuente.Codigo, Dentro);
    for var C in ACatalogo do
    begin
      var N := 0;
      Dentro.TryGetValue(C.Key.Split(['@'])[0], N);
      if (N < 2) and not AFuera.ContainsKey(C.Key.Split(['@'])[0]) then
        Result := Result + [C.Key];
    end;
  finally
    Dentro.Free;
  end;
end;

function DeMasca(const ACarpeta, AMasca: string): TArray<TFuente>;
begin
  Result := nil;
  for var F in TDirectory.GetFiles(Repo + '\' + ACarpeta, AMasca, TSearchOption.soAllDirectories) do
    if not F.Contains('__') and not MatchStr(TPath.GetFileName(F), ['Lsp.Texts.pas', 'Mld.Textos.pas', 'FormRender.Textos.pas']) then
      Result := Result + [TFuente.Create(F, TFile.ReadAllText(F))];
end;

procedure Bateria;
var
  Suelta: TObjectList<TObject>; // lo que se libera al acabar

  function Lee(const ASub, ASufijo: string; out AFuente: TFuente): TCatalogo;
  begin
    AFuente := TFuente.Create(ASub, TFile.ReadAllText(Repo + '\src\' + ASub));
    Suelta.Add(AFuente);
    Result := LeeCatalogo(AFuente.Crudo, ASufijo);
    Suelta.Add(Result);
  end;

var
  DelServidor, DelNodo, DelRender, Plantado: TFuente;
begin
  Suelta := TObjectList<TObject>.Create;
  try
    var Todos := Lee('Server\Lsp.Texts.pas', '', DelServidor);
    var Servidor := LeeCatalogo(DelServidor.Crudo, '');
    Suelta.Add(Servidor);
    Check('el catalogo se lee: mas de 700 constantes de texto', Todos.Count > 700, Todos.Count.ToString);
    // el lector, contra el compilador: el texto de una constante leida es el de la constante
    for var C in Todos do
      if C.Key = 'SN_BUILD_ANDROID_RED_FMT' then
        Check('el lector del catalogo lee lo que compila Delphi', C.Value = SN_BUILD_ANDROID_RED_FMT, C.Value);
    // programas del destino, que no enlazan Lsp.Texts: mismas reglas, y un id no se repite entre los tres
    var Nodo := Lee('DesktopNode\Mld.Textos.pas', '@nodo', DelNodo);
    Check('el catalogo del nodo se lee (Mld.Textos)', Nodo.Count > 30, Nodo.Count.ToString);
    var Render := Lee('Render\FormRender.Textos.pas', '@render', DelRender);
    Check('el catalogo de los renderizadores se lee (FormRender.Textos)', Render.Count > 15, Render.Count.ToString);
    Todos.AddRange(Nodo);
    Todos.AddRange(Render);

    SabeFallar;
    SusEtiquetas(Todos);

    var Codigo := DeMasca('src\Server', '*.pas') + DeMasca('vendor\src', '*.pas') + DeMasca('src\DesktopNode', '*.pas') +
      DeMasca('src\DesktopNode', '*.dpr') + DeMasca('src\RunJob', '*.dpr') + DeMasca('src\Render', '*.pas') + DeMasca('src\Render', '*.dpr');
    var Resto := DeMasca('src', '*.inc') + DeMasca('src', '*.dpr');
    for var F in Codigo + Resto do
      Suelta.Add(F);
    SusUsos(Todos, Codigo);
    LoQueSeCallaDelNodo(Nodo);

    var Nombradas := TDictionary<string, Integer>.Create;
    Suelta.Add(Nombradas);
    for var F in Codigo + Resto do
      Cuenta(F.Codigo, Nombradas);
    var Huerfanas := SinUso(Servidor, DelServidor, Nombradas) + SinUso(Nodo, DelNodo, Nombradas) + SinUso(Render, DelRender, Nombradas);
    Check('C11 ninguna constante de los catalogos se queda sin uso', Huerfanas = nil, Junta(Huerfanas));
    Plantado := TFuente.Create('Plantado.pas', '  SR_NADIE_LO_DICE_FMT ='#10'    ''[X-1 DENIED] %s'';'#10 +
      '  SN_LO_DICE_OTRA = ''[X-2] '' + SF_DENTRO;'#10'  SF_DENTRO = ''x'';'#10);
    Suelta.Add(Plantado);
    var De := LeeCatalogo(Plantado.Crudo, '');
    Suelta.Add(De);
    Huerfanas := SinUso(De, Plantado, Nombradas);
    Check('C11 ...y el comprobador sabe fallar (una plantada que nadie nombra; la usada dentro, no)',
      Mismos(Huerfanas, ['SN_LO_DICE_OTRA', 'SR_NADIE_LO_DICE_FMT']), Junta(Huerfanas));
  finally
    Suelta.Free;
  end;
end;

initialization
  Apunta('catalogo', 'los catalogos de mensajes', Bateria, True);

end.
