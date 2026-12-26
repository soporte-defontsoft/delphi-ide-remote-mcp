unit Lsp.DesignerBinding;

{ El form contra su clase: lo que el compilador NO comprueba. Cada objeto del
  .dfm/.fmx con su campo publicado, cada evento (OnX = Metodo) apuntando a un
  metodo que existe Y esta en published - lo unico que ve MethodAddress al
  hacer streaming -, nombres repetidos, eventos sin valor.

  Vivia dentro de la tool delphi_designer (check-binding) y solo lo veia quien
  lo pedia: hermes cableo un OnClick a un metodo que insert=metodo habia
  dejado en public, el build paso y el form murio en Zorin con "Invalid
  property value" (25-sep-2026). Ahora es motor y lo usan check-binding, el
  lint del designer, la ESCRITURA de un designer (delphi_edit avisa al momento)
  e insert=metodo, que pone en published lo que el designer pareja cablea. }

interface

uses
  Lsp.DesignerMeta, // la tabla: que es una propiedad, y donde acaban las clases del usuario
  Lsp.DesignerBin, // TLineaForm: las lineas de un form, por EL lector
  Lsp.PascalDecl, // EL lector de clases y LA cadena de ancestros (TMiembroPas)
  System.RegularExpressions; // TRegEx: la de EventoDeObjeto, compilada una vez (RegexDeLineaDeEvento)

type
  { Lo que declaran la clase de un form y sus ancestros del MISMO .pas, de ella
    hacia arriba: lo que mira el cargador (campos para los componentes,
    MethodAddress para los eventos). Cadena: las clases; con Sale, la cadena
    sigue en otra unidad y la ultima es la que ya no esta aqui (la de la
    instalacion, o una base del usuario que no se ve). Lo comparten
    check-binding y el set de un evento (C7 de la 1.29). }
  TMiembrosDeCadena = record
    Cadena: TArray<string>;
    Sale: Boolean;
    Campos, Rutinas: TArray<TMiembroPas>;
  end;

{ LA cadena de AClase en APasTexto con sus miembros (TMiembrosDeCadena). }
function MiembrosDeLaCadena(const APasTexto, AClase: string): TMiembrosDeCadena;

{ EL juez de enlazar AMetodo a un evento de tipo ATipoEvento (Hoja.TypeId: su
  firma, de la tabla M, hecho F; C7 de la 1.29): '' si vale - una rutina de
  instancia de la cadena AMC (la primera de su nombre, como la busca el
  cargador), publicada y con la firma del evento -; si no, por que (un SF_).
  AEsperada: la firma del evento, legible; '' si la tabla no la sabe, y
  entonces la firma no se juzga. }
function JuicioDeManejador(M: TMetaTable; const ATipoEvento, AMetodo: string;
  const AMC: TMiembrosDeCadena; out AEsperada: string): string;

{ El informe JSON de check-binding. APas vacio = el .pas del mismo nombre. La
  jaula del segundo path es de la tool, no de aqui. }
function DesignerBindingJson(const ADfm, APas: string): string;

{ Lo mismo, como lineas de aviso para el lint, sobre las lineas del designer
  que se le dan (las de DESPUES de escribir). Vacio = cuadra, o no hay .pas
  pareja contra el que comparar. ANotaTabla: con avisos, la nota de que los
  juzgo la tabla de ANTES de un cambio en el fuente (DSGN-205), '' si no; va
  aparte, que no es un aviso y no se cuenta como uno. }
function DesignerBindingWarnings(const ADfm: string;
  const ADfmLines: TArray<string>; out ANotaTabla: string): TArray<string>;

{ EL juez de una linea de evento de un form ('OnClick = Button1Click',
  'AfterOpen = Tabla1AfterOpen', sangrada o no) en un objeto de clase AClase
  (su nombre o su identidad): el evento y el metodo; False si no lo es. Que
  la propiedad sea un evento lo dice la tabla M (Kind 'm': un metodo); solo
  si no lo sabe - sin tabla, una clase que no tiene, un item de una coleccion
  (AClase vacia: su clase no la dice el form) - lo dice el nombre (On...).
  Lo decidia siempre el nombre, y los eventos de un TDataSet no empiezan por
  On: medido el 18-oct-2026, check-binding daba clean un AfterOpen sin
  manejador o con el suyo en public, e insert=metodo lo dejaba en public.
  Lo usan el informe, insert=metodo y el analizador de impacto de
  delphi_designer (delete, set de Name). }
