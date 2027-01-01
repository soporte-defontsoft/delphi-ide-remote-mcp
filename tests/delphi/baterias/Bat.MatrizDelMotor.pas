unit Bat.MatrizDelMotor;

{ LA matriz del motor: cada aparicion de cada nombre de Bat.Formas, preguntada a las tools contra una verdad que comprobo el
  compilador. David: "si no, estamos tapando parches, prueba sobre prueba". Medido con el motor a pelo (sin el servidor): da la
  LINEA y nunca la columna; su peticion declaration contesta la rutina que contiene la posicion, salvo en una cabecera; calla en
  la declaracion de ciertas formas, y desde otra aparicion la senala; y no mira la visibilidad (un campo privado tapa a la
  variable de la unidad que se llama igual). De tests\python\test_matriz_del_motor_138.py.

  M0 en FRIO: con el servidor recien arrancado, la primera llamada de todas. El motor contesta un error (-32603) o null mientras
     abre el proyecto, y hay que esperarlo
  M1 delphi_definition (definition y declaration) en cada aparicion: el simbolo de esa posicion, con su nombre y su columna.
     Ninguna respuesta falsa; donde el motor no contesta nunca, SIN_RESPUESTA, y ninguna mas (la lista solo encoge)
  M2 delphi_references desde cada declaracion: ninguna confirmada que sea de otro simbolo, y lo que falte, en unverified
  M3 delphi_rename_symbol (vista previa) desde cada declaracion: si se deja, cambia justo sus apariciones
  M4 delphi_hover en cada aparicion: la linea que dice es una donde ESE nombre se declara }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, System.Generics.Collections, Bat.Arnes, Bat.Formas,
  Lsp.Texts;

const
  PLAZO = 300;
  { Los simbolos de los que el motor no da la definicion en alguna aparicion, preguntado tambien desde las demas: un parametro de
    un tipo de rutina o de una propiedad, uno de tipo (TT), la clausula de resolucion de una interfaz, el accesor de una
    propiedad de su interfaz, el tipo de un puntero escrito antes que el, la etiqueta en su sitio, y el campo de una generica por
    una INSTANCIA (L.FIt de un TG<Integer>: hover dice 'TG<System.Integer>.FIt', que no es el nombre de ninguna clase de la
    unidad; dentro de la clase si se sabe, y se mide en 'clase_generica') }
  SIN_RESPUESTA: TArray<string> = ['anonima/AN1', 'etiqueta/Et1', 'etiquetas/Et:a', 'etiquetas/Et:b', 'generica_usada/FIt1',
    'interfaces_iguales/Lee:a', 'interfaces_iguales/Lee:b', 'interfaz/Lee1', 'interfaz/Pon1', 'metodo_generico/TT',
    'propiedad_indexada/APar2', 'resolucion_de_metodo/IC1', 'resolucion_de_metodo/Lee1', 'resolucion_de_metodo/Otro1',
    'tipo_funcion/APar1', 'tipo_metodo/APar1', 'tipo_puntero/TC1', 'tipo_referencia/APar1'];
  { ...y de los que da la de otro que se llama igual, y nada lo desmiente: el campo PRIVADO por la variable, y dos declaraciones
    en la misma linea (el motor solo da la linea) }
  DA_OTRO: TArray<string> = ['campo_y_variable/Niv:g', 'parametro_como_rutina/Eco:p', 'records_en_una_linea/CX:b'];
  { (en references y en rename, tambien el otro de cada pareja) }
  CONFUNDE: TArray<string> = ['campo_y_variable/Niv:g', 'parametro_como_rutina/Eco:p', 'records_en_una_linea/CX:b',
    'campo_y_variable/Niv:f', 'parametro_como_rutina/Eco:r', 'records_en_una_linea/CX:a'];
  { ...y de los que hover describe a otro que se llama igual (los de DA_OTRO que hover conoce) }
  HOVER_DE_OTRO: TArray<string> = ['campo_y_variable/Niv:g'];
  { Las cuentas de hoy (1.40.0, 28-dic-2026), que solo pueden crecer. Sin ellas, references podia dejar de contestar del todo y sus
    dos comprobaciones salian verdes (miran lo que contesta), hover se conformaba con 400 y rename con el 80 % }
  REFERENCES_CONTESTA = 341;
  HOVER_CONTESTA = 539;
  RENAME_SE_DEJA = 317;

