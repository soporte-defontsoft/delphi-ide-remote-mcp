unit Lsp.Rutinas;

{ LAS RUTINAS DE UN FUENTE, POR SU NOMBRE Y POR SU LINEA: delphi_read routine= y delphi_search (routine=
  y el in de cada acierto), R7 de la 1.38. Encima de EL lector (Lsp.PascalDecl) y del preprocesador
  (Lsp.Preproceso), que los ayudantes que pintan los forms no llevan: por eso no vive en el lector. }

interface

uses
  Lsp.PascalDecl; // TCuerpoPas

{ Las rutinas con cuerpo de un fuente TAL CUAL; [] si no se deja leer. Para quien solo quiere eso:
  donde empieza y acaba cada una. (Solo sus lineas: PosIni y las demas, a 0.) Con directivas condicionales, por UNA rama (la de un Win64,
  Lsp.Preproceso.TextoActivo): leidas las dos a la vez, una cabecera en cada rama con un cuerpo comun, o
  un begin en cada una, dejaban sin rutina o en la de otra todo lo de detras (revisor de la 1.38: 1.735
  de 23.488 cabeceras de las fuentes del IDE, en 17 unidades; Vcl.Forms, Vcl.Grids...). Las de la otra
  rama, si no pisan a ninguna. Un trozo sin cabecera (un .inc) se lee como un implementation. }
function CuerposDelFuente(const AFuente: string): TArray<TCuerpoPas>;

type
  { Una CABECERA de rutina de un nombre dado (CabecerasDelNombre) }
  TCabeceraDeRutina = record
    Linea: Integer;  // 0-based
    Escrito: string; // su nombre como va escrito alli: TFoo.Guarda, o Guarda en una declaracion y en una anidada
  end;

{ ...y las lineas con una CABECERA de rutina de ese nombre, tenga cuerpo o no: una
  declaracion, una anidada en otra, o una de una rama que no se leyo }
function CabecerasDelNombre(const AFuente, ANombre: string): TArray<TCabeceraDeRutina>;
{ De esas, las que tienen un cuerpo que routine= NO mira (ASuyas: las de ACuerpos que si mira): la de
  dentro de otra rutina - anidada; ADentroDe dice en cual, '' si en ninguna - y la del implementation (una
  declaracion del interface no lo es) que no empieza ninguna de ACuerpos y trae su begin antes de la siguiente
  leida, que es la de una rama de un IFDEF que no se pudo delimitar (dos cabeceras con un cuerpo comun, no:
  ese se mira). Con el nombre pedido con su clase, solo las escritas asi. Una declaracion, que no
  tiene cuerpo, no sale. Lo que la lectura no supo delimitar se DICE: buscar en Guarda daba 3 aciertos de
  5 y nada decia que habia otra dentro de otra rutina (revisor de la 1.38) }
function CabecerasSinMirar(const AFuente, ANombre: string; const ACuerpos, ASuyas: TArray<TCuerpoPas>;
  out ADentroDe: TArray<string>): TArray<Integer>;

{ El nombre de una rutina como lo apunta Cuerpos, de como lo escriba quien pide: con la palabra
  delante, con su cabecera detras o con los genericos }
function NombreDeRutina(const ANombre: string): string;

{ Las de ACuerpos que ANombre nombra (routine= de delphi_read y delphi_search, R7 de la 1.38): la que
  se llama asi entera (TForm1.Guarda; Guarda, una global) y, si no hay ninguna, las que acaban en ese
  nombre (Guarda de cualquier clase, TInner.Guarda). Como lo escriba quien pide (NombreDeRutina).
  Varias: una sobrecarga, dos clases, o las dos ramas de un IFDEF. ATodas: tambien las que acaban en
  el, aunque haya una global que se llame asi - buscar en Limpiar es buscar en todas, y leer la
  global dice las otras (dirigido de Hermes de la 1.38: habia un TFormMain.Limpiar y nadie lo decia) }
function RutinasDelNombre(const ACuerpos: TArray<TCuerpoPas>; const ANombre: string;
  ATodas: Boolean = False): TArray<TCuerpoPas>;

{ El nombre de la de ACuerpos donde cae ALinea (0-based); '' si en ninguna. }
function RutinaDeLaLinea(const ACuerpos: TArray<TCuerpoPas>; ALinea: Integer): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Lsp.Preproceso, // TextoActivo: UNA rama de los condicionales
  Lsp.ClausulaUses, // SeccionEnLineas: donde empieza el implementation
  Lsp.Lineas,
  Lsp.Pascal;

{ Las de una vista (el codigo, sin comentarios), que empieza en la linea ADesde del fuente. Si no tiene
  ninguna - un trozo sin cabecera de unit ni de program -, las de ella como un implementation }
