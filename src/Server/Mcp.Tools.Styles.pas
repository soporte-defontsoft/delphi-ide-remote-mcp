unit Mcp.Tools.Styles;

{ delphi_styles: FMX styles as a first-class thing for a remote agent - the
  text .style files a project keeps as source of truth (Bitmap Style Designer
  export), edited BY STYLE NAME, checked against the .fmx files that use
  them, and turned into the binaries the app embeds. Engine in Lsp.Styles. }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,
  Lsp.Attributes;  // [RutaDelServidor]: que parametro es una ruta NUESTRA

type
  TDelphiStylesParams = class
  private
    FCommand: string;
    FPath: string;
    FProject: string;
    FStyle: string;
    FChild: string;
    FProp: string;
    FValue: string;
    FName: string;
    FFilter: string;
    FDelete: Boolean;
    FClassName: string;
    FProps: string;
  public
    [SchemaDescription(SP_STYLE_COMMAND)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_STYLES_PATH)]
    [Required]
    [RutaDelServidor]
    property Path: string read FPath write FPath;
    [SchemaDescription(SP_STYLE_PROJECT)]
    [RutaDelServidor]
    property Project: string read FProject write FProject;
    [SchemaDescription(SP_STYLE_STYLE)]
    property Style: string read FStyle write FStyle;
    [SchemaDescription(SP_STYLE_CHILD)]
    property Child: string read FChild write FChild;
    [SchemaDescription(SP_STYLE_PROP)]
    property Prop: string read FProp write FProp;
    [SchemaDescription(SP_STYLE_VALUE)]
    [Contenido]
    property Value: string read FValue write FValue;
    [SchemaDescription(SP_STYLE_NAME)]
    property Name: string read FName write FName;
    [SchemaDescription(SP_STYLE_FILTER)]
    property Filter: string read FFilter write FFilter;
    [SchemaDescription(SP_STYLE_DELETE)]
    property Delete: Boolean read FDelete write FDelete;
    // insert de una parte (C9 de la 1.32.0): su clase y sus propiedades
    [SchemaDescription(SP_STYLE_CLASSNAME)]
    property ClassName_: string read FClassName write FClassName;
    [SchemaDescription(SP_STYLE_PROPS)]
    [Contenido]
    property Props: string read FProps write FProps;
  end;

  TDelphiStylesTool = class(TMCPToolBase<TDelphiStylesParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiStylesParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  Lsp.Busqueda,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.IniFiles,
  System.Generics.Collections,
  System.RegularExpressions,
  MCPServer.Registration,
  Lsp.Guard,
  Lsp.Discovery,
  Lsp.BuildRunner,
  Lsp.JuicioDeForms,
  Lsp.ProjectUnits,
  Lsp.References,   // SkipIdeArtifacts: el filtro compartido de artefactos
  Lsp.Listas,       // AgrupaPorFichero: los avisos por carpeta y fichero
  Lsp.Styles,
  Lsp.DesignerBin,  // el literal de cadena: su lector y su compositor
  Lsp.DesignerForma, // EsDesignerFmx: el designer de una unidad (V153)
  Lsp.Pascal,
  Lsp.Mascara,
  Lsp.Casa,
  Lsp.Sandbox,
  Lsp.Rutas,        // RutaDesde: EL resolutor de una ruta leida de un fichero
  Lsp.Codificacion,
  Lsp.ProcessLaunch,
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.Puertas,
  Lsp.PuertaDeLaLlamada;

constructor TDelphiStylesTool.Create;
begin
  inherited;
  FName := 'delphi_styles';
  FDescription := SD_STYLES;
end;

function StylesDirOf(const APath: string): string;
begin
  if TDirectory.Exists(APath) then
    Result := TPath.GetFullPath(APath)
  else
    Result := TPath.GetDirectoryName(TPath.GetFullPath(APath));
end;

{ ---- view / get ---- }

function ViewStyles(const APath, AFilter: string): string;
var
  Doc: TStyleDoc;
  O: TStyleObj;
  Ret: TJSONObject;
  Arr: TJSONArray;
  E: TJSONObject;
  N: Integer;
begin
  // EL abridor: por lineas como las lee el parser del IDE, o DSGN-160
  Result := TStyleDoc.Lee(APath, Doc);
  if Result <> '' then
    Exit;
  try
    Ret := TJSONObject.Create;
    try
      Ret.AddPair('file', MaskDriveText('', Doc.Path));
      Ret.AddPair('container', Doc.Root.ClassName_);
      Arr := TJSONArray.Create;
      N := 0;
      for O in Doc.Styles do
      begin
        if (AFilter <> '') and not ClaveDeEstilo(O.StyleName).Contains(ClaveDeEstilo(AFilter)) then
          Continue;
        E := TJSONObject.Create;
        E.AddPair('style', O.StyleName);
        E.AddPair('class', O.ClassName_);
        E.AddPair('lines', Format('%d-%d', [O.StartLine, O.EndLine]));
        E.AddPair('parts', TJSONNumber.Create(O.Children.Count));
        // ...y los StyleName de las que lo llevan, que toma child= (A29 de la 1.36: habia que pedir get)
        var Nombres := TJSONArray.Create;
        for var Parte in O.Children do
          if Parte.StyleName <> '' then
            Nombres.Add(Parte.StyleName);
        E.AddPair('partNames', Nombres);
        // sin StyleName FMX no lo encuentra: se dice (callaba; Hermes, 1.18.2)
        if O.StyleName = '' then
          E.AddPair('styleNote', MsgText(SN_STYLES_SIN_STYLENAME));
        Arr.AddElement(E);
        Inc(N);
      end;
      Ret.AddPair('count', TJSONNumber.Create(N));
      Ret.AddPair('styles', Arr);
      // sin ninguno, "resuelve a uno de estos" con la lista vacia (Hermes)
      if N = 0 then
        Ret.AddPair('note', MsgText(SN_STYLES_VIEW_VACIO))
      else
        Ret.AddPair('note', MsgText(SN_STYLES_VIEW_NOTE));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    Doc.Free;
  end;
end;

function GetStyle(const APath, AStyle, AChild: string): string;
var
  Doc: TStyleDoc;
  O: TStyleObj;
  Err: string;
begin
  Result := TStyleDoc.Lee(APath, Doc);
  if Result <> '' then
    Exit;
  try
    O := Doc.Resolve(AStyle, AChild, Err);
    if O = nil then
      Exit(MsgEnvuelve(SR_RECHAZADO_FMT, Err));
    Result := MsgFmt(SF_STYLE_BLOQUE_LINEAS_FMT,
      [IfThen(O.StyleName <> '', O.StyleName, O.ObjName), O.ClassName_, O.StartLine,
       O.EndLine, TPath.GetFileName(Doc.Path), Doc.BlockText(O)]);
  finally
    Doc.Free;
  end;
end;

{ ---- set / clone ---- }

// (ValidStyleValue, la gramatica de un valor de un DFM de texto, vive en
// Lsp.Styles desde la 1.17.0: delphi_designer set es su segundo usuario)
{ EL juez del nombre de un estilo, el de clone y el del renombrado de set:
  una letra (de cualquier alfabeto, como EL identificador de Lsp.Pascal) o
  '_', y detras tambien puntos y guiones. El renombrado no juzgaba nada y
  quitaba comillas a mano (revision de la 1.17.0). }
function NombreDeEstiloQueNoVale(const ANombre: string): string;
begin
  Result := '';
  if not TRegEx.IsMatch(ANombre, '\A' + PATRON_LETRA_IDENT + '(?:' + PATRON_CAR_IDENT + '|[.\-])*\z') then
    Result := MsgFmt(SR_STYLES_NAME_CHARS_FMT, [ANombre]);
end;

type
  { Lo que el escritor de FMX - el del IDE: el conversor de 32 bits, totext -
    hace con la propiedad que set pone: lo pregunta la pasada sin cerrojo y lo
    aplica la que escribe (V141 de la 1.23.1). Escribia el valor tal cual y una
    propiedad nueva detras de StyleName: un color de 6 cifras salia CHANGED y
    FMX lo carga con alfa 00, invisible, mientras designer set del mismo valor
    decia storedAs (medido). }
  TJuicioDelEscritor = record
    Preguntado: Boolean;   // contesto (sin conversor, no)
    Guarda: Boolean;       // la escribe; si no, es el valor que ya da su clase
    Valor: string;         // como la escribe
    EnUnaLinea: Boolean;   // en una linea (un bloque o una coleccion no se toma: Valor es su primera)
    Orden: TArray<string>; // las propiedades del objeto, en el orden en que las escribe
    // insert: las de la parte nueva como las escribe, con sus valores y en su orden (sin su
    // cabecera ni su end); vacio si no contesto (C5 del revisor de la 1.32.0)
    Lineas: TArray<string>;
    // si no la guarda por su nombre: lo que escribe por ella (stored False:
    // Width de FMX en Size.Width) - lo que de su objeto escribe distinto
    // despues del cambio que antes (V173b de la 1.23.1)
    EnOtras: TArray<TPropiedadConClave>;
  end;

{ Lo que FMX ignoraria del texto de ADoc (sus lineas de ahora) y no ignoraba en el
  fichero tal cual esta (el juez: su lector, IgnoradoPorFmx): lo NUEVO es este
  cambio. '' si nada, o si no se pudo preguntar (sin conversor, o un texto que ni el
  parser lee: eso lo dice Guarda). ANoCarga: el error con el que FMX no podria cargar
  el estilo con este cambio, si SIN el si cargaba (uno que ya no cargaba no se le
  achaca a este cambio). Un texto que ni se PARSEA (EParserError, la conversion a
  binario) no es de aqui: lo niega Guarda con el parser del IDE y su linea
  (DSGN-124). AClase/AProp/AYaEstaba: la propiedad que escribe un set, de este cambio
  aunque FMX ya la ignorase antes. EL juez de set, insert y delete de una parte (C9
  de la 1.32.0; vivia dentro de set) }
function NuevoIgnoradoPorFmx(ADoc: TStyleDoc; out ANoCarga: string; const AClase: string = '';
  const AProp: string = ''; AYaEstaba: Boolean = False): string;
var
  Antes, Despues: TArray<TIgnoradoPorFmx>;
  Quedan: TList<string>;
  NoCargaba: string;
  Pisados: TArray<TPisadoPorFmx>;

  // el fichero como estaba; uno que aun no esta (el primer estilo, R4 de la 1.38) no ignoraba nada
  function ComoEstaba: Boolean;
  begin
    Result := not TFile.Exists(ADoc.Path) or IgnoradoPorFmx(ADoc.Path, Antes, NoCargaba);
  end;

begin
  Result := '';
  if not IgnoradoPorFmxDeTexto(ADoc.TextoDe(ADoc.Lines), ADoc.Encoding, Despues, ANoCarga, Pisados) then
    Exit;
  // ...y de la MISMA pasada, los estilos que FMX no devolveria por su nombre con este cambio:
  // los dice la respuesta del escritor (W22 de la 1.35; solo los veia el lint)
  ApuntaEstilosPisados(ADoc.Path, Pisados);
  if ANoCarga <> '' then
  begin
    if NoCargaDelParser(ANoCarga) or
       not ComoEstaba or (NoCargaba <> '') then
      ANoCarga := '';
    Exit;
  end;
  if (Length(Despues) = 0) or not ComoEstaba then
    Exit;
  Quedan := TList<string>.Create;
  try
    for var A in Antes do
      Quedan.Add(A.Texto);
    // La propiedad que ESTE set escribe es de este cambio aunque FMX ya la
    // ignorase antes: reescribirla salia CHANGED y nunca llegaba a la app
    // (deep-test de Hermes sobre la 1.21.2, 21-oct-2026: Fill.Color en un
    // TButton puesto el dia antes). El mensaje del RTL (SReadError) nombra
    // la CLASE del objeto y la propiedad: "Error reading TButton.Fill.Color:
    // Property Fill.Color does not exist". Solo si la propiedad YA ESTABA en
    // este objeto (AYaEstaba): si es nueva, el diff de abajo la ve.
    // (por sus partes, que manda el conversor partidas por SU RTL:
    // Lsp.Styles.IgnoradoDeLaPropiedad, DH6 de la 1.29; se componia aqui, 'Clase.Prop:')
    for var D in Despues do
      if AYaEstaba and IgnoradoDeLaPropiedad(D, AClase, AProp) then
        Result := Result + IfThen(Result = '', '', '; ') + D.Texto
      else if Quedan.Contains(D.Texto) then
        Quedan.Remove(D.Texto) // uno que ya estaba: no es de este cambio
      else
        Result := Result + IfThen(Result = '', '', '; ') + D.Texto;
  finally
    Quedan.Free;
  end;
end;

{ AValor de AProp en el objeto AObj de ADoc, como lo escribe el IDE: un literal de
  cadena por el compositor de la casa (TrozosDeLiteral: los acentos como #N, en trozos
  de 64 en las lineas de debajo; iba en crudo, y uno de 4.095 caracteres en una linea
  que el IDE no lee: P6 de la segunda revision de la 1.17.0), lo demas tal cual. '' y
  ALinea, AHabia y AEsLiteral, o la negativa (medio caracter: el literal lo escribe #N
  y el codificador no lo ve; el que ya estaba se escribe como estaba, R8 de la 1.18.2).
  EL de set y el de insert de una parte (C9 de la 1.32.0) }
function PonValorDeEstilo(ADoc: TStyleDoc; AObj: TStyleObj; const AProp, AValor: string; out ALinea: string;
  out AHabia, AEsLiteral: Boolean): string;
var
  Texto: string;
begin
  Result := '';
  AEsLiteral := LeeLiteralDeForm(AValor.Trim, Texto);
  if AEsLiteral then
  begin
    Result := SueltoEnLiteral(Texto, ADoc.LiteralDe(AObj, AProp.Trim));
    if Result <> '' then
      Exit;
    ALinea := ADoc.SetPropTrozos(AObj, AProp.Trim, TrozosDeLiteral(Texto), AHabia);
  end
  else
    ALinea := ADoc.SetProp(AObj, AProp.Trim, AValor.Trim, AHabia);
end;

{ La nota (en su linea) si otra parte de AStyle, en OTRO sitio, lleva el nombre de AParte, ya escrita;
  '' si ninguna. Al insertar y al renombrar. }
function NotaDeParteHomonima(ADoc: TStyleDoc; const AStyle, ANombre: string; AParte: TStyleObj): string;
begin
  Result := '';
  var Estilo := ADoc.FindStyle(AStyle);
  if (Estilo = nil) or (AParte = nil) then
    Exit;
  var Otra := Estilo.ParteConNombre(ANombre, AParte);
  if Otra <> nil then
    Result := #10 + MsgFmt(SN_STYLES_PARTE_HOMONIMA_FMT, [AStyle, ANombre, Otra.StartLine]);
end;

{ ASoloJuicioFmx: la pasada que solo JUZGA, sin escribir nada: compone el
  cambio y dice si FMX ignoraria algo nuevo (su negativa, o ''), y deja en
  AJuicio como lo guarda su escritor, que la pasada que escribe aplica. La hace
  ExecuteWithParams ANTES del cerrojo, porque lanza el conversor externo. }
function SetStyleProp(const APath, AStyle, AChild, AProp, AValue: string; ADelete: Boolean;
  var AJuicio: TJuicioDelEscritor; ASoloJuicioFmx: Boolean = False): string;
var
  Doc: TStyleDoc;
  O: TStyleObj;
  Err, Line, NewName, NoCarga: string;
  WasThere: Boolean;

  { Una que el escritor no guarda por su nombre puede guardarla en OTRAS (una
    stored False: Width de FMX va en Size.Width): lo que escribe del objeto OE
    (en DocE, el texto compuesto como el lo escribe) distinto de lo que
    escribe del mismo objeto en el fichero tal como se leyo. El juez es el
    escritor dos veces, no una lista: lo que no cambia es lo de siempre, y si
    nada cambia es el valor de su clase (STYLE-059). Solo las del nivel
    propio (la de un item no se pone con SetProp). Sin el antes, nada. V173b. }
  function LoQueGuardaEnOtras(DocE: TStyleDoc; OE: TStyleObj): TArray<TPropiedadConClave>;
  var
    DocB: TStyleDoc;
  begin
    Result := [];
    DocB := ComoLoEscribeFmx(Doc, Doc.Leidas);
    if DocB = nil then
      Exit;
    try
      // el mismo objeto antes, por EL emparejado (los dos los escribio el)
      var OB := ObjetoEmparejado(DocE, DocB, OE);
      if OB = nil then
        Exit;
      var Antes := DocB.PropiedadesConItems(OB);
      for var Pr in DocE.PropiedadesConItems(OE) do
        // (las de un item, por EL lector de su clave: Lsp.Styles.EsClaveDeItem)
        if not EsClaveDeItem(Pr.Clave) then
        begin
          var Igual := False;
          for var Pa in Antes do
            if MismaClaveDePropiedad(Pa.Clave, Pr.Clave) and (Pa.Valor.Trim = Pr.Valor.Trim) then
              Igual := True;
          if not Igual then
            Result := Result + [Pr];
        end;
    finally
      DocB.Free;
    end;
  end;

  { Lo que el escritor de FMX hace con AProp en el texto compuesto: lo
    escribe todo, y de su objeto se toma la propiedad y el orden }
  function JuicioDelEscritor: TJuicioDelEscritor;
  var
    ErrE: string;
    DocE: TStyleDoc;
    OE: TStyleObj;
    De, A: Integer;
  begin
    Result := Default(TJuicioDelEscritor);
    DocE := ComoLoEscribeFmx(Doc, Doc.Lines);
    if DocE = nil then
      Exit;
    try
      // su objeto en lo escrito, por SU posicion (ObjetoEmparejado): el
      // escritor quita los nombres, y buscarlo por el suyo no encontraba un
      // hijo con nombre sin StyleName (STYLE-060 falso y el valor tal cual;
      // V173d de la 1.23.1, medido)
      OE := ObjetoEmparejado(Doc, DocE, Doc.Resolve(AStyle, AChild, ErrE));
      if OE = nil then
        Exit;
      for var Rg in DocE.Propiedades(OE, De, A) do
      begin
        Result.Orden := Result.Orden + [Rg.Prop];
        if SameText(Rg.Prop, AProp.Trim) then
          Result.EnUnaLinea := Rg.Fin = Rg.Ini;
      end;
      Result.Valor := DocE.ValorDe(OE, AProp.Trim, Result.Guarda);
      Result.Preguntado := True;
      if not Result.Guarda then
        Result.EnOtras := LoQueGuardaEnOtras(DocE, OE);
    finally
      DocE.Free;
    end;
  end;

  { La propiedad AQue, NUEVA en su objeto, donde la pone el escritor: detras
    de la ultima de las suyas que el escribe antes que ella (StyleName la
    primera), o delante de todas. Si el escritor no la nombra, donde estaba. }
  procedure ColocaComoElEscritor(const AOrden: TArray<string>; const AQue: string);
  var
    De, A, Mia, Tras, MejorIx, Destino: Integer;
    Rangos: TArray<TRangoDeLineas>;
    Lineas, Bloque: TArray<string>;
  begin
    Doc.Reparsea;
    O := Doc.Resolve(AStyle, AChild, Err);
    var IxP := IndexText(AQue, AOrden);
    if (O = nil) or (IxP < 0) then
      Exit;
    Rangos := Doc.Propiedades(O, De, A);
    Mia := -1;
    for var I := 0 to High(Rangos) do
      if SameText(Rangos[I].Prop, AQue) then
        Mia := I;
    if Mia < 0 then
      Exit;
    Tras := -1;
    MejorIx := -1;
    for var I := 0 to High(Rangos) do
      if I <> Mia then
      begin
        var Ix := IndexText(Rangos[I].Prop, AOrden);
        if (Ix >= 0) and (Ix < IxP) and (Ix > MejorIx) then
        begin
          MejorIx := Ix;
          Tras := I;
        end;
      end;
    if Tras >= 0 then
      Destino := Rangos[Tras].Fin + 1
    else
      Destino := Rangos[0].Ini;
    // ya esta donde va
    if (Destino >= Rangos[Mia].Ini) and (Destino <= Rangos[Mia].Fin + 1) then
      Exit;
    Lineas := Copy(Doc.Lines);
    Bloque := Copy(Lineas, Rangos[Mia].Ini, Rangos[Mia].Fin - Rangos[Mia].Ini + 1);
    Delete(Lineas, Rangos[Mia].Ini, Length(Bloque));
    if Destino > Rangos[Mia].Ini then
      Dec(Destino, Length(Bloque));
    Insert(Bloque, Lineas, Destino);
    Doc.SetLines(Lineas);
  end;

begin
  if AProp.Trim = '' then
    Exit(MsgText(SR_STYLES_NEED_PROP));
  if not EsIdentificador(AProp.Trim, True) then
    Exit(MsgFmt(SR_STYLES_PROP_CHARS_FMT, [AProp]));
  if (not ADelete) and (AValue.Trim = '') then
    Exit(MsgText(SR_STYLES_NEED_VALUE));
  if AValue.Contains(#10) or AValue.Contains(#13) then
    Exit(MsgText(SR_STYLES_VALUE_LINE));
  // el StyleName lo juzga el juez del NOMBRE (sin comillas tambien vale, como
  // lo lee el arbol): la gramatica de un valor negaba my-style (revision de
  // la 1.17.0)
  if (not ADelete) and not SameText(AProp.Trim, 'StyleName') and not ValidStyleValue(AValue) then
    Exit(MsgFmt(SR_STYLES_VALUE_GRAMMAR_FMT, [AValue.Trim]));
  Result := TStyleDoc.Lee(APath, Doc);
  if Result <> '' then
    Exit;
  try
    O := Doc.Resolve(AStyle, AChild, Err);
    if O = nil then
      Exit(MsgEnvuelve(SR_RECHAZADO_FMT, Err));
    // ni quitar una propiedad ni renombrar anaden nada que FMX ignore
    if ASoloJuicioFmx and (ADelete or SameText(AProp.Trim, 'StyleName')) then
      Exit('');
    // StyleName is not a property like the others: writing it RENAMES the
    // style. Done blind it produced two styles with the same name in one
    // file, and after that `delete` silently took the first of the two
    // (field round 8). A rename that collides is refused; a clean one is
    // allowed and says what it really did.
    if (not ADelete) and SameText(AProp.Trim, 'StyleName') then
    begin
      // el nombre como lo lee el arbol (NombreDeValor): 'Bot'#243'n' es
      // Boton con su acento; sin comillas, tal cual
      NewName := NombreDeValor(AValue);
      if NewName = '' then
        Exit(MsgText(SR_STYLES_RENAME_EMPTY));
      Err := NombreDeEstiloQueNoVale(NewName);
      if Err <> '' then
        Exit(Err);
      // una PARTE (child) no es un style: su nombre lo busca el control en SU style (FindStyleResource:
      // background, text...), no un StyleLookup (informe de campo de fable, 19-dic-2026: decia "RENAMED
      // the style" y miraba los styles). Lo que choca es una HERMANA, que child= no distinguiria; en otro
      // sitio del style entra con la nota, como en insert (el de fable del 20-dic)
      var Viejo := O.StyleName;
      if Viejo = '' then
        Viejo := O.ObjName;
      if AChild <> '' then
      begin
        if O.Parent.Child(NewName, O) <> nil then
          Exit(MsgFmt(SR_STYLES_PART_RENAME_DUP_FMT, [AStyle, NewName]));
      end
      else if Doc.FindStyle(NewName) <> nil then
        Exit(MsgFmt(SR_STYLES_RENAME_DUP_FMT, [NewName]));
      // escrito por el compositor de la casa: #N y trozos como el IDE
      Line := Doc.SetPropTrozos(O, AProp.Trim, TrozosDeLiteral(NewName), WasThere);
      Result := Doc.Guarda; // solo si el parser del IDE lee el resultado (9.B)
      if Result <> '' then
        Exit;
      // (la parte por SU nombre, el que buscan el control y FindStyleResource; no por la ruta de child)
      if AChild <> '' then
      begin
        // guardar recarga el arbol: la renombrada, por su ruta con el nombre nuevo
        var Tramos := AChild.Split(['\', '/'], TStringSplitOptions.ExcludeEmpty);
        Tramos[High(Tramos)] := NewName;
        Exit(MsgFmt(SN_STYLES_PART_RENAMED_FMT, [Viejo, AStyle, NewName, TPath.GetFileName(Doc.Path)]) +
          NotaDeParteHomonima(Doc, AStyle, NewName, Doc.Resolve(AStyle, string.Join('/', Tramos), Err)));
      end;
      Exit(MsgFmt(SN_STYLES_RENAMED_FMT,
        [AStyle, NewName, TPath.GetFileName(Doc.Path)]));
    end;
    if ADelete then
    begin
      if not Doc.DeleteProp(O, AProp.Trim) then
        Exit(MsgFmt(SN_STYLES_PROP_ABSENT_FMT, [AProp, AStyle, AChild]));
      Result := Doc.Guarda;
      if Result <> '' then
        Exit;
      Exit(MsgFmt(SN_STYLES_PROP_DELETED_FMT, [AProp, AStyle, IfThen(AChild <> '', '/' + AChild, ''),
        TPath.GetFileName(Doc.Path)]));
    end;
    // el valor como lo escribe el IDE (PonValorDeEstilo: un literal, por el compositor
    // de la casa), como hace delphi_designer set
    var EsLiteral: Boolean;
    Err := PonValorDeEstilo(Doc, O, AProp, AValue, Line, WasThere, EsLiteral);
    if Err <> '' then
      Exit(Err);
    // una propiedad que la clase no publica o un valor que no lee pasaba el
    // parser del IDE y FMX lo tiraba al cargar: en la app y en el .bin.style
    // no estaba (Hermes, completo de la 1.20.1). Lo juzga la pasada sin
    // cerrojo, y aqui sale sin escribir
    if ASoloJuicioFmx then
    begin
      // la que se pone, la ULTIMA de su objeto, como la aplica un set: el
      // lector de FMX aplica las propiedades en orden y una de detras la
      // pisaba (Width = 100 delante de Size.Width = 50 cargaba 50, y su
      // escritor no veia el cambio; V173b de la 1.23.1). Esta pasada no
      // escribe: donde queda en el fichero lo dice el escritor, en la otra
      Doc.Reparsea;
      O := Doc.Resolve(AStyle, AChild, Err);
      if O <> nil then
      begin
        var De, A: Integer;
        var EnOrden: TArray<string> := [];
        for var Rg in Doc.Propiedades(O, De, A) do
          if not SameText(Rg.Prop, AProp.Trim) then
            EnOrden := EnOrden + [Rg.Prop];
        ColocaComoElEscritor(EnOrden + [AProp.Trim], AProp.Trim);
      end;
      Err := NuevoIgnoradoPorFmx(Doc, NoCarga, (if O <> nil then O.ClassName_ else ''), AProp, WasThere);
      // lo que FMX ni siquiera puede cargar: pasaba set y lint, y solo build lo
      // negaba (TextSettings.FontColor = $FFFF0000; Hermes, test completo de la 1.21.0)
      if NoCarga <> '' then
        Exit(MsgFmt(SR_STYLES_FMX_NO_CARGARIA_FMT, [AProp.Trim, AValue.Trim, NoCarga]));
      if Err <> '' then
      begin
        var Pista := '';
        if ContainsText(AProp, 'Color') and TRegEx.IsMatch(AValue.Trim, '^[0-9A-Fa-f]{6,8}$') then
          Pista := MsgText(SN_STYLES_COLOR_SIN_X);
        Exit(MsgFmt(SR_STYLES_FMX_LO_IGNORARIA_FMT, [Err]) + Pista);
      end;
      // ...y como lo guarda su escritor, para la pasada que escribe
      AJuicio := JuicioDelEscritor;
      Exit('');
    end;
    // como lo guarda el escritor de FMX, el del IDE (V141 de la 1.23.1)
    var Nota := '';
    var ComoElEscritor := False;
    if not AJuicio.Preguntado then
      Nota := MsgText(SN_STYLES_SIN_ESCRITOR)
    else if (not AJuicio.Guarda) and (Length(AJuicio.EnOtras) > 0) then
    begin
      // la guarda en OTRAS (stored False: Width en Size.Width): se escriben
      // esas como el las escribe, cada una en su sitio, y la suya no; decia
      // STYLE-059 y quitaba la linea, ni el valor de antes ni el nuevo (V173b
      // de la 1.23.1, medido)
      var Escritas := '';
      Doc.Reparsea;
      O := Doc.Resolve(AStyle, AChild, Err);
      if O <> nil then
        Doc.DeleteProp(O, AProp.Trim);
      for var Pr in AJuicio.EnOtras do
      begin
        Doc.Reparsea;
        O := Doc.Resolve(AStyle, AChild, Err);
        if O = nil then
          Break;
        var Habia: Boolean;
        Doc.SetProp(O, Pr.Clave, Pr.Valor.Trim, Habia);
        if not Habia then
          ColocaComoElEscritor(AJuicio.Orden, Pr.Clave);
        Escritas := Escritas + IfThen(Escritas <> '', '; ', '') + Pr.Clave + ' = ' + Pr.Valor.Trim;
      end;
      Result := Doc.Guarda;
      if Result <> '' then
        Exit;
      Exit(MsgFmt(SN_STYLES_GUARDADA_EN_OTRAS_FMT, [AProp.Trim, AValue.Trim, Escritas]));
    end
    else if not AJuicio.Guarda then
    begin
      // el valor que ya da su clase: el escritor no lo guarda, y no se escribe
      if not WasThere then
        Exit(MsgFmt(SN_STYLES_NO_GUARDADA_FMT, [AProp.Trim, AValue.Trim,
          MsgText(SF_STYLES_NO_GUARDADA_SIN_ESCRIBIR)]));
      Doc.Reparsea;
      O := Doc.Resolve(AStyle, AChild, Err);
      if O <> nil then
        Doc.DeleteProp(O, AProp.Trim);
      Result := Doc.Guarda;
      if Result <> '' then
        Exit;
      Exit(MsgFmt(SN_STYLES_NO_GUARDADA_FMT, [AProp.Trim, AValue.Trim,
        MsgText(SF_STYLES_NO_GUARDADA_QUITADA)]));
    end
    else
    begin
      // un literal lo escribe el compositor de la casa como el IDE (sus
      // trozos y sus #N); lo demas, como lo escribe el
      if not EsLiteral and AJuicio.EnUnaLinea and (AJuicio.Valor <> AValue.Trim) then
      begin
        Doc.Reparsea;
        O := Doc.Resolve(AStyle, AChild, Err);
        var Habia: Boolean;
        if O <> nil then
          Line := Doc.SetProp(O, AProp.Trim, AJuicio.Valor, Habia);
        ComoElEscritor := True;
        Nota := MsgFmt(SN_STYLES_GUARDADA_COMO_FMT, [AProp.Trim, AJuicio.Valor, AValue.Trim,
          // la pista de las 8 cifras, si las que dio el agente son menos: por LA
          // gramatica (EsColorSinAlfa); se miraba si lo GUARDADO empezaba por x, y
          // xfff7dfc5 la llevaba (V173i de la 1.23.1, medido)
          IfThen(EsColorSinAlfa(AValue), MsgText(SF_STYLES_COLOR_8_CIFRAS), '')]);
      end;
      if not WasThere then
        ColocaComoElEscritor(AJuicio.Orden, AProp.Trim);
    end;
    // un set que deja el fichero como estaba (el mismo valor, o el escritor de FMX
    // guarda el que ya habia): ni se escribe ni se copia, y no se dice CHANGED
    // (Hermes, completo de la 1.27.0)
    if Doc.TextoDe(Doc.Lines) = Doc.TextoDe(Doc.Leidas) then
    begin
      var Como := '';
      if ComoElEscritor then
        Como := MsgFmt(SF_STYLES_SIN_CAMBIOS_GUARDA_FMT, [AProp.Trim, AJuicio.Valor, AValue.Trim]);
      Exit(MsgFmt(SN_STYLES_SIN_CAMBIOS_FMT, [LineaCitada(Line), AStyle, IfThen(AChild <> '', '/' + AChild, ''),
        TPath.GetFileName(Doc.Path), Como]));
    end;
    Result := Doc.Guarda;
    if Result <> '' then
      Exit;
    Result := MsgFmt(SN_STYLES_PROP_SET_FMT, [IfThen(WasThere, MsgText(SF_STYLE_CAMBIADA), MsgText(SF_STYLE_ANADIDA)), LineaCitada(Line),
      AStyle, IfThen(AChild <> '', '/' + AChild, ''), TPath.GetFileName(Doc.Path)]);
    if Nota <> '' then
      Result := Result + #10 + Nota;
  finally
    Doc.Free;
  end;
end;

function CloneStyle(const APath, AStyle, ANew: string): string;
var
  Doc: TStyleDoc;
  Src: TStyleObj;
  Nuevo: string;
begin
  // el nombre como lo lee set (NombreDeValor): clone lo tomaba tal cual y
  // negaba por sus comillas el nombre que set aceptaba (P5 de la segunda
  // revision de la 1.17.0)
  Nuevo := NombreDeValor(ANew);
  if Nuevo = '' then
    Exit(MsgFmt(SR_STYLES_NEED_NAME_FMT, [MsgText(SF_STYLES_LO_NUEVO_ESTILO)]));
  Result := NombreDeEstiloQueNoVale(Nuevo);
  if Result <> '' then
    Exit;
  Result := TStyleDoc.Lee(APath, Doc);
  if Result <> '' then
    Exit;
  try
    // por EL lector de un estilo por su StyleName (Resolve): clone y delete
    // tenian su propio "no hay" (STYLE-027), gemelo del de get y set
    var Err: string;
    Src := Doc.Resolve(AStyle, '', Err);
    if Src = nil then
      Exit(Err);
    if Doc.FindStyle(Nuevo) <> nil then
      Exit(MsgFmt(SR_STYLES_NAME_TAKEN_FMT, [Nuevo]));
    Doc.CloneStyle(Src, Nuevo);
    Result := Doc.Guarda;
    if Result <> '' then
      Exit;
    Src := Doc.FindStyle(Nuevo);
    Result := MsgFmt(SN_STYLES_CLONED_FMT, [Nuevo, AStyle, Src.StartLine, Src.EndLine,
      TPath.GetFileName(Doc.Path)]);
  finally
    Doc.Free;
  end;
end;

{ ---- delete ---- }

{ A whole style out of the file. The copy PatchSaveText leaves in
  __delphi-patch is the way back (delphi_move it over the file). Field
  2026-08-23: cleaning a test clone took delphi_delete of the .style plus a
  delphi_move of the backup - two calls and a whole-file swap for one block. }
function DeleteStyle(const APath, AStyle, AChild: string; ASoloJuicioFmx: Boolean = False): string;
var
  Doc: TStyleDoc;
  Src: TStyleObj;
  First, Last, N: Integer;
begin
  // un estilo entero no se juzga (nada suyo queda que FMX pueda ignorar)
  if ASoloJuicioFmx and (AChild.Trim = '') then
    Exit('');
  Result := TStyleDoc.Lee(APath, Doc);
  if Result <> '' then
    Exit;
  try
    var Err: string;
    Src := Doc.Resolve(AStyle, AChild.Trim, Err);
    if Src = nil then
      Exit(Err);
    First := Src.StartLine;
    Last := Src.EndLine;
    N := Length(Doc.Styles);
    // con child, UNA parte del estilo y lo que lleva dentro (C9 de la 1.32.0: solo se
    // borraba un estilo entero, y quitar una parte se hacia con delphi_textedit)
    Doc.DeleteStyle(Src);
    if AChild.Trim <> '' then
    begin
      // lo que FMX no podria cargar sin ella (si con ella cargaba), antes de escribir
      if ASoloJuicioFmx then
      begin
        var NoCarga: string;
        NuevoIgnoradoPorFmx(Doc, NoCarga);
        if NoCarga <> '' then
          Exit(MsgFmt(SR_STYLES_PARTE_NO_CARGARIA_FMT, [AChild.Trim, AStyle, NoCarga]));
        Exit('');
      end;
      Result := Doc.Guarda;
      if Result <> '' then
        Exit;
      Exit(MsgFmt(SN_STYLES_PARTE_BORRADA_FMT, [AChild.Trim, AStyle, First, Last, TPath.GetFileName(Doc.Path)]));
    end;
    Result := Doc.Guarda;
    if Result <> '' then
      Exit;
    Result := MsgFmt(SN_STYLES_DELETED_FMT, [AStyle, First, Last,
      TPath.GetFileName(Doc.Path), N - 1]);
  finally
    Doc.Free;
  end;
end;

{ insert (C9 de la 1.32.0, un informe de campo): una parte NUEVA de un estilo - un objeto
  de clase AClase con su StyleName ANombre y sus props ('Prop=valor;...', cada valor como
  lo escribe set) - la ultima de las de la parte AChild ('' = el estilo mismo), como la
  escribe el IDE: 'object TClase', su StyleName y sus propiedades una sangria mas
  adentro. El juez: lo que FMX ignoraria o no podria cargar con ella (NuevoIgnoradoPorFmx:
  una clase o una propiedad que no tiene), en la pasada sin cerrojo (ASoloJuicioFmx).
  Se hacia reescribiendo el bloque a mano con delphi_textedit }
function InsertaParte(const APath, AStyle, AChild, AClase, ANombre, AProps: string;
  var AJuicio: TJuicioDelEscritor; ASoloJuicioFmx: Boolean = False): string;
var
  Doc: TStyleDoc;
  Props, Valores: TArray<string>;
begin
  // sin style, un estilo NUEVO de primer nivel, dentro del TStyleContainer: el mismo escritor, el
  // mismo juez y el mismo compositor que una parte (A24 de la 1.36, informe de campo de fable: solo
  // se podia con clone de uno parecido y borrando sus partes); child sin style no lo nombra nada
  var EstiloNuevo := AStyle.Trim = '';
  if EstiloNuevo and (AChild.Trim <> '') then
    Exit(MsgText(SR_STYLES_NEED_STYLE));
  if AClase.Trim = '' then
    Exit(MsgText(SR_STYLES_PARTE_SIN_CLASE));
  if not EsIdentificador(AClase.Trim, False) then
    Exit(MsgFmt(SR_STYLES_PARTE_CLASE_FMT, [AClase]));
  var Nombre := NombreDeValor(ANombre);
  if (Nombre = '') and EstiloNuevo then
    Exit(MsgFmt(SR_STYLES_NEED_NAME_FMT, [MsgText(SF_STYLES_LO_NUEVO_ESTILO)]));
  if Nombre = '' then
    Exit(MsgFmt(SR_STYLES_NEED_NAME_FMT, [MsgText(SF_STYLES_LO_NUEVO_PARTE)]));
  Result := NombreDeEstiloQueNoVale(Nombre);
  if Result <> '' then
    Exit;
  Props := [];
  Valores := [];
  if AProps.Trim <> '' then
  begin
    Result := ParesDeEstado(AProps, Props, Valores);
    if Result <> '' then
      Exit;
    for var I := 0 to High(Props) do
    begin
      // su nombre va en name; cada valor, como lo toma set (su gramatica, de una linea)
      if SameText(Props[I], 'StyleName') then
        Exit(MsgText(SR_STYLES_PARTE_STYLENAME));
      if not EsIdentificador(Props[I], True) then
        Exit(MsgFmt(SR_STYLES_PROP_CHARS_FMT, [Props[I]]));
      if Valores[I].Contains(#10) or Valores[I].Contains(#13) then
        Exit(MsgText(SR_STYLES_VALUE_LINE));
      if not ValidStyleValue(Valores[I]) then
        Exit(MsgFmt(SR_STYLES_VALUE_GRAMMAR_FMT, [Valores[I].Trim]));
    end;
  end;
  // el PRIMER estilo de un proyecto: el fichero, con el (R4 de la 1.38; el completo de la 1.37
  // gasto seis llamadas en sembrarlo con delphi_textedit)
  var FicheroNuevo := EstiloNuevo and not TFile.Exists(APath);
  if FicheroNuevo then
    Doc := TStyleDoc.Nuevo(APath)
  else
    Result := TStyleDoc.Lee(APath, Doc);
  if Result <> '' then
    Exit;
  try
    var Err, Ruta, DeEstilo: string;
    var Padre: TStyleObj;
    if EstiloNuevo then
    begin
      // dentro del contenedor de la raiz (68 de los 70 .style de texto de la maquina empiezan por el)
      Padre := Doc.Root;
      if not SameText(Padre.ClassName_, 'TStyleContainer') then
        Exit(MsgFmt(SR_STYLES_SIN_CONTENEDOR_FMT, [TPath.GetFileName(Doc.Path),
          IfThen(Padre.ClassName_ <> '', Padre.ClassName_, '-')]));
      // su nombre, el de ningun otro estilo del fichero, como clone (STYLE-007); el de una parte de
      // otro estilo lo dice despues el juez de FMX (STYLE-082)
      if Doc.FindStyle(Nombre) <> nil then
        Exit(MsgFmt(SR_STYLES_NAME_TAKEN_FMT, [Nombre]));
      DeEstilo := Nombre;
      Ruta := '';
    end
    else
    begin
      Padre := Doc.Resolve(AStyle, AChild.Trim, Err);
      if Padre = nil then
        Exit(Err);
      // su nombre no puede ser ya el de una HERMANA, que child= no distinguiria; el de una parte de otro
      // sitio del style entra, y la nota dice a cual encuentra quien lo busque (NotaDeParteHomonima)
      DeEstilo := AStyle;
      Ruta := IfThen(AChild.Trim <> '', AChild.Trim + '/', '') + Nombre;
      if Padre.Child(Nombre) <> nil then
        Exit(MsgFmt(SR_STYLES_PARTE_YA_ESTA_FMT, [Nombre, AStyle + IfThen(AChild.Trim <> '', '/' + AChild.Trim, '')]));
    end;
    // la cabecera, su StyleName y su end, delante del end de su padre
    var Lineas := Copy(Doc.Lines);
    var Sangria := SangriaDeNivel(Padre.Depth + 1);
    // (la pasada que escribe, con lo que juzgo la otra: el bloque como lo escribe el
    // escritor de FMX, sus propiedades en su orden; sin el, el nuestro)
    var DelEscritor := not ASoloJuicioFmx and (Length(AJuicio.Lineas) > 0);
    var Bloque: TArray<string> := [Sangria + ComponeLineaDeObjeto('object', '', AClase.Trim)];
    if DelEscritor then
      Bloque := Bloque + AJuicio.Lineas
    else
      Bloque := Bloque + LineasDePropiedad(SangriaDeNivel(Padre.Depth + 2), 'StyleName', TrozosDeLiteral(Nombre));
    Bloque := Bloque + [Sangria + 'end'];
    Insert(Bloque, Lineas, Padre.EndLine - 1);
    Doc.SetLines(Lineas);
    // ...y sus propiedades, por EL compositor de set
    for var I := 0 to High(Props) do
    begin
      if DelEscritor then
        Break;
      Doc.Reparsea;
      var O := Doc.Resolve(DeEstilo, Ruta, Err);
      if O = nil then
        Exit(Err);
      var Linea: string;
      var Habia, EsLiteral: Boolean;
      Result := PonValorDeEstilo(Doc, O, Props[I], Valores[I], Linea, Habia, EsLiteral);
      if Result <> '' then
        Exit;
    end;
    Doc.Reparsea;
    if ASoloJuicioFmx then
    begin
      var NoCarga: string;
      Err := NuevoIgnoradoPorFmx(Doc, NoCarga);
      if (NoCarga <> '') and EstiloNuevo then
        Exit(MsgFmt(SR_STYLES_ESTILO_NO_CARGARIA_FMT, [Nombre, NoCarga]));
      if NoCarga <> '' then
        Exit(MsgFmt(SR_STYLES_PARTE_NO_CARGARIA_FMT, [Ruta, AStyle, NoCarga]));
      if Err <> '' then
        Exit(MsgFmt(SR_STYLES_FMX_LO_IGNORARIA_FMT, [Err]));
      // ...y como la escribe el escritor de FMX, el del IDE: sus propiedades en SU orden y
      // con SUS valores. Cada una iba tras StyleName (SetPropTrozos) y salian al reves
      // (C5 del revisor de la 1.32.0). La parte nueva, por su POSICION en lo escrito
      // (ObjetosEmparejados: el escritor no nombra los objetos), como en set
      var DocE := ComoLoEscribeFmx(Doc, Doc.Lines);
      if DocE <> nil then
      begin
        try
          var OE := ObjetoEmparejado(Doc, DocE, Doc.Resolve(DeEstilo, Ruta, Err));
          if OE <> nil then
          begin
            // con la sangria de su sitio en el fichero
            var Delta := Length(Sangria) - Length(LeadingWhite(DocE.Lines[OE.StartLine - 1]));
            var De, A: Integer;
            AJuicio.Lineas := [];
            for var Rg in DocE.Propiedades(OE, De, A) do
              for var J := Rg.Ini to Rg.Fin do
              begin
                var L := DocE.Lines[J];
                if Delta > 0 then
                  L := StringOfChar(' ', Delta) + L
                else if (Delta < 0) and (Length(LeadingWhite(L)) >= -Delta) then
                  L := Copy(L, 1 - Delta, MaxInt);
                AJuicio.Lineas := AJuicio.Lineas + [L];
              end;
            AJuicio.Preguntado := True;
          end;
        finally
          DocE.Free;
        end;
      end;
      Exit('');
    end;
    if FicheroNuevo then
      CrearCarpeta(TPath.GetDirectoryName(Doc.Path));
    Result := Doc.Guarda;
    if Result <> '' then
      Exit;
    var Nueva := Doc.Resolve(DeEstilo, Ruta, Err);
    var NotaNuevo := (if FicheroNuevo then MsgFmt(SN_STYLES_FICHERO_NUEVO_FMT, [TPath.GetFileName(Doc.Path)]) else '');
    if EstiloNuevo and AJuicio.Preguntado then
      Exit(NotaNuevo + MsgFmt(SN_STYLES_ESTILO_INSERTADO_FMT, [Nombre, AClase.Trim, (if Nueva <> nil then Nueva.StartLine else 0),
        (if Nueva <> nil then Nueva.EndLine else 0), TPath.GetFileName(Doc.Path)]));
    if EstiloNuevo then
      Exit(NotaNuevo + MsgFmt(SN_STYLES_ESTILO_INSERTADO_SIN_FMX_FMT, [Nombre, AClase.Trim,
        (if Nueva <> nil then Nueva.StartLine else 0), (if Nueva <> nil then Nueva.EndLine else 0),
        TPath.GetFileName(Doc.Path)]));
    // sin el escritor de FMX no se le pregunto: no se dice que la carga (C6 del revisor)
    if not AJuicio.Preguntado then
      Exit(MsgFmt(SN_STYLES_PARTE_INSERTADA_SIN_FMX_FMT, [Ruta, AClase.Trim, AStyle,
        (if Nueva <> nil then Nueva.StartLine else 0), (if Nueva <> nil then Nueva.EndLine else 0),
        TPath.GetFileName(Doc.Path)]) + NotaDeParteHomonima(Doc, AStyle, Nombre, Nueva));
    Result := MsgFmt(SN_STYLES_PARTE_INSERTADA_FMT, [Ruta, AClase.Trim, AStyle,
      (if Nueva <> nil then Nueva.StartLine else 0), (if Nueva <> nil then Nueva.EndLine else 0),
      TPath.GetFileName(Doc.Path)]) + NotaDeParteHomonima(Doc, AStyle, Nombre, Nueva);
  finally
    Doc.Free;
  end;
end;

function RcPathsDenied(const ARc: string): string; forward; // la segunda barrera de build: el lint le pregunta tambien
function RcNoEsLista(const ARc: string): string; forward; // V54: el .rc de delphi_styles debe ser una lista blanca

{ LOS .rc de una carpeta de estilos, por EL recorredor (no cruza enlaces):
  los que juzga el lint y de los que build compila uno; y la negativa cuando
  hay mas de uno. Build compilaba el primero que listaba Windows, sin decirlo,
  y lint los juzgaba todos (R12 de la 1.27). Un .rc por carpeta es regla de
  la casa: el IDE no tiene carpeta de estilos, no hay juez al que preguntar. }
function RcDeLaCarpeta(const ADir: string; out ADenegado: string): TArray<string>;
begin
  Result := WalkFiles(ADir, ['*.rc'], False, False);
  ADenegado := '';
  if Length(Result) > 1 then
  begin
    var Nombres: TArray<string> := [];
    for var R in Result do
      Nombres := Nombres + [TPath.GetFileName(R)];
    TArray.Sort<string>(Nombres);
    ADenegado := MsgFmt(SR_STYLES_VARIOS_RC_FMT, [Length(Result), string.Join(', ', Nombres)]);
  end;
end;

{ ---- lint ---- }

{ Lo que el lint mira de UN proyecto (project= su .dproj, .dpr o .dpk): las
  unidades que lee dcc por el in '...' de su fuente principal (LecturasDelIn, el
  juez del build), las que nombra sin in y estan en la carpeta del proyecto,
  donde dcc las encuentra por su nombre (V107; revisores de la 1.31.1: un
  "uses Main;" con Main.pas al lado no se leia), y los .fmx de cada una
  (DesignersDeUnidad, su nombrador), cada uno una vez. Se recorria la carpeta
  del proyecto entera, con los de al lado:
  STYLE-072 lo decia y no habia como pedir uno solo (revisor del paisaje de la
  1.31.1). Los designers de una unidad que no se lee no se buscan: decir cuales
  hay seria un oraculo (la unidad cuenta como negada en el paseo). '' o la
  negativa. }
function FicherosDelProyecto(const AProject: string; out AFicheros: TArray<string>): string;
var
  Dpr, Dproj: string;
  Unidades, Escritas, Rutas, SinIn: TArray<string>;

  procedure Pon(const ARuta: string);
  begin
    for var Y in AFicheros do
      if SameFileName(Y, ARuta) then
        Exit;
    AFicheros := AFicheros + [ARuta];
  end;

begin
  AFicheros := [];
  Result := ResolveProjectPair(AProject, Dpr, Dproj);
  if Result = '' then
    Result := ReadPathDenied(Dpr);
  if Result = '' then
    Result := LecturasDelIn(Dpr, Unidades, Escritas, Rutas, SinIn);
  if Result <> '' then
    Exit;
  for var N in SinIn do
  begin
    var EnSuCarpeta := TPath.Combine(TPath.GetDirectoryName(Dpr), N + '.pas');
    if TFile.Exists(EnSuCarpeta) then
      Rutas := Rutas + [EnSuCarpeta];
  end;
  for var R in Rutas do
    if R <> '' then
    begin
      Pon(R);
      if ReadPathDenied(R) = '' then
        for var D in DesignersDeUnidad(R) do
          if EsDesignerFmx(D) and TFile.Exists(D) then
            Pon(D);
    end;
end;

function LintStyles(const APath, AProject: string): string;
var
  Dir, ProjDir, F, Enc, Text, N, Sect, Key: string;
  Files: TArray<string>;
  Doc: TStyleDoc;
  O: TStyleObj;
  Names, Defaults: TDictionary<string, string>;
  Partes: TArray<string>; // los de dentro de cada style, por los que FMX tambien encuentra (NombresParaFmx)
  MotivoDefecto: string; // sin el estilo por defecto, por que (STYLE-017)
  Seen: TDictionary<string, Integer>;
  Ret, Issue: TJSONObject;
  Dups, Missing, Tokens, Rc, SinNombre, ComoEstilo, PorFmx, Formas, NoCargan, ConStyleBookF, SinAlfa,
    Pisados: TJSONArray;
  Colores: TArray<TColorSinAlfa>;
  Ignorado: TArray<TIgnoradoPorFmx>;
  NoCarga: string;
  CarganTodos, ConAlfaTodos, SinPisados: Boolean;
  NIgnorados, NFormas: Integer;
  M: TMatch;
  Lines: TArray<string>;
  I: Integer;
  Ini: TMemIniFile;
  Sections, Keys, AllKeys: TStringList;
  Standard, Used: Integer;
  D: string;
  DelProyecto: TArray<string>; // con project= un fichero, lo suyo (FicherosDelProyecto)
  EsUnProyecto: Boolean;

  // una form que va aparte (formsWithAStyleBook), una vez: la dicen sus
  // lineas y el codigo de su unidad (V153)
  procedure Aparte(const AForm: string);
  begin
    var Ruta := MaskDriveText('', AForm);
    for var V in ConStyleBookF do
      // LA igualdad de dos rutas, la de NTFS (SameFileName): SameText solo pliega
      // ASCII (C14 del cierre de la 1.28)
      if SameFileName(V.Value, Ruta) then
        Exit;
    ConStyleBookF.Add(Ruta);
  end;

begin
  Dir := StylesDirOf(APath);
  Files := TextStylesIn(Dir);
  if Length(Files) = 0 then
    Exit(NingunEstiloDeTexto(Dir));
  if AProject.Trim <> '' then
  begin
    // uno que no esta es NOT_FOUND, y lo que se recorre pasa por la puerta de
    // LEER: se recorria otra carpeta (o la del proceso) contestando ok:true
    // (quinta revision)
    if not TDirectory.Exists(AProject) and not TFile.Exists(AProject) then
      Exit(MsgFmt(SR_STYLES_PROJECT_NO_EXISTE_FMT, [AProject]));
    if TDirectory.Exists(AProject) then
      ProjDir := TPath.GetFullPath(AProject)
    else
      ProjDir := TPath.GetDirectoryName(TPath.GetFullPath(AProject));
    Result := ReadPathDenied(ProjDir);
    if Result <> '' then
      Exit;
  end
  else
    ProjDir := TPath.GetDirectoryName(Dir); // the styles folder's parent
  // un proyecto se lee por lo suyo, no por su carpeta (FicherosDelProyecto)
  EsUnProyecto := (AProject.Trim <> '') and TFile.Exists(AProject);
  if EsUnProyecto then
  begin
    Result := FicherosDelProyecto(AProject, DelProyecto);
    if Result <> '' then
      Exit;
  end;
  Names := TDictionary<string, string>.Create;
  Defaults := TDictionary<string, string>.Create;
  Seen := TDictionary<string, Integer>.Create;
  Ret := TJSONObject.Create;
  Dups := TJSONArray.Create;
  Missing := TJSONArray.Create;
  Tokens := TJSONArray.Create;
  Rc := TJSONArray.Create;
  SinNombre := TJSONArray.Create;
  ComoEstilo := TJSONArray.Create;
  ConStyleBookF := TJSONArray.Create;
  PorFmx := TJSONArray.Create;
  NoCargan := TJSONArray.Create;
  Formas := TJSONArray.Create;
  SinAlfa := TJSONArray.Create;
  Pisados := TJSONArray.Create;
  NIgnorados := 0;
  NFormas := 0;
  try
    // 1) style names per file + duplicates
    // (uno que no se deja leer se dice y no tumba a los demas: las pasadas de abajo
    // miran solo los legibles; Z3b#8 de la 1.35, medido: SYS-027 y se perdia todo)
    var Legibles: TArray<string> := nil;
    var Ilegibles: TArray<string> := nil;
    var Motivos: TArray<string> := nil; // lo que dijo su lector (TextoDeDesigner), enmascarado
    for F in Files do
    begin
      try
        Doc := TStyleDoc.Create(F);
      except
        on E: Exception do
        begin
          Ilegibles := Ilegibles + [TPath.GetFileName(F)];
          Motivos := Motivos + [MaskDriveText('', E.Message)];
          Continue;
        end;
      end;
      Legibles := Legibles + [F];
      try
        // uno que el parser del IDE no lee por lineas como este lector: sus
        // nombres saldrian de otras lineas (DSGN-160). Se dice y no se cuenta
        var Forma := Doc.FormaDistinta;
        if Forma <> '' then
        begin
          Issue := TJSONObject.Create;
          Issue.AddPair('file', TPath.GetFileName(F));
          Issue.AddPair('reason', Forma);
          Formas.AddElement(Issue);
          Inc(NFormas);
          Continue;
        end;
        Seen.Clear;
        for O in Doc.Styles do
        begin
          // sin StyleName FMX no lo encuentra nunca: se apunta (se saltaba en
          // silencio; Hermes, punto 9 de la 1.18.2)
          if O.StyleName = '' then
          begin
            Issue := TJSONObject.Create;
            Issue.AddPair('file', TPath.GetFileName(F));
            Issue.AddPair('class', O.ClassName_);
            Issue.AddPair('lines', Format('%d-%d', [O.StartLine, O.EndLine]));
            SinNombre.AddElement(Issue);
            Continue;
          end;
          N := ClaveDeEstilo(O.StyleName);
          if Seen.ContainsKey(N) then
          begin
            Issue := TJSONObject.Create;
            Issue.AddPair('file', TPath.GetFileName(F));
            Issue.AddPair('style', O.StyleName);
            Issue.AddPair('lines', MsgFmt(SF_STYLE_LINEAS_Y_FMT, [Seen[N], O.StartLine]));
            Dups.AddElement(Issue);
          end
          else
            Seen.Add(N, O.StartLine);
          Names.AddOrSetValue(N, TPath.GetFileName(F));
        end;
        Partes := Partes + Doc.Root.NombresParaFmx;
      finally
        Doc.Free;
      end;
    end;
    // 2) StyleLookup used by the project against names + platform defaults
    // (sin ellos, por que: uno que no sale corria el conversor dos veces, aqui
    // y para la nota, que decia siempre que faltaba; A21 de la 1.29)
    for D in PlatformDefaultStyleNames(MotivoDefecto) do
      Defaults.AddOrSetValue(D, '');
    // los nombres que SI hay, para el casi bien escrito de cada uno que falta (didYouMean,
    // el mismo de delphi_designer lint: Hermes, dirigido de la 1.29)
    var Conocidos := Names.Keys.ToArray + Defaults.Keys.ToArray;
    Standard := 0;
    Used := 0;
    var FmxMirados := 0;
    var PasMirados := 0;
    var Negados := 0;
    // los proyectos cuyos forms mezcla el veredicto: sin project=, la carpeta de
    // encima de la de estilos, que en un repo es la buena (Styles junto a
    // codigofuente\X.dproj) y con un .style suelto en una carpeta de proyectos los
    // recorria todos sin decirlo (S7 de la 1.32: STYLE-072, el valor por defecto se
    // queda; cambiarlo dejaba sin cruce el caso del repo, medido en test_styles)
    var Proyectos := 0;
    // con project= un proyecto, lo suyo; si no, la carpeta (y STYLE-072 si mezcla)
    var Mirar: TArray<string> := [];
    if EsUnProyecto then
      Mirar := DelProyecto
    else if TDirectory.Exists(ProjDir) then
      // por EL recorredor, como el de los .rc de abajo: no baja por un enlace
      // a lo que no se puede leer y una carpeta ilegible no corta el paseo (la
      // RTL abortaba al primer fallo; revisor de P2b, B3)
      // El filtro COMPARTIDO, no una lista propia: esta era el tercer
      // emisor de "que carpetas se saltan" y no conocia __delphi-temp ni
      // las carpetas de compilacion (auditoria 2026-09-21); dentro del paseo
      // (WalkBajoLaRaiz, V114 de la 1.23.1)
      Mirar := WalkBajoLaRaiz(ProjDir, ['*.*']);
    // la asignacion de un StyleLookup en un .pas, compilada UNA vez: se compilaba en cada
    // linea de cada .pas del proyecto (W2 de la 1.35)
    var RLookupPas := TRegEx.Create('StyleLookup\s*:=\s*([^;]+);', [roIgnoreCase]);
    for F in Mirar do
      begin
        // la extension como NTFS (TieneExtension): EndsWith con IgnoreCase es
        // el locale (C5 del cierre de la 1.26)
        var EsFmx := TieneExtension(F, ['.fmx']);
        var EsPas := TieneExtension(F, ['.pas']);
        if TieneExtension(F, ['.dproj']) and (ReadPathDenied(F) = '') then
          Inc(Proyectos);
        if not (EsFmx or EsPas) then
          Continue;
        if ReadPathDenied(F) <> '' then
        begin
          Inc(Negados);
          Continue;
        end;
        if EsFmx then
          Inc(FmxMirados)
        else
          Inc(PasMirados);
        // El lector de la CASA, con el encoding REAL. Leia como UTF-8
        // estricto "porque los lookups son ASCII" - pero el FICHERO no lo es:
        // un solo .pas en CP1252 con un acento tumbaba el lint entero con
        // "No mapping for the Unicode character" (medido en vivo 2026-09-21).
        var EncF: string;
        Text := PatchLoadText(F, EncF);
        if EsPas then
          Text := BlankComments(Text); // a lookup in a comment is not a lookup
        Lines := SplitToLines(Text); // las lineas como las numera delphi_read
        // EL lector de un literal de form (#N y trozos incluidos): con la regex
        // '([^']+)' un 'card'#115'tyle' se leia 'card' (2.2 de la 1.18.0). En
        // un .pas, la asignacion; en un form, EL lector de sus StyleLookup
        // (Lsp.Styles.LookupsDeForm, el de la nota del disenador): uno con un
        // StyleBook que no se lee no se juzga, y sus lookups del StyleBook
        // salian como faltas (V123 de la 1.23.1, medido); un frame, el de la
        // form que lo aloja (LookupsDeDesigner, V151)
        var Lookups: TArray<TLookupDeForm> := [];
        if EsPas then
        begin
          for I := 0 to High(Lines) do
          begin
            M := RLookupPas.Match(Lines[I]);
            var LP: TLookupDeForm;
            if M.Success and LeeLiteralDeForm(M.Groups[1].Value.Trim, LP.Lookup) and (LP.Lookup <> '') then
            begin
              LP.Componente := '';
              LP.Linea := I + 1;
              Lookups := Lookups + [LP];
            end;
          end;
          // el codigo de una unidad cuya form toma sus estilos de un StyleBook
          // que no se lee, o que es un frame: tampoco se juzga, y la form va
          // aparte. La misma respuesta decia de la form que no se juzgaba y
          // daba por faltas los de su codigo (V153 de la 1.23.1, medido). Su
          // designer, el que nombra su {$R} (InspectUnit)
          var Unidad: TUnitInfo;
          var Inspeccion := '';
          if Length(Lookups) > 0 then
          try
            Inspeccion := InspectUnit(F, Unidad);
          except
            // su designer no se deja leer (la puerta lo niega: un enlace duro):
            // la negativa saltaba como excepcion y el lint de TODO el proyecto
            // salia GUARD-042 (V173j de la 1.23.1, medido). Es una form que no
            // se lee aqui: va aparte, por su nombrador, y su codigo no se juzga
            for var Dsg in DesignersDeUnidad(F) do
              if EsDesignerFmx(Dsg) and TFile.Exists(Dsg) then
              begin
                Aparte(Dsg);
                Lookups := [];
                Break;
              end;
            Inspeccion := '-';
          end;
          if (Length(Lookups) > 0) and (Inspeccion = '') and Unidad.IsDesigner and
             EsDesignerFmx(Unidad.Designer) and TFile.Exists(Unidad.Designer) then
          begin
            var EncD: string;
            var ConStyleBookPas := False;
            // por la MISMA puerta que el paseo de arriba, y un designer que niega
            // o no se deja leer es una form que no se lee aqui: su codigo no se
            // juzga y va aparte. Su negativa saltaba como excepcion y el lint de
            // TODO el proyecto salia GUARD-042 por un enlace duro (V173j de la
            // 1.23.1, medido)
            var Leido := ReadPathDenied(Unidad.Designer) = '';
            if Leido then
            try
              LookupsDeDesigner(Unidad.Designer, SplitToLines(PatchLoadText(Unidad.Designer, EncD)),
                ConStyleBookPas, True);
            except
              Leido := False;
            end;
            if not Leido then
              ConStyleBookPas := True;
            if ConStyleBookPas then
            begin
              Aparte(Unidad.Designer);
              Lookups := [];
            end;
          end;
        end
        else
        begin
          // un componente con el StyleName de uno de estos estilos: la
          // confusion con StyleLookup (1.20.1), una pista aparte; la regex de la linea,
          // compilada una vez por form (Z3b#2 de la 1.35)
          var RProp := RegexDeLineaDePropiedad;
          for I := 0 to High(Lines) do
          begin
            var Prop, Valor, Nombre: string;
            if LineaDePropiedadCon(RProp, Lines[I], Prop, Valor) and SameText(Prop, 'StyleName') and
               LeeLiteralDeForm(Valor, Nombre) and Names.ContainsKey(ClaveDeEstilo(Nombre)) then
            begin
              Issue := TJSONObject.Create;
              Issue.AddPair('styleName', Nombre);
              Issue.AddPair('path', F);
              Issue.AddPair('line', TJSONNumber.Create(I + 1));
              ComoEstilo.AddElement(Issue);
            end;
          end;
          var ConStyleBook: Boolean;
          Lookups := LookupsDeDesigner(F, Lines, ConStyleBook);
          if ConStyleBook then
          begin
            Aparte(F);
            Lookups := [];
          end;
        end;
        for var L in Lookups do
        begin
          Inc(Used);
          N := ClaveDeEstilo(L.Lookup);
          if Names.ContainsKey(N) or (IndexStr(N, Partes) >= 0) then
            Continue;
          if Defaults.ContainsKey(N) then
          begin
            Inc(Standard);
            Continue;
          end;
          Issue := TJSONObject.Create;
          Issue.AddPair('lookup', L.Lookup);
          // la ruta, para agruparlos por carpeta y fichero al final (el
          // organizador enmascara la carpeta)
          Issue.AddPair('path', F);
          Issue.AddPair('line', TJSONNumber.Create(L.Linea));
          var Parecido := NombreParecido(L.Lookup, Conocidos);
          if Parecido <> '' then
            Issue.AddPair('didYouMean', Parecido);
          Missing.AddElement(Issue);
        end;
      end;
    // 3) design tokens: every key must exist in every theme section
    for F in TDirectory.GetFiles(Dir, '*.ini') do
    begin
      if SinMayusculas(F).Contains('rules') or not SinMayusculas(F).Contains('token') then
        Continue;
      // como el primer paso: lo que la jaula no deja leer no se mira
      if LugarDeLecturaDenegado(F, [ltJaula]) <> '' then
        Continue;
      Ini := TMemIniFile.Create('');
      Sections := TStringList.Create;
      Keys := TStringList.Create;
      AllKeys := TStringList.Create;
      try
        // por la puerta de leer y su detector (era el TMemIniFile con el
        // fichero, en UTF-8 a ciegas); Keys solo presta su lista aqui
        Keys.Text := LeeTexto(F, [ltJaula]);
        Ini.SetStrings(Keys);
        AllKeys.Sorted := True;
        AllKeys.Duplicates := dupIgnore;
        Ini.ReadSections(Sections);
        for Sect in Sections do
        begin
          Ini.ReadSection(Sect, Keys);
          for Key in Keys do
            AllKeys.Add(Key);
        end;
        for Sect in Sections do
          for Key in AllKeys do
            if not Ini.ValueExists(Sect, Key) then
            begin
              Issue := TJSONObject.Create;
              Issue.AddPair('file', TPath.GetFileName(F));
              Issue.AddPair('theme', Sect);
              Issue.AddPair('token', Key);
              Tokens.AddElement(Issue);
            end;
      finally
        AllKeys.Free;
        Keys.Free;
        Sections.Free;
        Ini.Free;
      end;
    end;
    // 4) .rc entries pointing at files that do not exist. Por EL recorredor:
    // un .rc que fuese un enlace a fuera se leia detras (medida M1). Y mas de
    // uno, la negativa de build (RcDeLaCarpeta, R12 de la 1.27)
    var VariosRc: string;
    var LosRc := RcDeLaCarpeta(Dir, VariosRc);
    if VariosRc <> '' then
    begin
      // sin "rc": son varios, y la negativa los nombra
      Issue := TJSONObject.Create;
      Issue.AddPair('refused', VariosRc);
      Rc.AddElement(Issue);
    end;
    for F in LosRc do
    begin
      Text := PatchLoadText(F, Enc);
      // EL lector del .rc (Lsp.Styles.LeeRc): cada recurso con su fichero,
      // tambien con banderas delante; solo veia 'X RCDATA "f"'. Lo que la
      // jaula no deja leer no se mira, ni si existe; un fichero que es una
      // macro (X RCDATA F) no se sabe cual es: no se dice que falte
      for var Entrada in LeeRc(Text).Entradas do
      begin
        if (Entrada.Clase <> crRecurso) or Entrada.PorMacro then
          Continue;
        var Esta := False;
        try
          // desde la carpeta del .rc, por EL resolutor ("\x" y "X:y" se
          // miraban en la unidad del PROCESO); lo que no se resuelve, no esta
          var Ruta := RutaDesde(TPath.GetDirectoryName(F), Entrada.Fichero);
          Esta := ExisteYSeLee(Ruta);
        except
          // una ruta que no es ruta: no esta
        end;
        if Esta then
          Continue;
        Issue := TJSONObject.Create;
        Issue.AddPair('rc', TPath.GetFileName(F));
        Issue.AddPair('resource', Entrada.Nombre);
        Issue.AddPair('missing', Entrada.Fichero);
        Rc.AddElement(Issue);
      end;
      // y el juicio de la segunda barrera de build, el MISMO (RcPathsDenied):
      // un fichero dentro de la jaula pero fuera de la carpeta de estilos
      // existe, y build lo niega (STYLE-052); el lint lo daba por bueno
      // (revisor de la 1.20.2: dos jueces de la misma entrada)
      var Negado := RcPathsDenied(F);
      if Negado <> '' then
      begin
        Issue := TJSONObject.Create;
        Issue.AddPair('rc', TPath.GetFileName(F));
        Issue.AddPair('refused', Negado);
        Rc.AddElement(Issue);
      end;
      // V54: y que sea una LISTA blanca (lo exige build; el lint lo dice)
      var NoLista := RcNoEsLista(F);
      if NoLista <> '' then
      begin
        Issue := TJSONObject.Create;
        Issue.AddPair('rc', TPath.GetFileName(F));
        Issue.AddPair('refused', NoLista);
        Rc.AddElement(Issue);
      end;
    end;
    // lo que FMX se traga al cargar cada fichero (IgnoradoPorFmx): una
    // propiedad que la clase no publica, un valor que no lee, una clase que
    // no conoce. lint lo revisa todo y no lo veia: salia del .bin.style con
    // ok:true (Hermes, completo de la 1.20.1)
    // Y lo que FMX ni siquiera puede cargar (su lector lanza): lint decia
    // clean y solo build lo negaba (Hermes, test completo de la 1.21.0)
    // ...y en la MISMA pasada, los estilos que el indice de FMX no devuelve por
    // su nombre: los pisa un objeto interno o un rol con el mismo StyleName, y
    // el control sale vacio sin error. Lo dice FMX (FindStyleResource en el
    // conversor), no una lista nuestra: tres casos el 17-nov con el lint en
    // clean (opencode, D9 de la 1.29.3)
    for F in Legibles do
    begin
      var PisadosF: TArray<TPisadoPorFmx>;
      if IgnoradoPorFmx(F, Ignorado, NoCarga, PisadosF) and (NoCarga <> '') then
      begin
        Issue := TJSONObject.Create;
        Issue.AddPair('file', TPath.GetFileName(F));
        Issue.AddPair('error', NoCarga);
        NoCargan.AddElement(Issue);
      end
      else if Length(Ignorado) > 0 then
      begin
        Issue := TJSONObject.Create;
        Issue.AddPair('file', TPath.GetFileName(F));
        var Lista := TJSONArray.Create;
        for var Cosa in Ignorado do
          Lista.Add(Cosa.Texto);
        Issue.AddPair('ignored', Lista);
        PorFmx.AddElement(Issue);
        Inc(NIgnorados, Length(Ignorado));
      end;
      for var Pisado in PisadosF do
      begin
        Issue := TJSONObject.Create;
        Issue.AddPair('file', TPath.GetFileName(F));
        Issue.AddPair('style', Pisado.Nombre);
        Issue.AddPair('returnedInstead', Pisado.Ruta);
        Issue.AddPair('itsClass', Pisado.Clase);
        Pisados.AddElement(Issue);
      end;
    end;
    // un color de menos de 8 cifras: FMX lo carga sin error, casi
    // transparente, y ni su lector ni lo de arriba lo veian; como lo carga, su
    // escritor (Lsp.Styles.ColoresSinAlfa, V152 de la 1.23.1)
    for F in Legibles do
      if ColoresSinAlfa(F, Colores) then
        for var C in Colores do
        begin
          Issue := TJSONObject.Create;
          Issue.AddPair('file', TPath.GetFileName(F));
          Issue.AddPair('line', TJSONNumber.Create(C.Linea));
          Issue.AddPair('style', C.Estilo);
          Issue.AddPair('prop', C.Prop);
          Issue.AddPair('value', C.Valor);
          Issue.AddPair('loadedAs', C.ComoLoCarga);
          SinAlfa.AddElement(Issue);
        end;
    Ret.AddPair('stylesDir', MaskDriveText('', Dir));
    Ret.AddPair('projectDir', MaskDriveText('', ProjDir));
    Ret.AddPair('styleFiles', TJSONNumber.Create(Length(Files)));
    // los de sus subcarpetas no entran: se dice cuantos y donde (STYLE-070, A13)
    var Debajo := NotaDeEstilosEnSubcarpetas(Dir);
    if Debajo <> '' then
      Ret.AddPair(CAMPO_NOTA_SUBCARPETAS, Debajo);
    Ret.AddPair('styleNames', TJSONNumber.Create(Names.Count));
    Ret.AddPair('lookupsUsed', TJSONNumber.Create(Used));
    Ret.AddPair('lookupsStandard', TJSONNumber.Create(Standard));
    if (FmxMirados = 0) and (Used = 0) then
      Ret.AddPair('noFormsNote', MsgFmt(SN_STYLES_SIN_FORMS_FMT, [FmxMirados, PasMirados, Negados]));
    if Proyectos > 1 then
      Ret.AddPair('projectsReadNote', MsgFmt(SN_STYLES_VARIOS_PROYECTOS_FMT, [Proyectos]));
    Ret.AddPair('duplicatedStyleNames', Dups);
    Ret.AddPair('lookupsWithoutStyle', Missing);
    Ret.AddPair('tokensMissing', Tokens);
    Ret.AddPair('rcMissingFiles', Rc);
    Ret.AddPair('withoutStyleName', SinNombre);
    if SinNombre.Count > 0 then
      Ret.AddPair('withoutStyleNameNote', MsgText(SN_STYLES_SIN_STYLENAME));
    Ret.AddPair('ignoredByFmx', PorFmx);
    if NIgnorados > 0 then
      Ret.AddPair('ignoredByFmxNote', MsgFmt(SN_STYLES_FMX_IGNORA_FMT, [NIgnorados]));
    // sale solo si lo hay, como notInTheIdeShape
    CarganTodos := NoCargan.Count = 0;
    if CarganTodos then
      NoCargan.Free
    else
    begin
      Ret.AddPair('fmxCannotLoad', NoCargan);
      Ret.AddPair('fmxCannotLoadNote', MsgText(SN_STYLES_FMX_NO_CARGA));
    end;
    // sale solo si lo hay, como fmxCannotLoad
    ConAlfaTodos := SinAlfa.Count = 0;
    if ConAlfaTodos then
      SinAlfa.Free
    else
    begin
      Ret.AddPair('colorsWithoutAlpha', SinAlfa);
      Ret.AddPair('colorsWithoutAlphaNote', MsgFmt(SN_STYLES_COLORES_SIN_ALFA_FMT, [SinAlfa.Count]));
    end;
    // sale solo si lo hay, como colorsWithoutAlpha (D9)
    SinPisados := Pisados.Count = 0;
    if SinPisados then
      Pisados.Free
    else
    begin
      Ret.AddPair('shadowedByInnerName', Pisados);
      Ret.AddPair('shadowedByInnerNameNote', MsgFmt(SN_STYLES_PISADOS_FMT, [Pisados.Count]));
    end;
    // los que no tienen la forma del IDE: salen solo si los hay
    if NFormas > 0 then
      Ret.AddPair('notInTheIdeShape', Formas)
    else
      Formas.Free;
    // los que no se dejaron leer: salen solo si los hay, y clean no puede ser true
    if Length(Ilegibles) > 0 then
    begin
      var IleArr := TJSONArray.Create;
      Ret.AddPair('unreadable', IleArr);
      for var K := 0 to High(Ilegibles) do
      begin
        Issue := TJSONObject.Create;
        Issue.AddPair('file', Ilegibles[K]);
        Issue.AddPair('error', Motivos[K]);
        IleArr.AddElement(Issue);
      end;
      Ret.AddPair('unreadableNote', MsgFmt(SN_STYLES_ILEGIBLES_FMT, [Length(Ilegibles)]));
    end;
    // una pista, no un error seguro: sale solo si hay, y no cambia clean
    if ComoEstilo.Count > 0 then
    begin
      Ret.AddPair('componentsNamedLikeAStyle', ComoEstilo);
      Ret.AddPair('componentsNamedLikeAStyleNote', MsgText(SN_STYLES_STYLENAME_DE_UN_ESTILO));
    end
    else
      ComoEstilo.Free;
    // los forms que no se juzgan, por que: sale solo si los hay, y no cambia
    // clean (V123 de la 1.23.1)
    if ConStyleBookF.Count > 0 then
    begin
      Ret.AddPair('formsWithAStyleBook', ConStyleBookF);
      Ret.AddPair('formsWithAStyleBookNote', MsgText(SN_STYLES_FORMS_CON_STYLEBOOK));
    end
    else
      ConStyleBookF.Free;
    // clean = sin hallazgos; ok es "la llamada fue bien" (novena revision)
    Ret.AddPair('clean', TJSONBool.Create((Dups.Count = 0) and (Missing.Count = 0) and
      (Tokens.Count = 0) and (Rc.Count = 0) and (SinNombre.Count = 0) and (PorFmx.Count = 0) and
      CarganTodos and ConAlfaTodos and SinPisados and (NFormas = 0) and (Length(Ilegibles) = 0)));
    if Defaults.Count = 0 then
      Ret.AddPair('note', MsgFmt(SN_STYLES_NO_DEFAULTS_FMT, [MotivoDefecto]))
    else
      Ret.AddPair('note', MsgText(SN_STYLES_LINT_NOTE));
    // por carpeta y fichero, y DESPUES de 'clean': el par libera la lista
    // plana (Missing) al quedarse la agrupada
    AgrupaPorFichero(Ret, 'lookupsWithoutStyle');
    if Ret.GetValue('componentsNamedLikeAStyle') <> nil then
      AgrupaPorFichero(Ret, 'componentsNamedLikeAStyle');
    Result := Ret.ToJSON;
  finally
    Ret.Free; // owns Dups/Missing/Tokens/Rc once added
    Names.Free;
    Defaults.Free;
    Seen.Free;
  end;
end;

{ ---- build ---- }


const
  { la temporal del servidor donde el conversor y brcc32 dejan lo que hacen:
    el derivado lo coloca despues ColocaDerivado (2s de la 1.18.2) }
  ESTILOS_SUB = 'styles';

{ EL nombre del binario de un .style de texto: <carpeta>\<nombre>.bin.style
  (lo preguntan la puerta de antes y el que lo coloca). }
function BinDeEstilo(const ADir, AFuente: string): string;
begin
  Result := TPath.Combine(ADir, TPath.GetFileNameWithoutExtension(AFuente) + COLA_DE_ESTILO_BINARIO);
end;

{ El derivado que un proceso dejo en ALocal (nuestra temporal), en ADestino
  por EL escritor de un producto (Lsp.Puertas.ColocaProducto): la puerta en el
  momento de escribir, la copia sellada de lo que habia y el renombre, que
  rompe un hardlink en vez de escribir a traves de el. El conversor
  (TFileStream fmCreate) y brcc32 (-fo) abrian el destino ellos mismos: lo
  que nombraba ReadOnlyPaths se pisaba y un hardlink de un fichero de fuera
  de las raices se reescribia (1.18.2, 2s, medido). '' = colocado; si no, el
  motivo. }
function ColocaDerivado(const ALocal, ADestino: string): string;
begin
  Result := '';
  try
    ColocaProducto(ALocal, ADestino);
  except
    on E: Exception do
      Result := E.Message;
  end;
end;

{ Lo que build va a leer y a escribir, preguntado ANTES de lanzar ningun
  proceso: cada .style que lee el conversor (la puerta de leer: el conversor
  tampoco sabe donde puede mirar, como brcc32 con su .rc en RcPathsDenied),
  cada derivado que se colocara (la pregunta de ColocaProducto) y, si hay
  .rc (ARc), que brcc32 este y lo que el .rc nombra. Una negativa no deja
  nada a medias: el .rc y brcc32 se preguntaban DESPUES de convertir, y una
  carpeta en el sitio de un derivado acababa en SYS-028 con los otros ya
  colocados (revisor del 2s, medido). '' = todo se puede. }
function DerivadosDenegados(const AFiles: TArray<string>;
  const ADir, ARc, ARes, ABrcc: string): string;
var
  F: string;
begin
  Result := '';
  for F in AFiles do
  begin
    Result := ReadPathDenied(F);
    if Result = '' then
      Result := ColocacionDenegada(BinDeEstilo(ADir, F));
    if Result <> '' then
      Exit;
  end;
  if ARc = '' then
    Exit;
  if not TFile.Exists(ABrcc) then
    Exit(MsgFmt(SR_STYLE_BRCC_NO_ENCONTRADO_FMT, [ABrcc]));
  // ...y no donde el agente escribe: se ejecutaria su brcc32. Corre en el
  // contenedor, y esto es la segunda barrera: EL juez del paclient y del motor
  // de la misma bin (ProgramaFueraDelAgente; revisor del paisaje de la 1.27)
  if ProgramaFueraDelAgente(ABrcc) = '' then
    Exit(MsgFmt(SR_STYLE_BRCC_DONDE_ESCRIBE_FMT, [ABrcc]));
  // V54: el .rc del agente debe ser una lista blanca; asi el servidor compone
  // el que compila brcc32 (CompilaRcEnContenedor) y su preprocesador no corre
  // sobre texto del agente. La segunda barrera (RcPathsDenied) se queda detras.
  Result := RcNoEsLista(ARc);
  if Result <> '' then
    Exit;
  Result := RcPathsDenied(ARc);
  if Result = '' then
    Result := ColocacionDenegada(ARes);
end;

const
  // el prefijo de la etapa de cada .rc en la casa (CarpetaUnica): con nombre,
  // como los de delphi_test (TEST_ETAPA_PREFIJO) y del nodo
  // (REMOTERUN_VER_PREFIJO) (revisor del paisaje de la 1.27, B9)
  RC_ETAPA_PREFIJO = 'styles-rc-';

{ El .rc -> .res con brcc32, pero DENTRO de un AppContainer sin capacidades
  (Lsp.Sandbox, como delphi_test) sobre una COPIA de la carpeta de estilos en
  la casa del servidor. brcc32 tiene PREPROCESADOR y resuelve rutas el mismo:
  ninguna gramatica propia puede ser la puerta (regla 6; 2al de la 1.18.2,
  medido - una linea DISCARDABLE o un #define metian un fichero de FUERA en el
  .res descargable, el agujero del 25-ago). El juez es el SO: brcc32 confinado
  no alcanza lo SENSIBLE que el .rc nombre fuera de la etapa - la casa con el
  token, el perfil, las raices, la red: ninguna concede lectura a los paquetes
  de aplicacion, asi que falla cerrado (medido). RESIDUO (H1, revisor del 2al):
  un fichero que el SO concede a TODOS LOS PAQUETES DE APLICACIONES -
  C:\Windows, Program Files - el AppContainer SI lo lee, como cualquiera. Por
  un absoluto, un #define o un .. que sube desde la etapa ya no llega: la
  segunda barrera exige que todo quede dentro de la carpeta de estilos (H1 de
  la 1.20.2; nacio temporal y es LA barrera: una LPAC no la sustituia, esas
  carpetas conceden lectura tambien a los paquetes restringidos - medido el
  24-oct, V5 de la 1.23). Lo que el preprocesador componga por su cuenta
  queda dentro de ese limite, declarado en el README.
  Y cierra la carrera: compila la COPIA, que el agente no puede cambiar entre
  la puerta y brcc32 (la copia se hace DESPUES del juicio de RcPathsDenied:
  los escritores del MCP van en serie por el cerrojo, y un escritor ajeno -el
  IDE, un shell- podria cambiar el .rc entre medias; la puerta real sigue
  siendo el contenedor; revisor de la 1.20.2). El .res se coloca con
  ColocaProducto.
  '' = compilado y colocado; si no, el motivo (ya con su etiqueta). }
function CompilaRcEnContenedor(const ADir, ARc, ARes, ABrcc: string): string;
var
  AC: TContenedor;
  Etapa, ResEtapa, Out: string;
  NoSeg: TArray<string>;
  Err, Code: Cardinal;
  TimedOut: Boolean;
begin
  Etapa := CarpetaUnica(ServerTempDir, RC_ETAPA_PREFIJO);
  Err := AbreEtapa(Etapa, False, AC);
  if Err <> 0 then
    Exit(MsgFmt(SR_STYLES_RC_CONTENEDOR_FMT, [IntToHex(Err, 8), SysErrorMessage(Err)]));
  try
    // la carpeta de estilos entera en la etapa, SIN seguir enlaces (uno de
    // dentro no saca nada de fuera) y sin el .res viejo: las referencias
    // relativas del .rc resuelven aqui; lo de fuera, el contenedor no lo ve
    CopiaArbol(ADir, Etapa, False, NoSeg, False,
      function(const P: string): Boolean
      begin
        Result := SameText(TPath.GetExtension(P), '.res');
      end);
    // V54: brcc32 compila el .rc que ESCRIBE el servidor desde la lista leida
    // (RcCompuesto), no el texto del agente: a su preprocesador no le llega nada
    // suyo. Se lee el original UNA vez y se compone; lo COMPUESTO -lo que de
    // verdad compila brcc32- se pasa por LA puerta del .rc (RcLecturasDenegadas
    // sobre ESE texto, no una tercera lectura), asi ninguna entrada que
    // RcCompuesto emita llega a brcc32 sin juzgar. Cierra la carrera de releer
    // el original tras el juicio de DerivadosDenegados: la puerta vale para lo
    // que se COMPILA, no para lo que se miro (revisor V54, TOCTOU).
    var EncRc: string;
    // con un nombre FIJO, como el r.res: el del agente (el primer .rc de su
    // carpeta) viajaba a la linea de brcc32, donde un "-x.rc" seria una opcion
    // (revisor del paisaje de la 1.27; la regla del 13-oct: el agente elige,
    // su texto no va a la linea de un programa)
    var RcEtapa := TPath.Combine(Etapa, 'r.rc');
    var Compuesto := RcCompuesto(LeeRc(PatchLoadText(ARc, EncRc)));
    var NegRc := RcLecturasDenegadas(ARc, ADir, Compuesto);
    if NegRc <> '' then
      Exit(NegRc);
    try
      // por LA puerta de escritura (ltTemporal, la casa del servidor) y en la
      // ANSI MEDIDA (ekAnsi: PaginaAnsi, la que lee brcc32), no a pelo (norma 6)
      EscribeTexto(RcEtapa, Compuesto, ltTemporal, ekAnsi);
    except
      // un NOMBRE o ruta que el .rc lista con un caracter que la pagina ANSI de
      // la maquina no guarda: brcc32 lee el .rc en esa pagina, asi que no cabe.
      // Su mensaje ya es la negativa entera con codigo (como la tanda y el
      // changeset): DENIED, no el INTERNAL del catch-all de GestoDeEstilos
      on E: ECaracterNoCabe do
        Exit(E.Message);
    end;
    ResEtapa := TPath.Combine(Etapa, 'r.res');
    try
      // rutas RELATIVAS a la etapa (el cwd del proceso): brcc32 solo ve la
      // etapa, nombrar la casa en la orden no serviria
      // -x: sin la variable INCLUDE, que no es de la etapa (brcc32 busca ahi
      // un #include <x> y un fichero; un #include <x> de la carpeta sigue
      // valiendo: medido el 18-oct-2026)
      Out := RunCapturedEnContenedor(ComillasSinEscape(ABrcc) + ' -x -fo"r.res" ' +
        ComillasSinEscape(TPath.GetFileName(RcEtapa)), Etapa, AC, 120000, Code, TimedOut);
    except
      on E: EOSError do
        Exit(MsgFmt(SR_STYLES_RC_CONTENEDOR_FMT, [IntToHex(E.ErrorCode, 8), E.Message]));
      on E: Exception do
        Exit(MsgFmt(SR_STYLES_RC_CONTENEDOR_FMT, ['-', E.Message]));
    end;
    if TimedOut then
      Exit(MsgText(SR_STYLES_RC_TIEMPO));
    if (Code <> 0) or not TFile.Exists(ResEtapa) then
      Exit(MsgFmt(SR_STYLES_BUILD_RC_FMT, [TPath.GetFileName(ARc), Out.Trim]));
    Result := '';
    try
      ColocaProducto(ResEtapa, ARes);
    except
      on E: Exception do
        Result := E.Message;
    end;
  finally
    CierraEtapa(AC, Etapa); // SIEMPRE, sin cruzar enlaces
  end;
end;

function BuildStyles(const APath: string): string;
var
  Dir, Exe, F, Bin, Out, Rc, Res, Brcc, RcDenied, Tmp, Hecho, Motivo, NoCarga: string;
  Files: TArray<string>;
  Ret, E: TJSONObject;
  Arr: TJSONArray;
  Code: Cardinal;
  AllOk: Boolean;
  N, Ignorados: Integer;
  Ignorado: TArray<TIgnoradoPorFmx>;
begin
  Dir := StylesDirOf(APath);
  Exe := StyleConverterExe;
  if Exe = '' then
    Exit(MsgText(SR_STYLES_NO_CONVERTER));
  Files := TextStylesIn(Dir);
  if Length(Files) = 0 then
    Exit(NingunEstiloDeTexto(Dir));
  // one manifest per styles folder: con mas de uno, se dice y no se compila
  // nada (RcDeLaCarpeta, el mismo lector del lint)
  Rc := '';
  var LosRc := RcDeLaCarpeta(Dir, Motivo);
  if Motivo <> '' then
    Exit(Motivo);
  if Length(LosRc) = 1 then
    Rc := LosRc[0];
  Res := '';
  Brcc := '';
  if Rc <> '' then
  begin
    Res := TPath.ChangeExtension(Rc, '.res');
    Brcc := TPath.Combine(BinDelIde(DiscoverRadStudio.RootDir), 'brcc32.exe');
  end;
  Motivo := DerivadosDenegados(Files, Dir, Rc, Res, Brcc);
  if Motivo <> '' then
    Exit(Motivo);
  // los procesos escriben en una carpeta NUESTRA de esta llamada, y lo que
  // dejan lo coloca ColocaDerivado (2s de la 1.18.2)
  Tmp := NuevaCarpetaEnCasa(ESTILOS_SUB);
  Ret := TJSONObject.Create;
  try
    // cada pieza del JSON con su propietario desde que nace: Arr y cada E pasaban a
    // Ret al final, y LeeBytes, EscribeBytes, ColocaDerivado o GetSize pueden
    // lanzar antes (I14 de la depuracion de la 1.23, cerrado en la 1.29). El
    // orden de la respuesta es el mismo
    Ret.AddPair('stylesDir', MaskDriveText('', Dir));
    // los de sus subcarpetas no se convierten: se dice cuantos y donde (STYLE-070, A13)
    var Debajo := NotaDeEstilosEnSubcarpetas(Dir);
    if Debajo <> '' then
      Ret.AddPair(CAMPO_NOTA_SUBCARPETAS, Debajo);
    Arr := TJSONArray.Create;
    Ret.AddPair('converted', Arr);
    CrearCarpeta(Tmp);
    AllOk := True;
    N := 0;
    Ignorados := 0;
    for F in Files do
    begin
      Bin := BinDeEstilo(Dir, F);
      // en la temporal, un nombre CORTO: con el del estilo, uno que su
      // destino admite no cabia con el servidor mas hondo que la jaula, y el
      // error del conversor ensenaba la casa por dentro (revisor del 2s); lo
      // que diga de el, con el nombre del destino
      Inc(N);
      Hecho := TPath.Combine(Tmp, IntToStr(N) + COLA_DE_ESTILO_BINARIO);
      // lo que FMX no puede CARGAR no se convierte. El juez, el de siempre (IgnoradoPorFmx: FMX
      // lee el texto como lo leera la app), ANTES: de un texto que no es un .style ("style book x"
      // y "end": EParserError en su linea 1) el conversor sacaba un contenedor VACIO y build
      // decia ok:true, donde lint (STYLE-054) y STYLE-055 prometen que lo niega (Haiku sobre la r9
      // de la 1.38). Lo que FMX ignora sale abajo de esta MISMA pasada
      var Juzgado := IgnoradoPorFmx(F, Ignorado, NoCarga);
      // en su contenedor, sobre los bytes del estilo leidos por la puerta: el
      // conversor ni lee la carpeta del agente ni corre en ella (forma 6 de la 1.26)
      var Producido: TArray<Byte>;
      if Juzgado and (NoCarga <> '') then
      begin
        Out := MsgFmt(SR_STYLES_BUILD_NO_CARGA_FMT, [NoCarga]);
        Code := 1;
      end
      else
        Out := EstiloEnBinario(LeeBytes(F, [ltJaula]), TPath.GetFileName(F), Producido, Code);
      if Code = 0 then
      begin
        EscribeBytes(Hecho, Producido, ltTemporal);
        Out := ColocaDerivado(Hecho, Bin);
        if Out <> '' then
          Code := 1;
      end;
      E := TJSONObject.Create;
      Arr.AddElement(E);
      E.AddPair('source', TPath.GetFileName(F));
      E.AddPair('binary', TPath.GetFileName(Bin));
      E.AddPair('ok', TJSONBool.Create(Code = 0));
      if Code = 0 then
      begin
        E.AddPair('bytes', TJSONNumber.Create(TFile.GetSize(Bin)));
        // lo que el binario NO lleva aunque el texto lo diga: lo que FMX se
        // trago al cargarlo (IgnoradoPorFmx). Salia ok:true y nada mas
        // (Hermes, completo de la 1.20.1)
        if Juzgado and (Length(Ignorado) > 0) then
        begin
          var Lista := TJSONArray.Create;
          for var Cosa in Ignorado do
            Lista.Add(Cosa.Texto);
          E.AddPair('ignored', Lista);
          Inc(Ignorados, Length(Ignorado));
        end;
      end
      else
      begin
        E.AddPair('error', Out.Trim);
        AllOk := False;
      end;
    end;
    // Un estilo que no convirtio es un FALLO: salia exito con ok:false y una
    // nota que mandaba recompilar, y el .rc metia los .bin.style de antes
    // (tercera revision, 27-sep-2026)
    if not AllOk then
    begin
      var Malos := 0;
      for var It in Arr do
        if not TJSONObject(It).GetValue<Boolean>('ok', True) then
          Inc(Malos);
      Ret.AddPair('error', MsgFmt(SR_STYLES_BUILD_CONVERT_FMT, [Malos, Arr.Count]));
      Ret.AddPair('ok', TJSONBool.Create(False));
      Exit(Ret.ToJSON);
    end;
    // the .rc -> .res, with the product's resource compiler
    if Rc <> '' then
    repeat
      // La SEGUNDA barrera (David: la segunda barrera se queda): la gramatica
      // de RcPathsDenied, con su mensaje claro para el caso honesto. NO es la
      // puerta - brcc32 tiene preprocesador y resuelve rutas el mismo -: la
      // puerta es el contenedor de CompilaRcEnContenedor (2al de la 1.18.2)
      RcDenied := RcPathsDenied(Rc);
      if RcDenied <> '' then
      begin
        Ret.AddPair('rc', TPath.GetFileName(Rc));
        Ret.AddPair('error', RcDenied);
        AllOk := False;
        Break;
      end;
      Ret.AddPair('rc', TPath.GetFileName(Rc));
      Ret.AddPair('res', TPath.GetFileName(Res));
      Motivo := CompilaRcEnContenedor(Dir, Rc, Res, Brcc);
      Ret.AddPair('rcOk', TJSONBool.Create(Motivo = ''));
      if Motivo = '' then
        Ret.AddPair('resBytes', TJSONNumber.Create(TFile.GetSize(Res)))
      else
      begin
        Ret.AddPair('error', Motivo);
        AllOk := False;
      end;
    until True;
    Ret.AddPair('ok', TJSONBool.Create(AllOk));
    // "recompila el proyecto" solo cuando hay un .res nuevo que meter
    if AllOk then
      Ret.AddPair('note', MsgText(SN_STYLES_BUILD_NOTE));
    if Ignorados > 0 then
      Ret.AddPair('ignoredNote', MsgFmt(SN_STYLES_FMX_IGNORA_FMT, [Ignorados]));
    Result := Ret.ToJSON;
  finally
    Ret.Free;
    try
      BorraArbol(Tmp); // SIEMPRE, sin cruzar enlaces: ver Lsp.Guard
    except
      // limpiar no puede tumbar la respuesta: la purga del arranque se la lleva
    end;
  end;
end;

{ Every path a .rc refers to, checked against the read jail before the
  resource compiler is allowed anywhere near it.

  A .rc line is `NAME TYPE "file"` (or with the file unquoted), plus
  #include. brcc32 resolves those with the SERVER's file access: an absolute
  path outside the workspace opens fine and its bytes end up inside the .res,
  which delphi_fetch will happily hand over. Measured 2026-08-25: win.ini,
  and then the server's own settings.ini with the token in it. '' = clean. }
function RcPathsDenied(const ARc: string): string;
begin
  // EL juez del .rc (Lsp.Styles.RcLecturasDenegadas, 1.21.2: el build lo
  // pregunta por cada RcCompile), con la carpeta de estilos de la etapa: la
  // de este .rc, la que brcc32 ve copiada (CompilaRcEnContenedor)
  Result := RcLecturasDenegadas(ARc, TPath.GetDirectoryName(TPath.GetFullPath(ARc)));
end;

{ El .rc de delphi_styles debe ser una LISTA blanca de entradas NOMBRE TIPO
  [banderas] fichero-en-comillas (V54): asi el servidor compone el .rc que
  compila brcc32 y a su preprocesador no le llega texto del agente. '' si es
  una lista; si no, el motivo (la primera cosa que no lo es, LeeRc.Rechazo).
  Solo delphi_styles: el build de un proyecto admite un .rc completo. }
function RcNoEsLista(const ARc: string): string;
var
  Txt, Enc: string;
  L: TLecturaRc;
begin
  Result := '';
  try
    Txt := PatchLoadText(ARc, Enc);
  except
    Exit; // no se puede leer: lo dice RcPathsDenied (STYLE-026)
  end;
  L := LeeRc(Txt);
  if L.Rechazo <> '' then
    Result := MsgFmt(SR_STYLES_RC_NO_LISTA_FMT, [L.Rechazo, L.RechazoLinea, TPath.GetFileName(ARc)]);
end;

{ ---- dispatcher ---- }

{ El gesto; ExecuteWithParams envuelve los que ESCRIBEN en el cerrojo. }
function GestoDeEstilos(const Params: TDelphiStylesParams; var AJuicio: TJuicioDelEscritor;
  ASoloJuicioFmx: Boolean = False): string;
var
  Cmd, Denied: string;
begin
  Cmd := SinMayusculas(Params.Command.Trim);
  if Cmd = '' then
    Cmd := 'view';
  if Params.Path.Trim = '' then
    Exit(MsgText(SR_STYLES_NEED_PATH));
  // lo que no va con el comando se dice (Lsp.Guard.ParametroQueNoVa): delete
  // con child/prop borraba el estilo ENTERO pidiendo una parte, y delete es a
  // la vez un comando y un booleano de set (octava revision)
  var Suyos, VaCon: string;
  var Sobra := ParametroQueNoVa(Cmd, [
      'view', 'filter',
      'get', 'style child',
      'set', 'style child prop value delete',
      'clone', 'style name',
      'delete', 'style child',
      'insert', 'style child classname name props',
      'lint', 'project',
      'build', ''],
    ['project', Params.Project, '', 'style', Params.Style, '',
     'child', Params.Child, '', 'prop', Params.Prop, '', 'value', Params.Value, '',
     'name', Params.Name, '', 'filter', Params.Filter, '',
     'delete', IfThen(Params.Delete, 'true'), '',
     'classname', Params.ClassName_, '', 'props', Params.Props, ''], Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_STYLES_NO_VA_CON_COMANDO_FMT, [Sobra, Cmd, Cmd, ONinguno(Suyos)]) + VaCon);
  // que comando lee lo dice LA tabla de accesos, la de la credencial de solo
  // lectura (ComandoQueLee): esta tenia su lista al lado (B6 de la 1.23)
  if ComandoQueLee('delphi_styles', Cmd) then
    Denied := ReadPathDenied(Params.Path)
  else
    Denied := WriteTargetDenied(Params.Path);
  if Denied <> '' then
    Exit(Denied);
  // insert sin style en un .style que no esta lo crea, con su carpeta si tampoco esta, como los
  // demas que crean un fichero (la prueba de cliente de la 1.38: Haiku pidio styles\Shop.style, la
  // carpeta no estaba, y sembro el fichero a mano en cuatro intentos)
  var LoCrea := (Cmd = 'insert') and (Params.Style.Trim = '') and EsRutaDeEstilo(Params.Path);
  if not (TFile.Exists(Params.Path) or TDirectory.Exists(Params.Path) or LoCrea) then
    Exit(MsgFmt(SR_STYLES_MISSING_FMT, [Params.Path]));
  if MatchText(Cmd, ['view', 'get', 'set', 'clone', 'delete', 'insert']) then
  begin
    // una CARPETA con estilos: los nombra y dice que lint y build la toman
    // (banco de descripciones, 9-dic-2026: view de la carpeta y nunca build)
    if TDirectory.Exists(Params.Path) then
    begin
      // los que lint y build toman: de texto (EsEstiloDeTexto, su juez), no el .bin.style
      // que escribe build ni uno binario (D3 de los revisores de la 1.33: se nombraban)
      var Hay := EntradasQueCumplen(Params.Path,
        function(const AEntrada: string): Boolean
        begin
          Result := TFile.Exists(AEntrada) and EsRutaDeEstilo(AEntrada) and EsEstiloDeTexto(AEntrada);
        end);
      if Length(Hay) > 0 then
        Exit(MsgText(SR_STYLES_NEED_FILE) + MsgFmt(SF_STYLES_EN_LA_CARPETA_FMT, [string.Join(', ', Hay)]));
    end;
    if TDirectory.Exists(Params.Path) or
       not EsRutaDeEstilo(Params.Path) then
      Exit(MsgText(SR_STYLES_NEED_FILE)); // un .txt daba un view vacio "correcto"
    // su cabecera, tras LA puerta de leer tambien en set, clone y delete (que solo
    // pasaban la de escribir): un enlace duro a un estilo de fuera contestaba BINARY
    // o la negativa de leer segun su contenido, el oraculo de F1 (revisores de la 1.30.1)
    Denied := ReadPathDenied(Params.Path);
    if Denied <> '' then
      Exit(Denied);
    if TFile.Exists(Params.Path) and IsBinaryStyle(Params.Path) then
      Exit(MsgFmt(SR_STYLES_BINARY_FMT, [TPath.GetFileName(Params.Path)]));
  end;
  // lint/build con un FICHERO: su carpeta, como en la 1.6.2, y DICHO (se
  // hacia en silencio; un rechazo rompia un contrato documentado)
  var Ruta := Params.Path;
  var NotaCarpeta := '';
  if MatchText(Cmd, ['lint', 'build']) and TFile.Exists(Params.Path) then
  begin
    Ruta := TPath.GetDirectoryName(TPath.GetFullPath(Params.Path));
    NotaCarpeta := MsgFmt(SN_STYLES_CARPETA_DEL_FICHERO_FMT,
      [TPath.GetFileName(Params.Path), Ruta]);
    // build ESCRIBE en la carpeta: su puerta, sobre la carpeta
    if Cmd = 'build' then
    begin
      Denied := WriteTargetDenied(Ruta);
      if Denied <> '' then
        Exit(Denied);
    end;
  end;
  // insert sin style crea un estilo de primer nivel (A24 de la 1.36): no lo pide
  if MatchText(Cmd, ['get', 'set', 'clone', 'delete']) and (Params.Style.Trim = '') then
    Exit(MsgText(SR_STYLES_NEED_STYLE));
  try
    if Cmd = 'view' then
      Result := ViewStyles(Params.Path, Params.Filter.Trim)
    else if Cmd = 'get' then
      Result := GetStyle(Params.Path, Params.Style.Trim, Params.Child.Trim)
    else if Cmd = 'set' then
      Result := SetStyleProp(Params.Path, Params.Style.Trim, Params.Child.Trim,
        Params.Prop, Params.Value, Params.Delete, AJuicio, ASoloJuicioFmx)
    else if Cmd = 'clone' then
      Result := CloneStyle(Params.Path, Params.Style.Trim, Params.Name)
    else if Cmd = 'delete' then
      Result := DeleteStyle(Params.Path, Params.Style.Trim, Params.Child, ASoloJuicioFmx)
    else if Cmd = 'insert' then
      Result := InsertaParte(Params.Path, Params.Style.Trim, Params.Child, Params.ClassName_, Params.Name,
        Params.Props, AJuicio, ASoloJuicioFmx)
    else if Cmd = 'lint' then
      Result := LintStyles(Ruta, Params.Project.Trim)
    else if Cmd = 'build' then
      Result := BuildStyles(Ruta)
    else
      Result := MsgText(SR_STYLE_COMMAND_DEBE_SER);
  except
    on E: Exception do
      Result := MsgExcepcion(E.ClassName, E.Message);
  end;
  if (NotaCarpeta <> '') and not EsFallo(Result) then
    Result := ConNota(Result, 'folderNote', NotaCarpeta);
  // los estilos que FMX no devolveria por su nombre tal como lo deja este escritor (W22 de la
  // 1.35): los apunta su juez (NuevoIgnoradoPorFmx) y los dice la pasada que CONTESTA, no la que
  // solo juzga (su '' es "sigue"); clone y un renombrado (set de StyleName) no pasan por el juez y
  // preguntan aqui (revisor del paisaje C de la ronda 7, MEDIDO: renombrar un style al nombre de una
  // parte de un style posterior contestaba STYLE-022 y nada mas; lint si lo veia)
  if not ASoloJuicioFmx and MatchText(Cmd, ['set', 'insert', 'delete', 'clone']) and not EsFallo(Result) then
  begin
    if (Cmd = 'clone') or ((Cmd = 'set') and SameText(Params.Prop.Trim, 'StyleName') and not Params.Delete) then
    begin
      var Ignorado: TArray<TIgnoradoPorFmx>;
      var NoCarga: string;
      var Pisados: TArray<TPisadoPorFmx>;
      if IgnoradoPorFmx(Params.Path, Ignorado, NoCarga, Pisados) then
        ApuntaEstilosPisados(Params.Path, Pisados);
    end;
    var Tapados := NotaDeEstilosPisadosDeLaLlamada;
    if Tapados <> '' then
      Result := ConNota(Result, 'shadowedNote', Tapados);
  end;
  // (lo enmascara el filtro de salida, Lsp.Host; una segunda pasada con el
  // nombre de la tool gastaba lo que la llamada dejo anotado)
end;

function TDelphiStylesTool.ExecuteWithParams(const Params: TDelphiStylesParams): string;
var
  Juicio: TJuicioDelEscritor;
begin
  // lo que el escritor de FMX hace con lo que set pone: lo pregunta la pasada
  // sin cerrojo y lo aplica la que escribe (V141 de la 1.23.1)
  Juicio := Default(TJuicioDelEscritor);
  // set/clone/delete reescriben el .dfm leyendolo entero: cerrojo, como
  // cualquier otra edicion. build NO entra - lanza el conversor externo y
  // puede tardar segundos; tener ahi dentro el cerrojo de TODAS las escrituras
  // del servidor seria peor que la carrera que evita.
  if not MatchText(SinMayusculas(Params.Command.Trim), ['set', 'clone', 'delete', 'insert']) then
    Exit(GestoDeEstilos(Params, Juicio));
  // set, insert y delete de una parte: lo que FMX ignoraria se juzga ANTES y sin el
  // cerrojo - lanza el conversor externo, decimas o hasta su tope si se cuelga -,
  // como build. El veredicto depende de la clase del objeto, la propiedad y el
  // valor, y una escritura de este fichero entre medias no cambia ninguno de los tres
  if MatchText(SinMayusculas(Params.Command.Trim), ['set', 'insert', 'delete']) then
  begin
    Result := GestoDeEstilos(Params, Juicio, True);
    if Result <> '' then
      Exit;
  end;
  EnterFileEdit;
  try
    Result := GestoDeEstilos(Params, Juicio);
  finally
    LeaveFileEdit;
  end;
end;

initialization
  TMCPRegistry.RegisterTool('delphi_styles',
    function: IMCPTool begin Result := TDelphiStylesTool.Create; end);

end.