type
  TSimbolo = class
  strict private
    FPapeles: TDictionary<Char, TAparicion>;
  public
    Clave, Nombre: string;
    Sitios: TArray<string>;    // todas sus apariciones, 'UF_x.pas:12:5'
    Cabeceras: TArray<string>; // las que declaran un parametro: se declara en las dos cabeceras, y vale cualquiera
    constructor Create(const AClave, ANombre: string);
    destructor Destroy; override;
    property Papeles: TDictionary<Char, TAparicion> read FPapeles;
    function Declara: TAparicion;
    function Cuerpo: TAparicion; // la cabecera de su cuerpo, o la declaracion si no tiene
  end;

  TMatriz = class
  strict private
    FBase, FJaula, FProyecto, FExe, FEjemplo: string;
    FFuentes: TArray<TFuentePascal>;
    FVerdad: TArray<TAparicion>;
    FSimbolos: TObjectDictionary<string, TSimbolo>;
    FClaves: TArray<string>;
    FSrv: TStdio;
    function Lineas(const AUnidad: string): TArray<string>;
    function EnCabecera(const A: TAparicion): Boolean;
    function Familia(S: TSimbolo): TArray<string>;
    function Pregunta(const ATool: string; const A: TAparicion; const ACampo: string = ''; const AValor: string = ''): string;
    function Dice(const A: TAparicion; const AQue: string): string;
    procedure Prepara;
    procedure EnFrio;
    procedure Definiciones;
    procedure ElNombreDeLaUnidad;
    procedure Hovers;
    procedure ReferenciasYRenombrados;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Mide;
  end;

function Sitio(const AUnidad: string; ALinea, AColumna: Integer): string; overload;
begin
  Result := Format('%s:%d:%d', [AUnidad, ALinea, AColumna]);
end;

function Sitio(const A: TAparicion): string; overload;
begin
  Result := Sitio(A.Unidad, A.Linea, A.Columna);
end;

{ Los sitios de una lista de delphi_references o de una vista previa: folders / files / hits. }
function Filas(const AResp: TJson; const ACampo: string): TArray<string>;
begin
  Result := nil;
  for var D in AResp[ACampo].Lista do
    for var F in D['files'].Lista do
      for var H in F['hits'].Lista do
        Pon(Result, Sitio(F['name'].Txt, H['line0'].Num, H['character0'].Num));
end;

{ TSimbolo }

constructor TSimbolo.Create(const AClave, ANombre: string);
begin
  inherited Create;
  Clave := AClave;
  Nombre := ANombre;
  FPapeles := TDictionary<Char, TAparicion>.Create;
end;

destructor TSimbolo.Destroy;
begin
  FPapeles.Free;
  inherited;
end;

function TSimbolo.Declara: TAparicion;
begin
  Result := FPapeles['='];
end;

function TSimbolo.Cuerpo: TAparicion;
begin
  if not FPapeles.TryGetValue('@', Result) then
    Result := Declara;
end;

{ TMatriz }

constructor TMatriz.Create;
begin
  inherited Create;
  FSimbolos := TObjectDictionary<string, TSimbolo>.Create([doOwnsValues]);
  LeeFormas(FFuentes, FVerdad);
  for var A in FVerdad do
  begin
    var S: TSimbolo;
    if not FSimbolos.TryGetValue(A.Simbolo, S) then
    begin
      S := TSimbolo.Create(A.Simbolo, A.Nombre);
      FSimbolos.Add(A.Simbolo, S);
      FClaves := FClaves + [A.Simbolo];
    end;
    Pon(S.Sitios, Sitio(A));
    if A.Papel <> ' ' then
      S.Papeles.AddOrSetValue(A.Papel, A);
  end;
  for var A in FVerdad do
    if EnCabecera(FSimbolos[A.Simbolo].Declara) and EnCabecera(A) then
      Pon(FSimbolos[A.Simbolo].Cabeceras, Sitio(A));
end;

destructor TMatriz.Destroy;
begin
  FSrv.Free;
  FSimbolos.Free;
  inherited;
end;