function CuerposDeLaVista(const AVista: string; ADesde: Integer = 0): TArray<TCuerpoPas>;

  function De(const ATexto: string): TArray<TCuerpoPas>;
  begin
    try
      var U := LeeUnidadPascal(ATexto, True); // (una rama: los tipos de dentro de un cuerpo, con su end)
      try
        Result := U.Cuerpos;
      finally
        U.Free;
      end;
    except
      Result := [];
    end;
  end;

begin
  Result := De(AVista);
  if Length(Result) = 0 then
    Result := De('unit Trozo; interface implementation ' + AVista + sLineBreak + 'end.');
  for var I := 0 to High(Result) do
  begin
    Inc(Result[I].Linea, ADesde);
    Inc(Result[I].LineaFin, ADesde);
    // las posiciones serian las de este texto, no las del fuente: aqui solo valen las lineas
    Result[I].PosIni := 0;
    Result[I].PosFin := 0;
    Result[I].CuerpoIni := 0;
    Result[I].CuerpoFin := 0;
  end;
end;

{ Si C comparte alguna linea con una de AOtros }
function Pisa(const C: TCuerpoPas; const AOtros: TArray<TCuerpoPas>): Boolean;
begin
  Result := False;
  for var O in AOtros do
    if (C.Linea <= O.LineaFin) and (O.Linea <= C.LineaFin) then
      Exit(True);
end;

{ Si APlegada (una linea de la vista, sin mayusculas) lleva APalabra ENTERA, por EL juez de un identificador entero:
  como subcadena, un BeginUpdate o un HasMore de una clase del implementation pasaban por el begin o el asm de un
  cuerpo, y SEARCH-013 daba por "no mirada" una simple declaracion (segunda pasada de revisores de la 1.38, medido) }
function LlevaLaPalabra(const APlegada, APalabra: string): Boolean;
begin
  Result := False;
  var P := Pos(APalabra, APlegada);
  while (P > 0) and not Result do
  begin
    Result := EsIdentificadorEnteroEn(APlegada, P, Length(APalabra));
    P := Pos(APalabra, APlegada, P + 1);
  end;
end;

{ Si entre las lineas ADesde y AHasta (sin ella) de la vista puede haber una rutina con cuerpo: una de sus palabras
  y un begin o un asm. Leer un trozo cuesta, y Winapi.Windows tiene miles de cabeceras sin cuerpo en las otras ramas }
function PuedeTenerRutina(const AVista: TArray<string>; ADesde, AHasta: Integer): Boolean;
begin
  var HayCabecera := False;
  var HayCuerpo := False;
  for var I := ADesde to AHasta - 1 do
    if AVista[I].Trim <> '' then
    begin
      var Plegada := SinMayusculas(AVista[I]);
      // (la palabra antes que EL lector de la cabecera: es una expresion regular, 0,45 ms por linea)
      for var P in PALABRAS_DE_RUTINA do
        HayCabecera := HayCabecera or Plegada.Contains(P);
      HayCuerpo := HayCuerpo or LlevaLaPalabra(Plegada, 'begin') or LlevaLaPalabra(Plegada, 'asm');
    end;
  Result := HayCabecera and HayCuerpo;
end;

{ Lo de las ramas que no se leen (en blanco en AActivo), cada una por su lado, que juntas no son un fuente. Una rama
  se lee de DOS maneras, y la segunda solo pone lo que la primera no da:
  - ENTERA, con las directivas que lleve dentro, como cualquier fuente (CuerposDelFuente): cortada en la primera, una
    rutina de Android con un IFDEF DEBUG salia hasta el, como si acabara ahi (revisor de la 1.38).
  - TROZO A TROZO, entre cada dos de sus directivas: leida entera, una rutina con el cuerpo repartido en ramas que
    aqui no se leen se queda en su cabecera, y las de detras pasan por anidadas en ella y no salen (medido el
    24-dic-2026 en System.SysUtils: cuatro de TCharSetEncoding, tras GetEncodingName).
  De las dos, la que no acaba donde se lee (su end esta fuera) no se da: no se sabe hasta donde llega.
  GRAMATICA PROPIA: el compilador no lee lo que no compila, y no hay a quien preguntar que rutinas tiene }
