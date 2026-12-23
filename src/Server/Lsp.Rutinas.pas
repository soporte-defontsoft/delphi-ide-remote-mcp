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
{ ...y las lineas (0-based) con una CABECERA de rutina de ese nombre, tenga cuerpo o no: una
  declaracion, una anidada en otra, o una de una rama que no se leyo }
function CabecerasDelNombre(const AFuente, ANombre: string): TArray<Integer>;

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
  Lsp.Lineas,
  Lsp.Pascal;

{ Las de una vista (el codigo, sin comentarios), que empieza en la linea ADesde del fuente. Si no tiene
  ninguna - un trozo sin cabecera de unit ni de program -, las de ella como un implementation }
function CuerposDeLaVista(const AVista: string; ADesde: Integer = 0): TArray<TCuerpoPas>;

  function De(const ATexto: string): TArray<TCuerpoPas>;
  begin
    try
      var U := LeeUnidadPascal(ATexto);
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

{ Lo de las ramas que no se leen (en blanco en AActivo), trozo a trozo: cada una por su lado, que
  juntas no son un fuente }
function CuerposDeLasOtrasRamas(const AFuente, AVista, AActivo: string): TArray<TCuerpoPas>;
begin
  Result := [];
  // las lineas con una directiva: ahi acaba cada trozo
  var ConDirectiva := TDictionary<Integer, Boolean>.Create;
  try
    var Inicios := IniciosDeLinea(AFuente);
    for var D in DirectivasPascal(AFuente) do
      ConDirectiva.AddOrSetValue(LineaEnTabla(Inicios, D.Inicio) - 1, True);
    var V := LineasDelTexto(AVista);
    var A := LineasDelTexto(AActivo);
    var I := 0;
    while I <= High(V) do
    begin
      // un trozo: seguidas en blanco en la rama leida, hasta la directiva que lo cierra
      var Desde := I;
      var HayCabecera := False;
      var HayCuerpo := False;
      while (I <= High(V)) and ((I > High(A)) or (A[I].Trim = '')) and
            not ConDirectiva.ContainsKey(I) do
      begin
        if V[I].Trim <> '' then
        begin
          var Plegada := SinMayusculas(V[I]);
          // (la palabra antes que EL lector de la cabecera: es una expresion regular, 0,45 ms por linea)
          for var P in PALABRAS_DE_RUTINA do
            HayCabecera := HayCabecera or Plegada.Contains(P);
          HayCuerpo := HayCuerpo or Plegada.Contains('begin') or Plegada.Contains('asm');
        end;
        Inc(I);
      end;
      // (leer un trozo cuesta: Winapi.Windows tiene miles de cabeceras sin cuerpo en las otras ramas)
      if HayCabecera and HayCuerpo then
        Result := Result + CuerposDeLaVista(string.Join(sLineBreak, Copy(V, Desde, I - Desde)), Desde);
      if I = Desde then
        Inc(I);
    end;
  finally
    ConDirectiva.Free;
  end;
end;

function CuerposDelFuente(const AFuente: string): TArray<TCuerpoPas>;

  function Pisa(const C: TCuerpoPas; const AOtros: TArray<TCuerpoPas>): Boolean;
  begin
    Result := False;
    for var O in AOtros do
      if (C.Linea <= O.LineaFin) and (O.Linea <= C.LineaFin) then
        Exit(True);
  end;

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

function CabecerasDelNombre(const AFuente, ANombre: string): TArray<Integer>;
begin
  Result := [];
  var N := UltimoTrozo(NombreDeRutina(ANombre));
  if N = '' then
    Exit;
  var Lineas := LineasDelTexto(CodigoPascal(AFuente));
  for var I := 0 to High(Lineas) do
  begin
    // (EL lector de una cabecera es una expresion regular: solo donde esta el nombre)
    if not SinMayusculas(Lineas[I]).Contains(SinMayusculas(N)) then
      Continue;
    var Col := ColumnaDelNombreDeRutina(Lineas[I]);
    if Col < 0 then
      Continue;
    // hasta los parametros, el tipo o el ';': TForm1.Guarda(...), Guarda: Integer
    var Escrito := NombreDeRutina(Copy(Lineas[I], Col + 1, MaxInt));
    if MismoIdentificador(UltimoTrozo(Escrito), N) then
      Result := Result + [I];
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
