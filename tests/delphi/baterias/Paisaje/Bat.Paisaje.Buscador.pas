unit Bat.Paisaje.Buscador;

{ Lo que mide el paisaje: las fuentes del grupo sin comentarios, y donde sale un formato: en que fichero, linea y rutina. }

interface

uses
  System.RegularExpressionsAPI, Bat.Paisaje.Reglas;

type
  { Un formato, por el motor PCRE que trae Delphi, compilado a codigo maquina. Se le habla directamente, para no crear
    objetos por cada pregunta: aqui son 268 formatos por 180.000 lineas. }
  TPatron = class
  strict private
    FPatron: PPCRE;
    FExtra: PPCREExtra;
    FGrupoIni, FGrupoFin: Integer;
  public
    constructor Create(const AFormato: string; AOpciones: Integer);
    destructor Destroy; override;
    function Busca(P: PChar; ALargo, ADesde: Integer; out AIni: Integer; out AFin: Integer): Boolean;
    { El primer parentesis de la ultima busqueda. }
    property GrupoIni: Integer read FGrupoIni;
    property GrupoFin: Integer read FGrupoFin;
  end;

  { Un fuente ya leido: su codigo sin comentarios, y de cada linea, donde empieza, si es una cabecera y en que rutina esta. }
  TFuente = class
    Ruta, Nombre: string;
    Crudo: string;           // tal cual, con los saltos en LF
    Codigo: string;          // sin comentarios, con las mismas lineas
    Inicio: TArray<Integer>; // desde 0; la ultima, una mas alla del final
    EsCabecera: TArray<Boolean>;
    Rutina: TArray<string>;
    constructor Create(const ARuta, ATexto: string);
    function LineaDe(APos: Integer): Integer;
    function Linea(N: Integer): string;
  end;

  TAcierto = record
    Fuente: TFuente;
    Linea: Integer;
    Rutina, Texto: string;
  end;