function CuerposDeLasOtrasRamas(const AFuente, AVista, AActivo: string): TArray<TCuerpoPas>;
begin
  Result := [];
  // las lineas con una directiva, y cuanto abren o cierran las que empiezan en ella
  var ConDirectiva := TDictionary<Integer, TArray<TCondicional>>.Create;
  try
    var Inicios := IniciosDeLinea(AFuente);
    for var D in DirectivasPascal(AFuente) do
      for var L := LineaEnTabla(Inicios, D.Inicio) - 1 to LineaEnTabla(Inicios, D.Inicio + D.Largo - 1) - 1 do
      begin
        var Suyas: TArray<TCondicional>;
        if not ConDirectiva.TryGetValue(L, Suyas) then
          Suyas := [];
        if L = LineaEnTabla(Inicios, D.Inicio) - 1 then
          Suyas := Suyas + [CondicionalDe(D.Nombre)];
        ConDirectiva.AddOrSetValue(L, Suyas);
      end;
    var F := LineasDelTexto(AFuente);
    var V := LineasDelTexto(AVista);
    var A := LineasDelTexto(AActivo);
    var I := 0;
    while I <= High(V) do
    begin
      // una rama empieza en codigo que la rama leida no tiene...
      if ConDirectiva.ContainsKey(I) or (V[I].Trim = '') or ((I <= High(A)) and (A[I].Trim <> '')) then
      begin
        Inc(I);
        Continue;
      end;
      // ...y acaba en la directiva que la cierra
      var Desde := I;
      var Hondo := 0;
      while (I <= High(V)) and (Hondo >= 0) do
      begin
        var Suyas: TArray<TCondicional>;
        if ConDirectiva.TryGetValue(I, Suyas) then
        begin
          for var C in Suyas do
            if C = cdAbre then
              Inc(Hondo)
            else if (C = cdCierra) or ((C in [cdRama, cdSiNo]) and (Hondo = 0)) then
              Dec(Hondo);
          if Hondo < 0 then
            Break;
        end
        else if (I <= High(A)) and (A[I].Trim <> '') then
          Break;
        Inc(I);
      end;
      if not PuedeTenerRutina(V, Desde, I) then
        Continue;
      var DeLaRama: TArray<TCuerpoPas> := [];
      for var C in CuerposDelFuente(string.Join(sLineBreak, Copy(F, Desde, I - Desde))) do
        if C.LineaFin < I - Desde then
        begin
          var Suyo := C;
          Inc(Suyo.Linea, Desde);
          Inc(Suyo.LineaFin, Desde);
          DeLaRama := DeLaRama + [Suyo];
        end;
      var K := Desde;
      while K < I do
      begin
        var Ini := K;
        while (K < I) and not ConDirectiva.ContainsKey(K) do
          Inc(K);
        if PuedeTenerRutina(V, Ini, K) then
          for var C in CuerposDeLaVista(string.Join(sLineBreak, Copy(V, Ini, K - Ini)), Ini) do
            if (C.LineaFin < K) and not Pisa(C, DeLaRama) then
              DeLaRama := DeLaRama + [C];
        Inc(K);
      end;
      Result := Result + DeLaRama;
    end;
  finally
    ConDirectiva.Free;
  end;
end;

function CuerposDelFuente(const AFuente: string): TArray<TCuerpoPas>;
begin
  var Vista := CodigoPascal(AFuente);
  if not SinMayusculas(AFuente).Contains('$if') then
    Exit(CuerposDeLaVista(Vista));
  var Simbolos := SimbolosDeDelphi(FloatToStrF(CompilerVersion, ffFixed, 4, 1, TFormatSettings.Invariant), 'Win64');
  try
    var Activo := TextoActivo(AFuente, Simbolos);
    Result := CuerposDeLaVista(Activo);
    var DeUnaRama := Copy(Result);
    for var C in CuerposDeLasOtrasRamas(AFuente, Vista, Activo) do
      if not Pisa(C, DeUnaRama) then
        Result := Result + [C];
  finally
    Simbolos.Free;
  end;
  TArray.Sort<TCuerpoPas>(Result, TComparer<TCuerpoPas>.Construct(
    function(const A, B: TCuerpoPas): Integer
    begin
      Result := A.Linea - B.Linea;
    end));
end;

{ Las de ALineas, la vista del codigo por lineas }
function CabecerasEn(const ALineas: TArray<string>; const ANombre: string): TArray<TCabeceraDeRutina>;
var
  Una: TCabeceraDeRutina;
begin
  Result := [];
  var N := UltimoTrozo(NombreDeRutina(ANombre));
  if N = '' then
    Exit;
  for var I := 0 to High(ALineas) do
  begin
    // (EL lector de una cabecera es una expresion regular: solo donde esta el nombre)
    if not SinMayusculas(ALineas[I]).Contains(SinMayusculas(N)) then
      Continue;
    var Col := ColumnaDelNombreDeRutina(ALineas[I]);
    if Col < 0 then
      Continue;
    // hasta los parametros, el tipo o el ';': TForm1.Guarda(...), Guarda: Integer
    var Escrito := NombreDeRutina(Copy(ALineas[I], Col + 1, MaxInt));
    if MismoIdentificador(UltimoTrozo(Escrito), N) then
    begin
      Una.Linea := I;
      // (entero, con su clase si la lleva: la columna es la del nombre solo)
      Una.Escrito := NombreDeRutina(ALineas[I]);
      Result := Result + [Una];
    end;
  end;
end;