function TMatriz.Lineas(const AUnidad: string): TArray<string>;
begin
  for var F in FFuentes do
    if F.Nombre = AUnidad then
      Exit(F.Texto.Split([#10]));
  Result := nil;
end;

{ Cae entre los parentesis de una cabecera, partida o no. }
function TMatriz.EnCabecera(const A: TAparicion): Boolean;
const
  RUTINA = 'function |procedure |constructor |operator ';
begin
  var L := Lineas(A.Unidad);
  var K := A.Linea;
  while (K > A.Linea - 6) and not TRegEx.IsMatch(L[K], RUTINA) do
    Dec(K);
  var Antes := string.Join(#10, Copy(L, K, A.Linea - K) + [Copy(L[A.Linea], 1, A.Columna)]);
  Result := TRegEx.IsMatch(Antes, RUTINA) and (Antes.CountChar('(') > Antes.CountChar(')'));
end;

{ Las apariciones que se renombran con el: las suyas, y las del metodo que redefine o lo redefine. }
function TMatriz.Familia(S: TSimbolo): TArray<string>;
const
  DOS: TArray<string> = ['virtual_override/Pi1:b', 'virtual_override/Pi1:h'];
begin
  if not MatchStr(S.Clave, DOS) then
    Exit(S.Sitios);
  Result := FSimbolos[DOS[0]].Sitios + FSimbolos[DOS[1]].Sitios;
end;

function TMatriz.Pregunta(const ATool: string; const A: TAparicion; const ACampo, AValor: string): string;
begin
  if ACampo = '' then
    Exit(FSrv.Call(ATool, ['path', FProyecto + '\' + A.Unidad, 'line', A.Linea, 'character', A.Columna], PLAZO));
  Result := FSrv.Call(ATool, ['path', FProyecto + '\' + A.Unidad, 'line', A.Linea, 'character', A.Columna, ACampo, AValor], PLAZO);
end;

function TMatriz.Dice(const A: TAparicion; const AQue: string): string;
begin
  Result := Format('%s, linea %d (%s): %s', [A.Simbolo, A.Linea + 1, Copy(Lineas(A.Unidad)[A.Linea].Trim, 1, 60), AQue]);
end;

procedure TMatriz.Prepara;
begin
  FBase := Carpeta('d_matriz_motor');
  FExe := CopiaExe(FBase + '\srv', []);
  FJaula := FBase + '\jail';
  FProyecto := FJaula + '\p';
  ForceDirectories(FJaula);
  var S := TStdio.Create(FExe, ['DELPHI_MCP_ROOTS=' + FJaula], 'matriz', PLAZO);
  try
    S.Call('delphi_create', ['kind', 'project-console', 'name', 'Matriz', 'dir', FProyecto], 120);
    FEjemplo := VariableDeRsvars(S, 'BDSCOMMONDIR') + '\Samples\Object Pascal\VCL\InetWinSockets\Web.Win.Sockets.pas';
  finally
    S.Free;
  end;
  for var F in FFuentes do
    Escribe(FProyecto + '\' + F.Nombre, F.Texto.Replace(#10, #13#10), TEncoding.ASCII);
end;

{ Una declaracion que el motor calla, en el proyecto; y un paquete de los ejemplos del IDE, copiado, en el que el motor contesta
  -32603 a lo primero que se le pide (3 de 3; con un proyecto de delphi_create no pasa). }
procedure TMatriz.EnFrio;
var
  Vez: Integer;

  procedure Una(const ATool, ARaiz, ARuta: string; ALinea, AColumna: Integer; const AQuiere: string);
  begin
    var S := TStdio.Create(FExe, ['DELPHI_MCP_ROOTS=' + ARaiz, Format('LOCALAPPDATA=%s\casa%d', [FBase, Vez])], 'frio', PLAZO);
    try
      Inc(Vez);
      var R := S.Call(ATool, ['path', ARuta, 'line', ALinea, 'character', AColumna], PLAZO);
      Check(Format('M0 en frio, %s en %s', [ATool, TPath.GetFileName(ARuta)]), R.Contains(AQuiere), Copy(R, 1, 300));
    finally
      S.Free;
    end;
  end;

begin
  Vez := 0;
  var D := FSimbolos['tipo_array/TV1'].Declara;
  Una('delphi_references', FJaula, FProyecto + '\' + D.Unidad, D.Linea, D.Columna, '"confirmed"');
  if not TFile.Exists(FEjemplo) then
    Exit;
  var Suelta := FBase + '\suelta';
  TDirectory.Copy(TPath.GetDirectoryName(FEjemplo), Suelta);
  var L := TFile.ReadAllLines(FEjemplo, TEncoding.ANSI);
  for var I := 0 to High(L) do
    if L[I].Contains('FBytesReceived :=') then
    begin
      Una('delphi_definition', Suelta, Suelta + '\' + TPath.GetFileName(FEjemplo), I, L[I].IndexOf('FBytesReceived'), '"path"');
      Exit;
    end;
  Check('M0 el ejemplo del IDE trae FBytesReceived', False, FEjemplo);
end;

procedure TMatriz.Definiciones;
var
  Falsas, Calla, DaOtro: TArray<string>;

  procedure Una(const A: TAparicion; const AKind: string; const AEspera: TAparicion);
  begin
    var S := FSimbolos[A.Simbolo];
    var J := TJson.De(Pregunta('delphi_definition', A, 'kind', AKind));
    if J['path'].Txt = '' then
    begin
      Pon(Calla, S.Clave);
      Exit;
    end;
    var Da := Sitio(TPath.GetFileName(J['path'].Txt), J['line0'].Num, J['character0'].Num);
    if MatchStr(Da, S.Cabeceras + [Sitio(AEspera)]) and SameText(J['name'].Txt, A.Nombre) then
      Exit;
    Pon(DaOtro, S.Clave);
    if not MatchStr(S.Clave, DA_OTRO) then
      Falsas := Falsas + [Dice(A, Format('%s da %s %s', [AKind, Da, J['name'].Txt]))];
  end;

begin
  for var A in FVerdad do
  begin
    Una(A, 'definition', FSimbolos[A.Simbolo].Cuerpo);
    Una(A, 'declaration', FSimbolos[A.Simbolo].Declara);
  end;
  Check(Format('M1 definition y declaration en %d apariciones: ninguna respuesta falsa (ROJA contra la 1.37.0)', [Length(FVerdad)]),
    (Falsas = nil) and (Length(FVerdad) > 800), Junta(Falsas));
  Check('M1b ...y donde el motor no contesta, los de siempre', Menos(Calla, SIN_RESPUESTA) = nil, Junta(Menos(Calla, SIN_RESPUESTA)));
  Check('M1c ...y las dos listas, al dia: lo que ya contesta sale de ellas',
    (Menos(SIN_RESPUESTA, Calla) = nil) and (Menos(DA_OTRO, DaOtro) = nil),
    Junta(Menos(SIN_RESPUESTA, Calla)) + ' / ' + Junta(Menos(DA_OTRO, DaOtro)));
end;

procedure TMatriz.ElNombreDeLaUnidad;
begin
  var A: TAparicion;
  A.Unidad := 'UF_locales.pas';
  A.Linea := 0;
  A.Columna := Length('unit ');
  var R := Pregunta('delphi_definition', A);
  var J := TJson.De(R);
  Check('M1d el nombre de la unidad en su cabecera es esa linea, y no se renombra desde ahi', (J['name'].Txt = 'UF_locales') and
    (J['line0'].Num = 0) and not TJson.De(Pregunta('delphi_rename_symbol', A, 'newname', 'UOtra'))['applicable'].Si, Copy(R, 1, 300));
end;

procedure TMatriz.Hovers;
var
  DeOtro, Ejemplos: TArray<string>;
begin
  var Cuantos := 0;
  for var A in FVerdad do
  begin
    var R := Pregunta('delphi_hover', A);
    var M := TRegEx.Match(R, '\A(\S+\.\w+):(\d+) \(');
    if not M.Success then
      Continue;
    Inc(Cuantos);
    var S := FSimbolos[A.Simbolo];
    var Suyas := S.Cabeceras;
    for var P in S.Papeles.Values do
      Suyas := Suyas + [Sitio(P)];
    var Dada := Format('%s:%d:', [M.Groups[1].Value, StrToInt(M.Groups[2].Value) - 1]);
    var Suya := False;
    for var X in Suyas do
      Suya := Suya or X.StartsWith(Dada);
    if Suya then
      Continue;
    Pon(DeOtro, S.Clave);
    if not MatchStr(S.Clave, HOVER_DE_OTRO) then
      Ejemplos := Ejemplos + [Dice(A, Format('hover dice la linea %s: %s', [M.Groups[2].Value, Copy(R, 1, 160)]))];
  end;
  Check(Format('M4 hover en %d apariciones: ninguno describe la declaracion de OTRO del mismo nombre (ROJA sin el arreglo)', [Cuantos]),
    Ejemplos = nil, Junta(Ejemplos));
  Check(Format('M4d ...y contesta en las %d de siempre', [HOVER_CONTESTA]), Cuantos >= HOVER_CONTESTA, Cuantos.ToString);
  Check('M4b ...y su lista, al dia', Menos(HOVER_DE_OTRO, DeOtro) = nil, Junta(Menos(HOVER_DE_OTRO, DeOtro)));
  var R := Pregunta('delphi_hover', FSimbolos['excepciones_anidadas/E:c'].Declara);
  Check('M4c el segundo on E: de un except: su linea tal cual, y dice que el motor describia la del primero (LSP-067)',
    Es(R, SN_HOVER_DE_OTRA_DECLARACION_FMT) and R.Contains('EAbort') and not R.Contains('EConvertError'), Copy(R, 1, 500));
end;

procedure TMatriz.ReferenciasYRenombrados;
var
  Sobran, Faltan, Inexactas, Mudas: TArray<string>;

  { Lo que uno tiene y el otro no. }
  function Distintas(const A, B: TArray<string>): TArray<string>;
  begin
    Result := Menos(A, B) + Menos(B, A);
  end;

begin
  var SeDeja := 0;
  var Contesta := 0;
  for var K in FClaves do
  begin
    var S := FSimbolos[K];
    var Suyos := Familia(S);
    var Segura := not MatchStr(K, CONFUNDE);
    var J := TJson.De(Pregunta('delphi_references', S.Declara));
    var Si := Filas(J, 'confirmed');
    if Segura and (Menos(Si, Suyos) <> nil) then
      Sobran := Sobran + [Dice(S.Declara, Junta(Menos(Si, Suyos)))];
    if J.Hay then
      Inc(Contesta)
    else
      Mudas := Mudas + [K];
    if J.Hay and Segura and (Menos(S.Sitios, Si + Filas(J, 'unverified')) <> nil) then
      Faltan := Faltan + [Dice(S.Declara, Junta(Menos(S.Sitios, Si + Filas(J, 'unverified'))))];
    J := TJson.De(Pregunta('delphi_rename_symbol', S.Declara, 'newname', S.Nombre + 'Zz'));
    if J['applicable'].Si then
    begin
      Inc(SeDeja);
      if Segura and not Mismos(Filas(J, 'changes'), Suyos) then
        Inexactas := Inexactas + [Dice(S.Declara, Junta(Distintas(Filas(J, 'changes'), Suyos)))];
    end;
  end;
  Writeln(Format('NOTA: references contesta en %d de %d; rename se deja en %d', [Contesta, Length(FClaves), SeDeja]), ' ', Junta(Mudas));
  Check(Format('M2 references desde las %d declaraciones: ninguna confirmada de otro', [Length(FClaves)]), Sobran = nil, Junta(Sobran));
  Check('M2b ...y lo que falta se dice', Faltan = nil, Junta(Faltan));
  Check(Format('M2c ...y contesta en las %d de siempre', [REFERENCES_CONTESTA]), Contesta >= REFERENCES_CONTESTA, Junta(Mudas));
  Check(Format('M3 rename desde las %d: si se deja, sus apariciones y nada mas', [Length(FClaves)]), Inexactas = nil, Junta(Inexactas));
  Check(Format('M3b ...y se deja en las %d de siempre (la 1.37.0, en 1 de cada 4 no)', [RENAME_SE_DEJA]), SeDeja >= RENAME_SE_DEJA,
    SeDeja.ToString);
end;

procedure TMatriz.Mide;
begin
  Prepara;
  Tramo('M0', EnFrio);
  FSrv := TStdio.Create(FExe, ['DELPHI_MCP_ROOTS=' + FJaula], 'matriz', PLAZO);
  Pregunta('delphi_hover', FSimbolos['tipo_array/G1'].Declara); // el proyecto, abierto
  Tramo('M1', Definiciones);
  Tramo('M1d', ElNombreDeLaUnidad);
  Tramo('M4', Hovers);
  Tramo('M2 y M3', ReferenciasYRenombrados);
  FreeAndNil(FSrv);
  Borra(FBase);
end;

procedure Bateria;
begin
  var M := TMatriz.Create;
  try
    M.Mide;
  finally
    M.Free;
  end;
end;

initialization
  Apunta('matriz_del_motor_138', 'la matriz del motor 1.38', Bateria);

end.