{ Sin comentarios ( // llave y parentesis-asterisco ); los literales se quedan: los formatos SON literales. }
function SinComentarios(const T: string): string;
{ Las fuentes de src (sin sus pruebas) y las de vendor que compila el servidor. }
function LeeFuentes(const ARepo: string): TArray<TFuente>;
{ Cada linea de codigo con el formato de la regla. }
function Aciertos(const ARegla: TRegla; const AFuentes: TArray<TFuente>): TArray<TAcierto>;
{ ...los que caen fuera de sus casas, "fichero:linea (rutina) texto"; y AVacias, las casas en las que ya no sale. }
function FueraDeCasa(const ARegla: TRegla; const AAciertos: TArray<TAcierto>; out AVacias: TArray<string>): TArray<string>;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.RegularExpressions, System.Generics.Collections, System.Threading,
  Bat.Arnes;

function SinComentarios(const T: string): string;
var
  S: TStringBuilder;
  EnLlave, EnParen, EnCad: Boolean;
begin
  S := TStringBuilder.Create(Length(T));
  try
    EnLlave := False;
    EnParen := False;
    EnCad := False;
    var P := PChar(T);
    while P^ <> #0 do
    begin
      if P^ = #10 then
      begin
        EnCad := False; // cada linea empieza fuera de una cadena
        S.Append(#10);
      end
      else if EnLlave then
        EnLlave := P^ <> '}'
      else if EnParen then
      begin
        if (P^ = '*') and (P[1] = ')') then
        begin
          EnParen := False;
          Inc(P);
        end;
      end
      else if P^ = '''' then
      begin
        EnCad := not EnCad;
        S.Append(P^);
      end
      else if not EnCad and (P^ = '/') and (P[1] = '/') then
      begin
        while not CharInSet(P[1], [#0, #10]) do
          Inc(P);
      end
      else if not EnCad and (P^ = '{') then
        EnLlave := True
      else if not EnCad and (P^ = '(') and (P[1] = '*') then
      begin
        EnParen := True;
        Inc(P);
      end
      else
        S.Append(P^);
      Inc(P);
    end;
    Result := S.ToString;
  finally
    S.Free;
  end;
end;

{ TPatron }

constructor TPatron.Create(const AFormato: string; AOpciones: Integer);
var
  Error: MarshaledAString;
  Donde: Integer;
begin
  inherited Create;
  FPatron := pcre_compile(PChar(AFormato), PCRE_UTF8 or PCRE_UCP or AOpciones, @Error, @Donde, nil);
  if FPatron = nil then
    raise EBateria.CreateFmt('el formato "%s" no vale (en %d): %s', [AFormato, Donde, string(Error)]);
  FExtra := pcre_study(FPatron, PCRE_STUDY_JIT_COMPILE, @Error);
end;

destructor TPatron.Destroy;
begin
  if FExtra <> nil then
    pcre_free_study(FExtra);
  if FPatron <> nil then
    CallPCREFree(FPatron);
  inherited;
end;

function TPatron.Busca(P: PChar; ALargo, ADesde: Integer; out AIni: Integer; out AFin: Integer): Boolean;
var
  V: array[0..29] of Integer;
begin
  Result := pcre_exec(FPatron, FExtra, P, ALargo, ADesde, PCRE_NO_UTF8_CHECK, @V, Length(V)) >= 0;
  if Result then
  begin
    AIni := V[0];
    AFin := V[1];
    FGrupoIni := V[2];
    FGrupoFin := V[3];
  end;
end;

{ TFuente }

constructor TFuente.Create(const ARuta, ATexto: string);
var
  Ini, Fin: Integer;
begin
  inherited Create;
  Ruta := ARuta;
  Nombre := TPath.GetFileName(ARuta);
  Crudo := ATexto.Replace(#13#10, #10);
  Codigo := SinComentarios(Crudo);
  var L := TList<Integer>.Create;
  try
    L.Add(0);
    for var I := 1 to Length(Codigo) do
      if Codigo[I] = #10 then
        L.Add(I);
    L.Add(Length(Codigo) + 1);
    Inicio := L.ToArray;
  finally
    L.Free;
  end;
  // de cada linea, una vez: si es una cabecera, y en que rutina esta (la ultima cabecera de la columna 0)
  SetLength(EsCabecera, Length(Inicio) - 1);
  SetLength(Rutina, Length(Inicio) - 1);
  var Cabecera := TPatron.Create('^(?:class\s+)?(?:function|procedure|constructor|destructor)\s+([\w.]+)', PCRE_CASELESS);
  try
    var Actual := '';
    for var N := 0 to High(EsCabecera) do
    begin
      var P := PChar(Codigo) + Inicio[N];
      var Largo := Inicio[N + 1] - Inicio[N] - 1;
      var Sangria := 0;
      while (Sangria < Largo) and CharInSet(P[Sangria], [' ', #9]) do
        Inc(Sangria);
      if (Sangria < Largo) and CharInSet(P[Sangria], ['c', 'C', 'd', 'D', 'f', 'F', 'p', 'P']) and
         Cabecera.Busca(P + Sangria, Largo - Sangria, 0, Ini, Fin) then
      begin
        EsCabecera[N] := True;
        if Sangria = 0 then
          Actual := Copy(Codigo, Inicio[N] + Sangria + Cabecera.GrupoIni + 1, Cabecera.GrupoFin - Cabecera.GrupoIni);
      end;
      Rutina[N] := Actual;
    end;
  finally
    Cabecera.Free;
  end;
end;

function TFuente.LineaDe(APos: Integer): Integer;
begin
  if not TArray.BinarySearch<Integer>(Inicio, APos, Result) then
    Dec(Result);
end;

function TFuente.Linea(N: Integer): string;
begin
  Result := Copy(Codigo, Inicio[N] + 1, Inicio[N + 1] - Inicio[N] - 1);
end;

{ Cada linea de codigo con el formato de la regla. El buscador mira el fuente ENTERO y confirma en la linea sola: un \s no
  puede saltar de una a otra. }
function Aciertos(const ARegla: TRegla; const AFuentes: TArray<TFuente>): TArray<TAcierto>;
var
  Ini, Fin, I2, F2: Integer;
begin
  Result := nil;
  var Rx := TPatron.Create(ARegla.Formato, PCRE_MULTILINE);
  try
    for var F in AFuentes do
    begin
      if F.Nombre = 'Lsp.Texts.pas' then
        Continue;
      var P := PChar(F.Codigo);
      var Desde := 0;
      while (Desde < Length(F.Codigo)) and Rx.Busca(P, Length(F.Codigo), Desde, Ini, Fin) do
      begin
        var N := F.LineaDe(Ini);
        // una cabecera (la declaracion de un lanzador) no es una llamada
        if not F.EsCabecera[N] and Rx.Busca(P + F.Inicio[N], F.Inicio[N + 1] - F.Inicio[N] - 1, 0, I2, F2) then
        begin
          var A: TAcierto;
          A.Fuente := F;
          A.Linea := N;
          A.Rutina := F.Rutina[N];
          A.Texto := F.Linea(N);
          Result := Result + [A];
        end;
        Desde := F.Inicio[N + 1];
      end;
    end;
  finally
    Rx.Free;
  end;
end;

{ Una casa con su clase delante es ESE metodo; sin ella, la rutina o el metodo de ese nombre en cualquiera; '*', el fichero. }
function EsSuCasa(const ACasa: TCasa; const A: TAcierto): Boolean;
begin
  Result := (ACasa.Fichero = A.Fuente.Nombre) and ((ACasa.Rutina = '*') or SameText(ACasa.Rutina, A.Rutina) or
    SameText(ACasa.Rutina, A.Rutina.Substring(A.Rutina.LastIndexOf('.') + 1)));
end;

const
  { UnitTests y Pruebas: una prueba calcula lo esperado POR SU CUENTA }
  FUERA: array[0..5] of string = ('\__delphi-patch\', '\__history\', '\__recovery\', '\Compiled\', '\UnitTests\', '\Pruebas\');

function LeeFuentes(const ARepo: string): TArray<TFuente>;
var
  Rutas: TStringList;

  procedure Anade(const F: string);
  begin
    for var X in FUERA do
      if F.Contains(X) then
        Exit;
    Rutas.Add(F);
  end;

begin
  Rutas := TStringList.Create(dupIgnore, True, False);
  try
    var Dprs := TDirectory.GetFiles(ARepo + '\src', '*.dpr', TSearchOption.soAllDirectories);
    for var F in TDirectory.GetFiles(ARepo + '\src', '*.pas', TSearchOption.soAllDirectories) + Dprs do
      Anade(F);
    // las de vendor que compila el servidor: las que nombra un .dpr de src, su juez
    for var D in Dprs do
      if Rutas.IndexOf(D) >= 0 then
        for var M in TRegEx.Matches(TFile.ReadAllText(D), '\bin\s+''([^'']*\\vendor\\[^'']*\.pas)''', [roIgnoreCase]) do
        begin
          var F := TPath.GetFullPath(TPath.Combine(TPath.GetDirectoryName(D), M.Groups[1].Value));
          if TFile.Exists(F) then
            Rutas.Add(F);
        end;
    var Leidas: TArray<TFuente>;
    SetLength(Leidas, Rutas.Count);
    var Lista := Rutas.ToStringArray;
    TParallel.For(0, Integer(High(Lista)),
      procedure(I: Integer)
      begin
        Leidas[I] := TFuente.Create(Lista[I], TFile.ReadAllText(Lista[I]));
      end);
    Result := Leidas;
  finally
    Rutas.Free;
  end;
end;

function FueraDeCasa(const ARegla: TRegla; const AAciertos: TArray<TAcierto>; out AVacias: TArray<string>): TArray<string>;
var
  Usadas: TArray<Boolean>;
begin
  Result := nil;
  AVacias := nil;
  SetLength(Usadas, Length(ARegla.Casas));
  for var A in AAciertos do
  begin
    var EnCasa := False;
    for var I := 0 to High(ARegla.Casas) do
      if EsSuCasa(ARegla.Casas[I], A) then
      begin
        EnCasa := True;
        Usadas[I] := True;
      end;
    if not EnCasa then
      Result := Result + [Format('%s:%d (%s) %s', [A.Fuente.Nombre, A.Linea + 1, A.Rutina, Copy(A.Texto.Trim, 1, 90)])];
  end;
  for var I := 0 to High(ARegla.Casas) do
    if not Usadas[I] then
      AVacias := AVacias + [ARegla.Casas[I].Fichero + '/' + ARegla.Casas[I].Rutina];
end;

end.