function EventoDeObjeto(M: TMetaTable; const AClase, ALinea: string;
  out AEvento, AMetodo: string): Boolean; overload;
{ ...y para quien recorre las lineas de un form entero (check-binding, el lint, el impacto
  de un delete o de un renombre): la misma regla con su regex ya compilada
  (RegexDeLineaDeEvento, una vez por recorrido). La de arriba la compila en CADA llamada, y
  con el patron del identificador eso cuesta (Z3b#3 de la revision de la 1.35). Una TRegEx
  no se comparte entre hilos: la tiene quien recorre. }
function RegexDeLineaDeEvento: TRegEx;
function EventoDeObjeto(const ARegex: TRegEx; M: TMetaTable; const AClase, ALinea: string;
  out AEvento, AMetodo: string): Boolean; overload;

{ La clase de cada linea de un form, por su indice: la del objeto que la
  contiene (su linea de objeto la dice; la RAIZ, ARaiz: la clase que la
  juzga, que la suya es del usuario), o '' dentro de un item de una coleccion
  (su clase no la dice el form). Lo que EventoDeObjeto le pregunta a la
  tabla. }
function ClasesDeLasLineas(const AForm: TArray<TLineaForm>; const ARaiz: string): TArray<string>;

{ La clase que juzga la RAIZ de un form (ClaseDeJuezDeRaiz, sin el motor: lo
  piden el lint tras cada escritura e insert=metodo con el cerrojo de
  escribir): '' sin tabla o si su cadena sale a una base del usuario de otra
  unidad. APas, su .pas; APasTexto, su texto si ya se tiene. }
function JuezDeLaRaiz(M: TMetaTable; const AForm: TArray<TLineaForm>; const APas, APasTexto: string): string;

{ El designer (texto o binario) cablea AMethod como evento (Evento = AMethod,
  juzgado por EventoDeObjeto con la tabla sin esperarla). }
function DesignerWiresMethodFile(const ADfm, AMethod: string): Boolean;

{ Las unidades que el IDE pone en el uses de la INTERFAZ de APas (un .pas) al guardar su
  form - el .dfm o el .fmx de al lado con su nombre (DesignerDeUnidad) -: las de la cadena
  de la clase de cada componente que la tabla de su marco conoce (TMetaTable.
  UnidadesQuePoneElIde, la regla de insert y de check-binding; W12 de la 1.35, medido con
  David). Un heredado no (su campo vive en su ancestro), ni lo de dentro de un frame en
  linea (es de la unidad del frame). [] sin form, con uno que no se lee o sin tabla (sin
  esperarla). Lo que pregunta adduses sin section: la que el form pide va a la interfaz }
function UnidadesQuePideSuForm(const APas: string): TArray<string>;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  Lsp.Texts,
  Lsp.Patch,
  Lsp.DesignerForma, // UnidadDeDesigner: el .pas de un form
  Lsp.JuicioDeForms, // DesignerDeUnidad: EL compositor del form de una unidad
  System.Generics.Collections,
  Lsp.Pascal,
  Lsp.ProjectUnits, // ResolutorDeUnidades: EL juez de "es la misma unidad" (V79)
  Lsp.Json,
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.Deteccion, // EmpiezaPorOtroBom
  Lsp.Puertas;

const
  // la FORMA de una linea de evento - Prop = Metodo, y Prop = sin manejador -;
  // que Prop sea un evento lo dice EsEvento. Los nombres, con EL
  // identificador (Lsp.Pascal): un manejador con enye no casaba.
  // Con puntos: el de un subobjeto tambien lo es (EditLabel.OnClick, DataSource.OnDataChange). Sin ellos,
  // renombrar el componente dejaba esa linea atada al metodo viejo y el form no cargaba, y check-binding
  // no lo veia (B1 de cierre-1-37-0, medido)
  LINEA_DE_EVENTO_RE = '^(' + PATRON_IDENT_PUNTOS + ')\s*=\s*(' + PATRON_IDENT + ')\s*$';
  LINEA_SIN_VALOR_RE = '^(' + PATRON_IDENT_PUNTOS + ')\s*=\s*$';

{ La hoja de la propiedad AProp de un objeto de clase AClase (su nombre o su
  identidad), si la tabla la sabe: False sin tabla, sin la clase o si no
  conoce la propiedad ('?'). Lo que preguntan EsEvento y check-binding (el
  tipo de un evento, por su firma: C7 de la 1.29). }
function HojaDeLaTabla(M: TMetaTable; const AClase, AProp: string; out AHoja: TPropRec): Boolean;
var
  Id: string;
  Hay: Boolean;
begin
  Result := False;
  AHoja := Default(TPropRec);
  if (M <> nil) and (AClase <> '') and M.ClaseDeNombre(AClase, Id) then
  begin
    JuzgaPropiedad(M, Id, AProp, '', AHoja, Hay);
    Result := Hay and (AHoja.Kind <> '?');
  end;
end;

{ La propiedad AProp de un objeto de clase AClase es un evento: lo dice la
  tabla (Kind 'm'), si conoce la clase y llega a la propiedad; si no, el
  nombre (On...: la gramatica de la casa donde no hay juez, declarada). }
function EsEvento(M: TMetaTable; const AClase, AProp: string): Boolean;
var
  Hoja: TPropRec;
begin
  if HojaDeLaTabla(M, AClase, AProp, Hoja) then
    Exit(Hoja.Kind = 'm');
  // 'On' y detras un identificador, por EL de la casa (EsIdentificador, la misma regla que
  // PATRON_IDENT). Era '\AOn' + PATRON_IDENT + '\z' por la forma de clase de TRegEx, que lo compilaba
  // en cada llamada, y lo pregunta cada linea de un recorrido del form (D2 de la revision 3 de la 1.35)
  var Hoja1 := UltimoTrozo(AProp);
  Result := Hoja1.StartsWith('On') and EsIdentificador(Hoja1.Substring(2));
end;

function RegexDeLineaDeEvento: TRegEx;
begin
  Result := TRegEx.Create(LINEA_DE_EVENTO_RE);
end;

function EventoDeObjeto(const ARegex: TRegEx; M: TMetaTable; const AClase, ALinea: string;
  out AEvento, AMetodo: string): Boolean;
var
  Mt: TMatch;
begin
  AEvento := '';
  AMetodo := '';
  // sobre la linea RECORTADA, sin sangria
  Mt := ARegex.Match(ALinea.Trim);
  Result := Mt.Success and EsEvento(M, AClase, Mt.Groups[1].Value);
  if Result then
  begin
    AEvento := Mt.Groups[1].Value;
    AMetodo := Mt.Groups[2].Value;
  end;
end;

function EventoDeObjeto(M: TMetaTable; const AClase, ALinea: string;
  out AEvento, AMetodo: string): Boolean;
begin
  Result := EventoDeObjeto(RegexDeLineaDeEvento, M, AClase, ALinea, AEvento, AMetodo);
end;

// un evento que se quedo sin manejador ('OnClick ='); ARegex, la de LINEA_SIN_VALOR_RE
// compilada por quien recorre (check-binding)
function EventoSinValor(const ARegex: TRegEx; M: TMetaTable; const AClase, ALinea: string): Boolean;
var
  Mt: TMatch;
begin
  Mt := ARegex.Match(ALinea.Trim);
  Result := Mt.Success and EsEvento(M, AClase, Mt.Groups[1].Value);
end;

function ClasesDeLasLineas(const AForm: TArray<TLineaForm>; const ARaiz: string): TArray<string>;
var
  Pila: TArray<string>;
begin
  SetLength(Result, Length(AForm));
  Pila := [];
  for var I := 0 to High(AForm) do
  begin
    if AForm[I].Clase = clfObjeto then
      Pila := Pila + [IfThen(Length(Pila) = 0, ARaiz, AForm[I].ClaseObj)];
    if (Length(Pila) > 0) and (AForm[I].Coleccion = 0) then
      Result[I] := Pila[High(Pila)];
    if (AForm[I].Clase = clfFin) and (Length(Pila) > 0) then
      SetLength(Pila, Length(Pila) - 1);
  end;
end;

function JuezDeLaRaiz(M: TMetaTable; const AForm: TArray<TLineaForm>; const APas, APasTexto: string): string;
var
  Propias: TArray<TPropiedadDelUsuario>;
begin
  Result := '';
  if M = nil then
    Exit;
  for var I := 0 to High(AForm) do
    if AForm[I].Clase = clfObjeto then
      Exit(ClaseDeJuezDeRaiz(M, APas, APasTexto, AForm[I].ClaseObj, Propias, False));
end;

function MiembrosDeLaCadena(const APasTexto, AClase: string): TMiembrosDeCadena;
var
  U: TUnidadPas;
  Mapa: TDictionary<string, string>;
  T: TTipoPas;
begin
  Result := Default(TMiembrosDeCadena);
  U := LeeFuentePascal(APasTexto);
  Mapa := TDictionary<string, string>.Create;
  try
    AnotaAncestros(U, Mapa);
    Result.Cadena := CadenaDeAncestros(Mapa, AClase, Result.Sale);
    for var K := 0 to High(Result.Cadena) do
    begin
      // con Sale, la ultima es la de fuera aunque se llame como una de aqui
      // (la de fuera de una interpuesta)
      if Result.Sale and (K = High(Result.Cadena)) then
        Break;
      T := U.Clase(UltimoTrozo(Result.Cadena[K]));
      if T <> nil then
      begin
        Result.Campos := Result.Campos + T.Campos;
        Result.Rutinas := Result.Rutinas + T.Rutinas;
      end;
    end;
  finally
    Mapa.Free;
    U.Free;
  end;
end;

type
  // lo que dice el juez de un manejador (FalloDeManejador)
  TFalloDeManejador = (fmNinguno, fmNoEsNombre, fmNoEsta, fmFuera, fmNoPublicado,
    fmDeClase, fmOtraFirma);

{ EL juez de un manejador: el del set de un evento y el de check-binding (C7
  de la 1.29). Lo que hace el cargador - MethodAddress: el primer metodo
  PUBLICADO de ese nombre, de la clase hacia arriba - y, si la tabla sabe la
  firma del tipo del evento ATipoEvento (hecho F), su forma (MismaFirma: los
  nombres de los tipos no se juzgan): el cargador no la mira y el evento
  llamaria al metodo con otros parametros. Un constructor
  no es un manejador, y uno de clase recibiria la instancia como su clase.
  AMotivo, el porque (un SF_MANEJADOR_); AEsperada, la firma legible del
  evento, '' si la tabla no la sabe (y entonces no se juzga). }
function FalloDeManejador(M: TMetaTable; const ATipoEvento, AMetodo: string;
  const AMC: TMiembrosDeCadena; out AMotivo, AEsperada: string): TFalloDeManejador;
var
  Firma, Id, Ultima, Clase: string;
  Hallado, Oculto: Integer;
begin
  AMotivo := '';
  AEsperada := '';
  Firma := '';
  if (M <> nil) and (ATipoEvento <> '') and
     M.Firmas.TryGetValue(ClaveDeIdentificador(ATipoEvento), Firma) then
    AEsperada := FirmaLegible(Firma);
  if not EsIdentificador(AMetodo) then
  begin
    AMotivo := MsgFmt(SF_MANEJADOR_NO_ES_NOMBRE_FMT, [AMetodo]);
    Exit(fmNoEsNombre);
  end;
  Hallado := -1;
  Oculto := -1;
  for var K := 0 to High(AMC.Rutinas) do
    if MatchStr(AMC.Rutinas[K].Rutina, ['procedure', 'function']) and
       MismoIdentificador(AMC.Rutinas[K].Nombre, AMetodo) then
    begin
      if AMC.Rutinas[K].Visibilidad in [vpDefecto, vpPublicada] then
      begin
        Hallado := K;
        Break;
      end;
      if Oculto < 0 then
        Oculto := K;
    end;
  if Hallado < 0 then
  begin
    // declarado, pero donde el cargador no lo ve
    if Oculto >= 0 then
    begin
      AMotivo := MsgFmt(SF_MANEJADOR_NO_PUBLICADO_FMT, [AMC.Rutinas[Oculto].Nombre]);
      Exit(fmNoPublicado);
    end;
    // la cadena sale de esta unidad a una clase que no es de la instalacion
    // (o la clase no esta aqui): alli puede estar
    Ultima := '';
    if AMC.Sale and (Length(AMC.Cadena) > 0) then
      Ultima := AMC.Cadena[High(AMC.Cadena)];
    if (Ultima <> '') and not ((M <> nil) and M.ClaseDeNombreEscrito(Ultima, Id)) then
    begin
      AMotivo := MsgFmt(SF_MANEJADOR_FUERA_FMT, [AMetodo, Ultima]);
      Exit(fmFuera);
    end;
    Clase := '';
    if Length(AMC.Cadena) > 0 then
      Clase := AMC.Cadena[0];
    AMotivo := MsgFmt(SF_MANEJADOR_NO_ESTA_FMT, [AMetodo, Clase]);
    Exit(fmNoEsta);
  end;
  if AMC.Rutinas[Hallado].DeClase then
  begin
    AMotivo := MsgFmt(SF_MANEJADOR_DE_CLASE_FMT, [AMC.Rutinas[Hallado].Nombre]);
    Exit(fmDeClase);
  end;
  if (Firma <> '') and (AMC.Rutinas[Hallado].Firma <> '') and
     not MismaFirma(AMC.Rutinas[Hallado].Firma, Firma) then
  begin
    AMotivo := MsgFmt(SF_MANEJADOR_OTRA_FIRMA_FMT, [AMC.Rutinas[Hallado].Nombre,
      FirmaLegible(AMC.Rutinas[Hallado].Firma), AEsperada]);
    Exit(fmOtraFirma);
  end;
  Result := fmNinguno;
end;

function JuicioDeManejador(M: TMetaTable; const ATipoEvento, AMetodo: string;
  const AMC: TMiembrosDeCadena; out AEsperada: string): string;
begin
  FalloDeManejador(M, ATipoEvento, AMetodo, AMC, Result, AEsperada);
end;

const
  { las listas del informe de binding: las ESCRIBE BindingReport y las LEE
    DesignerBindingWarnings, que las recorria por una lista de nombres a mano
    (C1-5 del revisor del paisaje de la 1.28) }
  BINDING_SIN_CAMPO = 'componentsWithoutField';
  BINDING_EVENTO_SIN_METODO = 'eventsWithoutMethod';
  BINDING_METODO_NO_PUBLICADO = 'eventsWithMethodNotPublished';
  BINDING_CAMPO_SIN_OBJETO = 'fieldsWithoutComponent';
  BINDING_NOMBRES_DUPLICADOS = 'duplicateNames';
  BINDING_EVENTO_VACIO = 'eventsWithNoHandler';
  BINDING_SIN_PRESENTACION = 'presentationUnitsMissing';
  BINDING_OTRA_FIRMA = 'eventsWithOtherSignature';
  // un campo publicado de otra clase que su objeto: el IDE pide corregirlo al escribir el form
  BINDING_CAMPO_OTRA_CLASE = 'fieldsOfAnotherClass';
  // ...y la que no es un fallo de carga: los que TReader crea sin campo (su clase la
  // tiene otro campo o la registra su unidad) y el codigo no puede nombrar (C6 de la
  // 1.34). No cuenta para clean ni va en los avisos de tras escribir
  BINDING_CARGA_SIN_CAMPO = 'componentsLoadedWithoutField';
  // la nota de que juzgo la tabla de ANTES de un cambio en el fuente (DSGN-205)
  BINDING_NOTA_TABLA = 'tableNote';
  // las unidades de la cadena de la clase de un componente que el IDE pone en el uses de la
  // interfaz al guardar el form (W12 de la 1.35, medido con David): las que faltan (compila
  // igual: no cuenta para clean ni va en los avisos de tras escribir) y las que estan en la
  // implementacion (desde ese guardado, E2004: cuenta)
  BINDING_EL_IDE_ANADE = 'unitsTheIdeAdds';
  BINDING_EL_IDE_REDECLARA = 'unitsTheIdeRedeclares';

{ Las lineas de DENTRO de un 'inherited' que puede ser un frame heredado: su clase es un frame, o la tabla
  no la conoce (o aun no hay tabla). Lo que un inherited nombra ahi es del frame, no del form. }
function LineasEnFrameHeredado(const AForm: TArray<TLineaForm>; ATabla: TMetaTable): TArray<Boolean>;
var
  Prof, Frame: Integer; // Frame: la profundidad del primero abierto, -1 si ninguno

  function PuedeSerFrame(const AClase: string): Boolean;
  var
    Id: string;
  begin
    Result := (ATabla = nil) or not ATabla.ClaseDeNombreEscrito(AClase, Id) or
      ATabla.Desciende(Id, ID_VCL_CUSTOM_FRAME) or ATabla.Desciende(Id, ID_FMX_FRAME);
  end;

begin
  SetLength(Result, Length(AForm));
  Prof := 0;
  Frame := -1;
  for var I := 0 to High(AForm) do
    if AForm[I].Clase = clfObjeto then
    begin
      Inc(Prof);
      Result[I] := Frame >= 0;
      if (Frame < 0) and (Prof > 1) and (AForm[I].Clave = 'inherited') and PuedeSerFrame(AForm[I].ClaseObj) then
        Frame := Prof;
    end
    else if AForm[I].Clase = clfFin then
    begin
      if Prof = Frame then
        Frame := -1;
      Dec(Prof);
    end;
end;

function BindingReport(const DfmLines: TArray<string>; const APasTexto, Pas: string;
  AIsFmx: Boolean; const ADfm: string): string;
var
  L, Nm, Cl2, Ev, Handler, RootClass, Chain, OClave: string;
  Ret: TJSONObject;
  Miss, MissEv, NotPub, OtraFirma, Extra, Dups, Empty, SinPresentacion, CargaSinCampo, OtraClase: TJSONArray;
  ElIdeAnade, ElIdeRedeclara: TJSONArray;
  UnidadesJuzgadas: TStringList; // cada unidad del IDE, juzgada una vez por informe
  Fields, Seen, Objetos: TStringList;
  I: Integer;
  AncestorOutside, ClassFound, Complete: Boolean;
  // por que no se sabe si la cadena acaba en la instalacion (la tabla aun no esta); '' = se sabe
  TablaQueFalta: string;
  Form: TArray<TLineaForm>;
  Clases: TArray<string>; // la clase de cada linea: la que juzga sus eventos
  Tabla: TMetaTable;
  FaltaTabla: TFaltaTabla;
  UsosDeLaUnidad: TArray<string>; // los dos uses de la unidad del form
  UsosDeLaInterfaz, UsosDeLaImplementacion: TArray<string>; // ...cada uno por su lado
  MC: TMiembrosDeCadena; // la cadena de la raiz: sus campos y los manejadores

  { Los campos publicados de la cadena, del lector de clases (Lsp.PascalDecl,
    por MiembrosDeLaCadena): lo que va antes de cualquier palabra de
    visibilidad es published en una clase $M+, que es justo donde el IDE
    escribe los campos del designer. "A, B: TButton;" son dos componentes, y
    el tipo puede ir cualificado (Vcl.StdCtrls.TButton); uno generico (una
    lista) no es un componente. Cada clase con lo SUYO: se leia por lineas
    hasta el primer 'end;', y un record anidado la cortaba (censo del
    4-oct-2026). Los manejadores los juzga FalloDeManejador. }
  procedure LeeCampos(const ACampos: TArray<TMiembroPas>);
  begin
    for var C in ACampos do
      // un class var no es el campo de un componente: el streaming busca
      // campos de la instancia
      if (C.Visibilidad in [vpDefecto, vpPublicada]) and (C.Tipo <> '') and not C.Generico and
         not C.DeClase then
        // el tipo como esta escrito (con su unidad si la lleva: B16 de la 1.35); quien
        // compara el nombre suelto lo corta el (ClaseConCampo)
        Fields.Values[C.Nombre] := C.Tipo.Trim;
  end;

  { Algun campo publicado de la cadena es de la clase AClase (sin unidad
    delante): lo que mira TReader.GetFieldClass para crear un componente que
    no tiene campo propio. }
  function ClaseConCampo(const AClase: string): Boolean;
  begin
    for var K := 0 to Fields.Count - 1 do
      if SameText(UltimoTrozo(Fields.ValueFromIndex[K]), UltimoTrozo(AClase)) then
        Exit(True);
    Result := False;
  end;

  { La unidad de AClase la registra al ejecutar (RegisterClass, RegisterClasses,
    RegisterFmxClasses: hecho R de la tabla): TReader la crea sin campo, con
    GetClass. Sin tabla no se sabe, y se avisa como cuando no hay campo (el
    aviso dice que carga si la clase esta registrada). }
  function ClaseRegistrada(const AClase: string): Boolean;
  var
    Id: string;
  begin
    // por LA tabla de este juicio (Tabla, pedida una vez antes de todo: B17 de la 1.35)
    Result := (Tabla <> nil) and Tabla.ClaseDeNombreEscrito(AClase, Id) and Tabla.RegistradaAlEjecutar(Id);
  end;

  { Una clase de la instalacion - la tabla de su marco la conoce (sin
    esperarla) -: sus miembros no son del programador ni salen en el .dfm
    como objetos. Donde acaban las clases del usuario, como para el juez de
    la raiz (Lsp.DesignerMeta.ClaseDeJuezDeRaiz). Era una lista de seis
    nombres (TForm, TFrame, TDataModule...): un TForm3D, un TWebModule o un
    TQuickRep eran una base del usuario y el informe salia a medias. Sin
    tabla no se sabe, y se dice ASI, con su motivo en ASinTabla: decia que la
    herencia salia de la unidad (TFichaArticulo -> TFrame) mientras la tabla se
    generaba, medido el 16-dic-2026 (sonda_cadena, F1 de la 1.35). }
  function DeLaInstalacion(const AClase: string; out ASinTabla: string): Boolean;
  var
    Id: string;
  begin
    ASinTabla := '';
    // por LA tabla de este juicio (Tabla): cada pregunta pedia la suya, y una generacion que
    // acababa a mitad juzgaba unas clases con una tabla y otras con otra (B17 de la 1.35)
    if Tabla = nil then
    begin
      // la razon, la forma para una nota (TFaltaTabla: la pone MetaTable siempre que no hay)
      ASinTabla := FaltaTabla.Razon;
      Exit(False);
    end;
    Result := Tabla.ClaseDeNombreEscrito(AClase, Id);
  end;

  { La clase y sus ancestros HASTA DONDE LLEGA ESTA UNIDAD, con sus miembros
    (MiembrosDeLaCadena: la misma que juzga el set de un evento). Un form
    cuyo ancestro vive en otra unidad hereda componentes que este fichero no
    ve: llamarlos ausentes seria mentir, asi que se para y se dice. }
  procedure CollectClass(const AName: string);
  begin
    MC := MiembrosDeLaCadena(APasTexto, AName);
    for var K := 0 to High(MC.Cadena) do
    begin
      if MC.Sale and (K = High(MC.Cadena)) then
      begin
        // por donde sale de la unidad: o la clase no esta declarada aqui, o
        // su cadena sigue en otra unidad (una de la instalacion no:
        // Vcl.Forms.TForm tambien lo es)
        var SinTabla: string;
        if K = 0 then
          ClassFound := False
        else if not DeLaInstalacion(MC.Cadena[K], SinTabla) then
        begin
          AncestorOutside := True;
          TablaQueFalta := SinTabla;
          Chain := Chain + ' -> ' + MC.Cadena[K];
        end;
        Break;
      end;
      if Chain <> '' then
        Chain := Chain + ' -> ';
      Chain := Chain + MC.Cadena[K];
    end;
    LeeCampos(MC.Campos);
  end;

begin
  Fields := TStringList.Create;
  Seen := TStringList.Create;
  Objetos := TStringList.Create;
  UnidadesJuzgadas := TStringList.Create;
  Ret := TJSONObject.Create;
  try
    UnidadesJuzgadas.CaseSensitive := False;
    Fields.CaseSensitive := False;
    Seen.CaseSensitive := False;
    Objetos.CaseSensitive := False;
    // EL lector de las lineas (Lsp.DesignerBin.LineasDeForm): el end de un
    // item de una coleccion no cierra un objeto. Aqui se contaba, el siguiente
    // componente pasaba por el form mismo y no se comprobaba: clean=true en
    // 20 .dfm de ejemplo que no lo estaban (revision de la 1.17.0)
    Form := LineasDeForm(DfmLines);
    // the names of every object of the .dfm, at any depth (for the fields
    // without a component, below)
    for I := 0 to High(DfmLines) do
      if (Form[I].Clase = clfObjeto) and (Form[I].Nombre <> '') then
        Objetos.Add(Form[I].Nombre);
    // ...y en una VISTA FMX, los de su maestro: la vista se carga ENCIMA de
    // el, y el campo de un componente que solo esta en el maestro no es un
    // campo sin componente (V122 de la 1.23.1, una vista de los Samples)
    var Maestro := MaestroDeVistaDeclarada(ADfm);
    if Maestro <> '' then
    begin
      var DelMaestro := SplitToLines(GTextoDeUnidad(Maestro));
      var FormMaestro := LineasDeForm(DelMaestro);
      for var K := 0 to High(FormMaestro) do
        if (FormMaestro[K].Clase = clfObjeto) and (FormMaestro[K].Nombre <> '') then
          Objetos.Add(FormMaestro[K].Nombre);
    end;

    // the root object of the .dfm names the class this form really is
    RootClass := '';
    // (THE reader of an object line: Lsp.DesignerBin.LineaDeObjeto)
    for I := 0 to High(DfmLines) do
      if Form[I].Clase = clfObjeto then
      begin
        // la clase de su unidad: la de una vista FMX es la de su maestro
        // (ClaseEnSuUnidad; V122 de la 1.23.1)
        RootClass := ClaseEnSuUnidad(ADfm, Form[I].ClaseObj);
        Ret.AddPair('form', Form[I].Nombre);
        Ret.AddPair('class', RootClass);
        Break;
      end;
    if RootClass = '' then
      Exit(MsgText(SR_DESIGNER_BINDING_NO_ROOT));
    if EmpiezaPorOtroBom(APasTexto) then
      Exit(MsgFmt(SR_DESIGNER_UNIDAD_OTRO_BOM_FMT, [ExtractFileName(Pas)]));

    ClassFound := True;
    AncestorOutside := False;
    TablaQueFalta := '';
    Chain := '';
    // que propiedad es un evento lo dice la tabla, sin esperarla (esto corre
    // tras cada escritura); la raiz, por la clase que la juzga. UNA tabla para
    // todo el juicio, la cadena incluida (CollectClass: B17 de la 1.35)
    Tabla := MetaTable(AIsFmx, FaltaTabla, 0);
    CollectClass(RootClass);
    Clases := ClasesDeLasLineas(Form, JuezDeLaRaiz(Tabla, Form, Pas, APasTexto));
    Ret.AddPair('inheritanceChain', Chain);

    Miss := TJSONArray.Create;
    Ret.AddPair(BINDING_SIN_CAMPO, Miss);
    CargaSinCampo := TJSONArray.Create;
    Ret.AddPair(BINDING_CARGA_SIN_CAMPO, CargaSinCampo);
    MissEv := TJSONArray.Create;
    Ret.AddPair(BINDING_EVENTO_SIN_METODO, MissEv);
    NotPub := TJSONArray.Create;
    Ret.AddPair(BINDING_METODO_NO_PUBLICADO, NotPub);
    Extra := TJSONArray.Create;
    Ret.AddPair(BINDING_CAMPO_SIN_OBJETO, Extra);
    Dups := TJSONArray.Create;
    Ret.AddPair(BINDING_NOMBRES_DUPLICADOS, Dups);
    Empty := TJSONArray.Create;
    Ret.AddPair(BINDING_EVENTO_VACIO, Empty);
    SinPresentacion := TJSONArray.Create;
    Ret.AddPair(BINDING_SIN_PRESENTACION, SinPresentacion);
    // un manejador con otra firma o de clase: compila y carga, y al
    // dispararse el evento recibe otros parametros (C7 de la 1.29)
    OtraFirma := TJSONArray.Create;
    Ret.AddPair(BINDING_OTRA_FIRMA, OtraFirma);
    OtraClase := TJSONArray.Create;
    Ret.AddPair(BINDING_CAMPO_OTRA_CLASE, OtraClase);
    ElIdeAnade := TJSONArray.Create;
    Ret.AddPair(BINDING_EL_IDE_ANADE, ElIdeAnade);
    ElIdeRedeclara := TJSONArray.Create;
    Ret.AddPair(BINDING_EL_IDE_REDECLARA, ElIdeRedeclara);
    // sus dos uses: la unidad que registra la presentacion estilada de un
    // componente tiene que estar en el programa (V69)
    var UL := LeeFuentePascal(APasTexto);
    try
      UsosDeLaInterfaz := UL.UsesInterface;
      UsosDeLaImplementacion := UL.UsesImplementation;
      UsosDeLaUnidad := UsosDeLaInterfaz + UsosDeLaImplementacion;
    finally
      UL.Free;
    end;
    // ...juzgados como dcc, con los ambitos de SU proyecto (V79)
    var Resolutor := ResolutorDeUnidades(Pas);

    // Anything the class could not be read from makes the two "missing" lists
    // unsafe: what looks absent may simply live where we cannot see.
    Complete := ClassFound and not AncestorOutside;

    // de quien es cada linea: la raiz no se juzga, lo de dentro de un frame en linea tampoco
    // (EL recorrido de la profundidad, Lsp.DesignerBin.DuenosDeLineas)
    var Duenos := DuenosDeLineas(Form);
    var EnFrameHeredado := LineasEnFrameHeredado(Form, Tabla);
    // las dos formas de una linea de evento, compiladas una vez para todo el form (Z3b#3)
    var REvento := RegexDeLineaDeEvento;
    var RSinValor := TRegEx.Create(LINEA_SIN_VALOR_RE);
    for I := 0 to High(DfmLines) do
    begin
      L := DfmLines[I].Trim;
      // every object line counts for the nesting, named or not: an unnamed
      // one ('object TMemo') or a name with an accent did not match, its end
      // popped the parent, and the next component was taken for the form
      // itself and never checked (live test of 1.12.0)
      if Form[I].Clase = clfObjeto then
      begin
        OClave := Form[I].Clave;
        Nm := Form[I].Nombre;
        Cl2 := Form[I].ClaseObj;
        // the form itself is not checked; inside an inline FRAME the objects belong to the
        // frame's own class, not to this form: checking them here called every one missing
        if Duenos[I] <> ddForm then
          Continue;
        // an unnamed object has no field to check
        if Nm <> '' then
        begin
          // un inherited nombra uno que YA existe: los Edit1 de dos frames heredados salian como nombre
          // repetido en un form que el IDE escribe asi (B2 de cierre-1-37-0, medido). El del propio form si
          // cuenta: un object que lo repite no carga (se perdio con B2; revisor de la regla 8, medido)
          if (OClave = 'inherited') and EnFrameHeredado[I] then
            // es del frame, que tiene sus nombres
          else if Seen.IndexOf(Nm) >= 0 then
            Dups.Add(MsgFmt(SF_DSGN_REPITE_UN_NOMBRE_FMT, [Nm, I + 1]))
          else
            Seen.Add(Nm);
          // sin campo, TReader lo crea igual si su CLASE la nombra otro campo
          // publicado de la cadena (System.Classes, GetFieldClass) o si su
          // unidad la registra al ejecutar (GetClass; FMX.Menus registra
          // TMainMenu, FMX.ListBox TListBoxGroupHeader: cuatro Samples salian
          // como que no cargaban): solo se avisa cuando ninguna de las dos
          // (un Sample con cuatro TLabel sin campo y otros con el; 18-oct-2026)
          // ...y si carga, se dice aparte: el codigo no lo puede nombrar (E2003), y DSGN-034
          // decia "a published field per object" (C6 de la 1.34, informe de campo: un
          // TDFSDBEdit sin campo junto a otros con el, clean=true)
          if Complete and (Fields.IndexOfName(Nm) < 0) then
            if not ClaseConCampo(Cl2) and not ClaseRegistrada(Cl2) then
              Miss.Add(MsgFmt(SF_DSGN_NO_TIENE_CAMPO_PUBLICADO_FMT, [Nm, Cl2, I + 1, Cl2]))
            else
              CargaSinCampo.Add(MsgFmt(SF_DSGN_CARGA_SIN_CAMPO_FMT, [Nm, Cl2, I + 1, Nm, Cl2]));
          // ...y el que lo tiene, de SU clase: el IDE lo pide al escribir el form, tambien de una
          // antepasada (medido con David el 17-dic-2026), y al cargar TComponent.SetReference lo
          // pone en el campo sin mirar su tipo. Por la tabla, la identidad de las dos (un nombre
          // con su unidad o sin ella es la misma clase); una que la tabla no conoce (del proyecto,
          // un frame) no se juzga
          var TipoCampo := Fields.Values[Nm];
          var IdObj, IdCampo: string;
          if (TipoCampo <> '') and (Tabla <> nil) and not MismoIdentificador(UltimoTrozo(TipoCampo), UltimoTrozo(Cl2)) and
             Tabla.ClaseDeNombreEscrito(Cl2, IdObj) and Tabla.ClaseDeNombreEscrito(TipoCampo, IdCampo) and
             (IdObj <> IdCampo) then
          begin
            // ...con la unidad de su clase si el uses de la INTERFAZ no la tiene (el campo vive en la
            // clase del form): la nueva puede ser de otra, y el IDE no limpia los uses (David,
            // 17-dic-2026); sin ella el campo corregido no compila. Por la pregunta de insert
            // (FaltaEnElUsesDeLaInterfaz: su resolutor, y solo bajo un condicional tampoco esta);
            // si esta en la implementacion, moverla, que adduses no la pondria (B14 de la 1.35)
            var SuUnidad := Tabla.UnidadDe(IdObj);
            var ConUnidad := '';
            if (SuUnidad <> '') and FaltaEnElUsesDeLaInterfaz(APasTexto, UsosDeLaInterfaz, SuUnidad, Resolutor) then
              if Resolutor.EnUses(UsosDeLaImplementacion, SuUnidad) then
                ConUnidad := MsgFmt(SF_DSGN_CAMPO_SU_UNIDAD_EN_IMPL_FMT,
                  [MsgFmt(SF_DESIGNER_USES_EN_IMPL_FMT, [SuUnidad, TPath.GetFileName(Pas)])])
              else
                ConUnidad := MsgFmt(SF_DSGN_CAMPO_SU_UNIDAD_FMT, [SuUnidad]);
            // (la expresion condicional, no IfThen: IfThen evalua las dos ramas)
            OtraClase.Add(MsgFmt((if Tabla.Desciende(IdObj, IdCampo) then SF_DSGN_CAMPO_DE_ANTEPASADA_FMT
              else SF_DSGN_CAMPO_DE_OTRA_CLASE_FMT), [Nm, Cl2, I + 1, TipoCampo, ConUnidad]));
          end;
        end;
        // la presentacion estilada de su clase, de una unidad que esta no usa
        // (hecho U): compila, carga, y FMX pinta su aviso en su lugar (V69)
        var IdP: string;
        if (Tabla <> nil) and Tabla.ClaseDeNombreEscrito(Cl2, IdP) then
        begin
          for var UP in Tabla.UnidadesDePresentacion(IdP) do
            if not Resolutor.EnUses(UsosDeLaUnidad, UP) then
              SinPresentacion.Add(MsgFmt(SF_DSGN_SIN_UNIDAD_DE_PRESENTACION_FMT,
                [IfThen(Nm = '', Cl2, Nm), Cl2, I + 1, UP, TPath.GetFileName(Pas), UP]));
          // ...y las que el IDE pone en el uses de la INTERFAZ al guardar el form, las de su
          // cadena (UnidadesQuePoneElIde, la regla de insert): sin mirar la implementacion, y
          // la que esta alli da E2004 desde ese guardado (W12 de la 1.35, medido con David;
          // informe de campo: lint CLEAN y, tras guardar en el IDE, el proyecto no compilaba).
          // Por la pregunta de insert (FaltaEnElUsesDeLaInterfaz), cada unidad JUZGADA una vez por
          // informe, este o no, con el primer componente que la pide: esa pregunta relee el uses
          // de la unidad, y por componente eran miles en un form grande (medido: el delete de un
          // boton en un frame de 747 componentes en el NAS, de ~5 a ~13 s). Un heredado
          // (inherited) no: su campo vive en la unidad de su ancestro, y lo que hace el IDE con el
          // no esta medido
          if OClave <> 'inherited' then
          for var UI in Tabla.UnidadesQuePoneElIde(IdP) do
            if UnidadesJuzgadas.IndexOf(UI) < 0 then
            begin
              UnidadesJuzgadas.Add(UI);
              if not FaltaEnElUsesDeLaInterfaz(APasTexto, UsosDeLaInterfaz, UI, Resolutor) then
                Continue;
              if Resolutor.EnUses(UsosDeLaImplementacion, UI) then
                ElIdeRedeclara.Add(MsgFmt(SF_DSGN_EL_IDE_LA_REDECLARA_FMT,
                  [UI, TPath.GetFileName(Pas), IfThen(Nm = '', Cl2, Nm), Cl2, I + 1, UI, UI]))
              else
                ElIdeAnade.Add(MsgFmt(SF_DSGN_EL_IDE_LA_ANADE_FMT,
                  [UI, TPath.GetFileName(Pas), IfThen(Nm = '', Cl2, Nm), Cl2, I + 1, UI]));
            end;
        end;
        Continue;
      end;
      if Form[I].Clase = clfFin then
        Continue;
      // un evento es una propiedad, tambien la de un item de una coleccion
      // (el OnClick de un TButtonItem); un trozo de una cadena partida no
      // (los de DENTRO de un frame en linea tambien: el lector los busca en la raiz, este form, y set los
      // juzga asi; se saltaban y uno sin metodo decia clean: B10 de cierre-1-37-0, medido)
      if Form[I].Clase <> clfPropiedad then
        Continue;
      if EventoSinValor(RSinValor, Tabla, Clases[I], L) then
      begin
        Empty.Add(MsgFmt(SF_DSGN_QUEDADO_SIN_VALOR_FMT, [L, I + 1]));
        Continue;
      end;
      // (OnClick = nil: el IDE lo escribe al quitar en un heredado el metodo de su ancestro)
      if EventoDeObjeto(REvento, Tabla, Clases[I], L, Ev, Handler) and not SameText(Handler, 'nil') then
      begin
        // EL juez del set de un evento (FalloDeManejador): el primer metodo
        // publicado de su nombre, de instancia y con la firma del tipo del
        // evento si la tabla la sabe. Uno que no se ve porque la cadena sale
        // de la unidad (fmFuera) lo dice partialNote
        var HojaEv: TPropRec;
        var TipoEv := '';
        if HojaDeLaTabla(Tabla, Clases[I], Ev, HojaEv) and (HojaEv.Kind = 'm') then
          TipoEv := HojaEv.TypeId;
        var Motivo, Esperada: string;
        case FalloDeManejador(Tabla, TipoEv, Handler, MC, Motivo, Esperada) of
          // Declared, but not where the form loader can find it: the one case
          // the compiler and the first version of this tool both waved through.
          fmNoPublicado:
            NotPub.Add(MsgFmt(SF_DSGN_NO_ESTA_EN_PUBLISHED_FMT, [Ev, Handler, I + 1, Handler]));
          fmNoEsta:
            if Complete then
              MissEv.Add(MsgFmt(SF_DSGN_METODO_NO_DECLARADO_FMT, [Ev, Handler, I + 1, Handler]));
          fmDeClase, fmOtraFirma:
            OtraFirma.Add(MsgFmt(SF_DSGN_OTRA_FIRMA_FMT, [Ev, Handler, I + 1, Motivo]));
        end;
      end;
    end;

    // a published field with no component is the other half of the same slip:
    // the names of every object of the .dfm, by THE reader of that line (it
    // was a third regex here, built per field)
    if Complete then
      for I := 0 to Fields.Count - 1 do
        if Objetos.IndexOf(Fields.Names[I]) < 0 then
          Extra.Add(Fields.Names[I]);

    // clean = el form cuadra. Se llamaba ok, el mismo nombre que "la llamada
    // fue bien" en toda tool: dos significados en un campo (novena revision).
    // Que las listas esten vacias, UNA vez (lo decian aqui y la nota: C1-5)
    var Cuadra := (Miss.Count = 0) and (MissEv.Count = 0) and (NotPub.Count = 0) and
      (OtraFirma.Count = 0) and (Extra.Count = 0) and (Dups.Count = 0) and (Empty.Count = 0) and
      (SinPresentacion.Count = 0) and (OtraClase.Count = 0) and (ElIdeRedeclara.Count = 0);
    Ret.AddPair('clean', TJSONBool.Create(ClassFound and Cuadra));
    if not ClassFound then
      Ret.AddPair('note', MsgFmt(SN_DESIGNER_BINDING_NOCLASS_FMT,
        [RootClass, TPath.GetFileName(Pas)]))
    else
    begin
      // (sin tabla, que no se sabe y por que, no que la herencia salga de la unidad)
      if not Complete and (TablaQueFalta <> '') then
        Ret.AddPair('partialNote', MsgFmt(SN_DESIGNER_BINDING_SIN_TABLA_FMT,
          [Chain, TablaQueFalta]))
      else if not Complete then
        Ret.AddPair('partialNote', MsgFmt(SN_DESIGNER_BINDING_PARTIAL_FMT,
          [Chain]));
      // (cuadrar es cargar: los que cargan sin campo no lo impiden, pero la nota no dice
      // entonces "un campo por objeto")
      // ...y si cuadra, las que el IDE anadira al guardarlo (DSGN-273): con clean=true se perdian
      var MasIde := (if Cuadra and (ElIdeAnade.Count > 0) then
        MsgFmt(SN_DESIGNER_BINDING_IDE_ANADE_FMT, [ElIdeAnade.Count]) else '');
      if not Cuadra then
        Ret.AddPair('note', MsgText(SN_DESIGNER_BINDING_BAD))
      // con la herencia fuera (partialNote, arriba) no se dice "un campo por objeto, ningun
      // campo de mas": eso es justo lo que no se mira (A02 de la auditoria externa de la 1.35)
      else if not Complete then
        Ret.AddPair('note', MsgText(SN_DESIGNER_BINDING_OK_PARCIAL) + MasIde)
      else if CargaSinCampo.Count > 0 then
        Ret.AddPair('note', MsgFmt(SN_DESIGNER_BINDING_OK_CARGA_SIN_CAMPO_FMT, [CargaSinCampo.Count]) + MasIde)
      else
        Ret.AddPair('note', MsgText(SN_DESIGNER_BINDING_OK) + MasIde);
    end;
    // lo que la tabla dice que no hay (un registro, una clase) puede estar en
    // el cambio que aun no tiene: se dice de cuando es (VM, 28-nov-2026)
    // Con algo que no cuadra, la nota pide ademas la tabla de ahora (su casa,
    // Lsp.DesignerMeta.NotaDeHallazgoConLaTablaDeAntes; revisores de la 1.31.1)
    if FaltaTabla.Anterior <> '' then
      // (la expresion condicional, no IfThen: IfThen evalua las dos y pediria la tabla siempre)
      Ret.AddPair(BINDING_NOTA_TABLA, (if ClassFound and Cuadra then FaltaTabla.Anterior
        else NotaDeHallazgoConLaTablaDeAntes(FaltaTabla.Anterior)));
    Result := Ret.ToJSON;
  finally
    Ret.Free;
    UnidadesJuzgadas.Free;
    Objetos.Free;
    Seen.Free;
    Fields.Free;
  end;
end;

function DesignerBindingJson(const ADfm, APas: string): string;
var
  Pas, Enc, DfmTxt: string;
begin
  Pas := APas;
  if not EsRutaDeDesigner(ADfm) then
    Exit(MsgText(SR_DESIGNER_BINDING_NOT_FORM));
  if not TFile.Exists(ADfm) then
    Exit(MsgFmt(SR_DESIGNER_NO_FORM_FMT, [ADfm]));
  // Un binario DANADO antes de buscar la unit: "no encuentro la unit" sobre
  // un form ilegible manda a buscar un fichero que nunca fue el problema.
  // (el motivo es lo que DEVUELVE DesignerFileToText; Enc es el texto, y
  // cuando falla queda vacio: el rechazo salia sin motivo desde el 25-sep)
  // (por EL lector de designers, Lsp.Puertas.TextoDeDesigner: binario o texto)
  var MotivoBin := TextoDeDesigner(ADfm, DfmTxt, Enc);
  if MotivoBin <> '' then
    Exit(MsgEnvuelve(SR_RECHAZADO_FMT, MotivoBin));
  // el troceador de todos (Lsp.Lineas.SplitToLines: un CR suelto es salto)
  var Lineas := SplitToLines(DfmTxt);
  // uno que el parser del IDE no lee por lineas como LineasDeForm: el informe
  // saldria de otras lineas (DSGN-160, 3b del censo de jueces)
  Result := FormaDistintaDeLineas(Lineas, ExtractFileName(ADfm));
  if Result <> '' then
    Exit;
  if Pas = '' then
    Pas := UnidadDeDesigner(ADfm);
  if not TFile.Exists(Pas) then
    Exit(MsgFmt(SR_DESIGNER_NO_UNIT_FMT, [Pas]));
  // la unit, entera: sus clases las lee EL lector (LeeFuentePascal, sobre su
  // codigo: un bloque comentado no declara componentes)
  Result := BindingReport(Lineas, PatchLoadText(Pas, Enc), Pas, EsDesignerFmx(ADfm), ADfm);
end;

function DesignerBindingWarnings(const ADfm: string;
  const ADfmLines: TArray<string>; out ANotaTabla: string): TArray<string>;
var
  Pas, Enc, S, Nombre: string;
  O: TJSONObject;
  Arr: TJSONArray;
  Res: TStringList;
  I: Integer;
begin
  Result := [];
  ANotaTabla := '';
  Pas := UnidadDeDesigner(ADfm);
  if not TFile.Exists(Pas) then
    Exit;
  S := BindingReport(ADfmLines, PatchLoadText(Pas, Enc), Pas, EsDesignerFmx(ADfm), ADfm);
  O := ObjetoJson(S); // EL lector (Lsp.Json): estaba su cuerpo aqui
  if O = nil then
  begin
    // la unidad no se deja leer: lint decia "its .pas matches it"
    if EsMsg(S, SR_DESIGNER_UNIDAD_OTRO_BOM_FMT) then
      Result := [S];
    Exit;
  end;
  Res := TStringList.Create;
  try
    for Nombre in [BINDING_METODO_NO_PUBLICADO, BINDING_OTRA_FIRMA, BINDING_EVENTO_SIN_METODO,
                   BINDING_EVENTO_VACIO, BINDING_SIN_CAMPO, BINDING_NOMBRES_DUPLICADOS,
                   BINDING_SIN_PRESENTACION, BINDING_CAMPO_OTRA_CLASE, BINDING_EL_IDE_REDECLARA] do
      if O.TryGetValue<TJSONArray>(Nombre, Arr) then
        for I := 0 to Arr.Count - 1 do
          Res.Add('  ' + Arr.Items[I].Value);
    if O.TryGetValue<TJSONArray>(BINDING_CAMPO_SIN_OBJETO, Arr) then
      for I := 0 to Arr.Count - 1 do
        Res.Add(MsgFmt(SF_DSGN_CAMPO_SIN_OBJETO_FMT, [Arr.Items[I].Value]));
    if (Res.Count = 0) and not O.GetValue<Boolean>('clean', True) and
       O.TryGetValue<string>('note', S) then
      Res.Add('  ' + S);
    // ...y si lo juzgo la tabla de antes, se dice aparte (DSGN-205)
    if (Res.Count > 0) and O.TryGetValue<string>(BINDING_NOTA_TABLA, S) then
      ANotaTabla := S;
    Result := Res.ToStringArray;
  finally
    Res.Free;
    O.Free;
  end;
end;

function DesignerWiresMethodFile(const ADfm, AMethod: string): Boolean;
var
  Txt, Enc, Ev, Metodo: string;
  Lineas, Clases: TArray<string>;
  Form: TArray<TLineaForm>;
  Falta: TFaltaTabla;
begin
  Result := False;
  if not TFile.Exists(ADfm) then
    Exit;
  if TextoDeDesigner(ADfm, Txt, Enc) <> '' then
    Exit;
  // EL juez del informe, y como lo aplica el informe: la tabla sin esperarla
  // (esto corre con el cerrojo de escribir: insert=metodo) y la raiz por la
  // clase que la juzga, sin el motor; un trozo de una cadena no es una linea
  Lineas := SplitToLines(Txt);
  Form := LineasDeForm(Lineas);
  var Tabla := MetaTable(EsDesignerFmx(ADfm), Falta, 0);
  Clases := ClasesDeLasLineas(Form, JuezDeLaRaiz(Tabla, Form, UnidadDeDesigner(ADfm), ''));
  var REvento := RegexDeLineaDeEvento; // una vez para todo el form (Z3b#3)
  for var I := 0 to High(Lineas) do
    // el mismo metodo aunque la caja de una letra acentuada difiera: asi lo
    // encuentra el streaming (MethodAddress) al cargar el form
    if (Form[I].Clase = clfPropiedad) and EventoDeObjeto(REvento, Tabla, Clases[I], Lineas[I], Ev, Metodo) and
       MismoIdentificador(Metodo, AMethod) then
      Exit(True);
end;

function UnidadesQuePideSuForm(const APas: string): TArray<string>;
var
  Txt, Enc, Id: string;
  Falta: TFaltaTabla;
begin
  Result := [];
  for var EsFmx in [False, True] do
  begin
    var Dfm := DesignerDeUnidad(APas, EsFmx);
    if not TFile.Exists(Dfm) or (TextoDeDesigner(Dfm, Txt, Enc) <> '') then
      Continue;
    // la tabla sin esperarla, como el informe que corre tras escribir
    var Tabla := MetaTable(EsFmx, Falta, 0);
    if Tabla = nil then
      Exit;
    // las lineas por EL lector (LineasDeForm), y de quien es cada una por EL recorrido de
    // check-binding (DuenosDeLineas): la raiz no, lo de dentro de un frame en linea tampoco
    var Form := LineasDeForm(SplitToLines(Txt));
    var Duenos := DuenosDeLineas(Form);
    for var I := 0 to High(Form) do
      if (Form[I].Clase = clfObjeto) and (Duenos[I] = ddForm) and (Form[I].Clave <> 'inherited') and
         Tabla.ClaseDeNombreEscrito(Form[I].ClaseObj, Id) then
        for var U in Tabla.UnidadesQuePoneElIde(Id) do
          if not MatchText(U, Result) then
            Result := Result + [U];
    // una unidad tiene UN form (el .dfm primero, como DesignersDeUnidad)
    Exit;
  end;
end;

end.