function CabecerasDelNombre(const AFuente, ANombre: string): TArray<TCabeceraDeRutina>;
begin
  Result := CabecerasEn(LineasDelTexto(CodigoPascal(AFuente)), ANombre);
end;

function CabecerasSinMirar(const AFuente, ANombre: string; const ACuerpos, ASuyas: TArray<TCuerpoPas>;
  out ADentroDe: TArray<string>): TArray<Integer>;
begin
  Result := [];
  ADentroDe := [];
  var Pedido := NombreDeRutina(ANombre);
  var Codigo := CodigoPascal(AFuente);
  var Lineas := LineasDelTexto(Codigo);
  // donde empieza su implementation (-1 en un programa, que no tiene interface): una cabecera sin clase de antes es
  // una declaracion; de detras puede ser la de una rutina GLOBAL en una rama que no se delimito
  var LineaImpl, C1, C2: Integer;
  if not SeccionEnLineas(Codigo, 'implementation', LineaImpl, C1, C2) then
    LineaImpl := -1;
  for var Cab in CabecerasEn(Lineas, ANombre) do
  begin
    // la que se mira, o una de dentro de ella
    if RutinaDeLaLinea(ASuyas, Cab.Linea) <> '' then
      Continue;
    // una leida que routine= no nombra (la de otra clase, pedida con la suya)
    var Leida := False;
    for var C in ACuerpos do
      Leida := Leida or (C.Linea = Cab.Linea);
    if Leida then
      Continue;
    var Dentro := RutinaDeLaLinea(ACuerpos, Cab.Linea);
    if Dentro = '' then
    begin
      // fuera de toda rutina, sin su clase y en el interface: una declaracion. (Se saltaba toda la que no llevase
      // clase, y una rutina global en media rama sin delimitar ni se miraba ni se decia - rev8 de la 1.38, medido)
      if not Cab.Escrito.Contains('.') and (Cab.Linea < LineaImpl) then
        Continue;
      // ...y la que dice ella misma que no trae cuerpo (forward, external), tambien
      var SuLinea := SinMayusculas(Lineas[Cab.Linea]);
      if LlevaLaPalabra(SuLinea, 'forward') or LlevaLaPalabra(SuLinea, 'external') then
        Continue;
      // ...y con ella, la de una rama que no se delimito, si trae su begin antes de la siguiente
      // rutina leida: dos cabeceras, una por rama, con UN cuerpo comun no, que ese cuerpo se mira
      var Hasta := Length(Lineas);
      for var C in ACuerpos do
        if (C.Linea > Cab.Linea) and (C.Linea < Hasta) then
          Hasta := C.Linea;
      if not PuedeTenerRutina(Lineas, Cab.Linea, Hasta) then
        Continue;
    end;
    if Pedido.Contains('.') and not MismoIdentificador(Cab.Escrito, Pedido) and
       not MismoIdentificador(Copy(Cab.Escrito, Length(Cab.Escrito) - Length(Pedido), MaxInt), '.' + Pedido) then
      Continue;
    Result := Result + [Cab.Linea];
    ADentroDe := ADentroDe + [Dentro];
  end;
end;

function NombreDeRutina(const ANombre: string): string;
begin
  // hasta sus parametros, su tipo o su ';', sin <...> y sin las palabras de delante
  var N := '';
  var Dentro := 0;
  for var C in ANombre do
    if C = '<' then
      Inc(Dentro)
    else if C = '>' then
      Dec(Dentro)
    else if Dentro > 0 then
      Continue
    else if CharInSet(C, ['(', ':', ';']) then
      Break
    else
      N := N + C;
  var Trozos := N.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
  while (Length(Trozos) > 1) and
        (SameText(Trozos[0], 'class') or MatchText(Trozos[0], PALABRAS_DE_RUTINA)) do
    Delete(Trozos, 0, 1);
  Result := string.Join('', Trozos);
end;

function RutinasDelNombre(const ACuerpos: TArray<TCuerpoPas>; const ANombre: string;
  ATodas: Boolean): TArray<TCuerpoPas>;
begin
  Result := [];
  var N := NombreDeRutina(ANombre);
  if N = '' then
    Exit;
  for var C in ACuerpos do
    if MismoIdentificador(C.Nombre, N) then
      Result := Result + [C];
  if ATodas or (Length(Result) = 0) then
    for var C in ACuerpos do
      if MismoIdentificador(Copy(C.Nombre, Length(C.Nombre) - Length(N), MaxInt), '.' + N) then
        Result := Result + [C];
end;

function RutinaDeLaLinea(const ACuerpos: TArray<TCuerpoPas>; ALinea: Integer): string;
begin
  Result := '';
  for var C in ACuerpos do
    if (ALinea >= C.Linea) and (ALinea <= C.LineaFin) then
      Exit(C.Nombre);
end;

end.
