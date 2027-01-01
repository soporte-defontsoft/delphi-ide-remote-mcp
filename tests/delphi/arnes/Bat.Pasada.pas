unit Bat.Pasada;

{ Lo que midio la pasada ENTERA anterior, en un fichero junto a este programa: cuanto tardo cada bateria y cuantas comprobaciones dio.
  Con ella van primero las mas largas, y se ve lo que una lista de seiscientas lineas esconde: la que ahora mide menos y sigue verde, la
  que ya no corre, la que tarda mucho mas. }

interface

uses
  System.Generics.Collections;

type
  TMedida = record
    Nombre: string;
    Segundos: Double;
    Bien: Integer;
    Verde: Boolean; // las comprobaciones de una roja no son la base de nada
  end;

  TPasada = class
  strict private
    FAntes: TDictionary<string, TMedida>; // vacio si no la hay
    class function Fichero: string;
    { Mucho menos: un cuarto o mas de sus comprobaciones, o todas. }
    class function MideMenos(const AHoy, AAntes: TMedida): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    { Las mas largas primero: la ultima en acabar no deja paradas a las demas. La que no se sabe, un minuto. }
    procedure Ordena(var ANombres: TArray<string>);
    { Lo que hay que mirar de la de ahora, en lineas. AEntera: si es de todas; si no, no se dice cual falta. }
    function Compara(const AHoy: TArray<TMedida>; AEntera: Boolean): TArray<string>;
    { Lo que midio una en la de antes: para las pruebas de esto mismo. }
    procedure Recuerda(const ANombre: string; ABien: Integer);
    { La de ahora, para la siguiente; solo la de una pasada entera. }
    procedure Guarda(const AHoy: TArray<TMedida>);
  end;

{ Los bytes que prueba una pasada, en lineas: el servidor y los programas que viajan a su lado, y el de las baterias. Como las escribe run_all.py;
  y lo que dice de uno el registro de una pasada: su sha256, '' si no lo lleva. }
function Binarios: TArray<string>;
function HuellaEnElLog(const ALog, ANombre: string): string;

{ La linea que resume una pasada; la ultima que lleva un registro; y si esa pasada vale para publicar: '' o por que no. Verde no basta: una que
  mide mucho menos, una que no corrio, o no tener con que compararlo, tampoco valen. }
function LineaDeResumen(ABaterias, ABien, AMal, ARojas: Integer; ASegundos: Double): string;
function ResumenDe(const ALog: string): string;
function PorQueNoVale(const ALog: string): string;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Defaults, System.Math, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

const
  MIDE_MENOS = 'MIDE MENOS que la vez anterior';
  NO_HA_CORRIDO = 'NO HA CORRIDO, y la vez anterior si';
  SIN_ANTERIOR = 'no hay una pasada entera anterior';

function Binarios: TArray<string>;

  procedure Suma(const ANombre, AFichero: string);
  begin
    Result := Result + [Format('BINARIO %s sha256=%s', [ANombre, HuellaDe(AFichero)])];
  end;

begin
  Result := nil;
  var Junto := ExtractFileDir(ExeBajoPrueba);
  Suma(ExtractFileName(ExeBajoPrueba), ExeBajoPrueba);
  for var F in TDirectory.GetFiles(Junto, 'Delphi*.exe') do
    if not SameFileName(F, ExeBajoPrueba) then
      Suma(ExtractFileName(F), F);
  if TDirectory.Exists(Junto + '\node') then
    for var F in TDirectory.GetFiles(Junto + '\node', 'Mcp*') do
      Suma('node/' + ExtractFileName(F), F);
  Suma(ExtractFileName(ParamStr(0)), ParamStr(0));
end;

function HuellaEnElLog(const ALog, ANombre: string): string;
begin
  Result := '';
  // la ultima: un registro con dos pasadas pegadas
  for var M in TRegEx.Matches(ALog, '^BINARIO ' + TRegEx.Escape(ANombre) + ' sha256=([0-9a-f]{64})\r?$', [roMultiLine]) do
    Result := M.Groups[1].Value;
end;

function LineaDeResumen(ABaterias, ABien, AMal, ARojas: Integer; ASegundos: Double): string;
begin
  Result := Format('== %d baterias | %d checks OK | %d fallos | %d rojas | %.0f s ==', [ABaterias, ABien, AMal, ARojas, ASegundos]);
end;

function ResumenDe(const ALog: string): string;
begin
  Result := '';
  for var M in TRegEx.Matches(ALog, '^== \d+ baterias \| .* ==', [roMultiLine]) do
    Result := M.Value;
end;

function PorQueNoVale(const ALog: string): string;
begin
  var Resumen := ResumenDe(ALog);
  if Resumen = '' then
    Exit('no acabo: no lleva su resumen');
  if not Resumen.Contains('| 0 fallos | 0 rojas |') then
    Exit('no es verde: ' + Resumen);
  for var Pega in [MIDE_MENOS, NO_HA_CORRIDO, SIN_ANTERIOR] do
  begin
    var M := TRegEx.Match(ALog, '^' + TRegEx.Escape(Pega) + '.*', [roMultiLine]);
    if M.Success then
      Exit(M.Value.TrimRight);
  end;
  Result := '';
end;

class function TPasada.Fichero: string;
begin
  Result := ChangeFileExt(ParamStr(0), '.pasada.json');
end;

constructor TPasada.Create;
begin
  FAntes := TDictionary<string, TMedida>.Create;
  if not TFile.Exists(Fichero) then
    Exit;
  var J := TJson.De(TFile.ReadAllText(Fichero, TEncoding.UTF8));
  for var N in J.Textos do
  begin
    var M: TMedida;
    M.Nombre := N;
    M.Segundos := J[N]['ms'].Num(0) / 1000;
    M.Bien := J[N]['bien'].Num(0);
    M.Verde := True;
    FAntes.Add(N, M);
  end;
end;

destructor TPasada.Destroy;
begin
  FAntes.Free;
  inherited;
end;

class function TPasada.MideMenos(const AHoy, AAntes: TMedida): Boolean;
begin
  Result := AHoy.Verde and (AAntes.Bien > 0) and (AHoy.Bien <= AAntes.Bien * 0.75);
end;

procedure TPasada.Ordena(var ANombres: TArray<string>);
begin
  if FAntes.Count = 0 then
    Exit;
  TArray.Sort<string>(ANombres, TComparer<string>.Construct(
    function(const A, B: string): Integer
    var
      Ma, Mb: TMedida;
    begin
      if not FAntes.TryGetValue(A, Ma) then
        Ma.Segundos := 60;
      if not FAntes.TryGetValue(B, Mb) then
        Mb.Segundos := 60;
      Result := CompareValue(Mb.Segundos, Ma.Segundos);
      if Result = 0 then
        Result := CompareText(A, B);
    end));
end;

function TPasada.Compara(const AHoy: TArray<TMedida>; AEntera: Boolean): TArray<string>;
var
  Antes: TMedida;
begin
  Result := nil;
  if FAntes.Count = 0 then
    Exit(TArray<string>.Create(SIN_ANTERIOR + ': no se sabe si alguna midio menos o no corrio'));
  var Algo := '';
  for var M in AHoy do
  begin
    if not FAntes.TryGetValue(M.Nombre, Antes) then
      Continue;
    if MideMenos(M, Antes) then
      Result := Result + [Format(MIDE_MENOS + ': %s, %d comprobaciones, eran %d', [M.Nombre, M.Bien, Antes.Bien])]
    else if M.Verde and (M.Bien < Antes.Bien) then
      Algo := Algo + Format(' %s (%d, eran %d)', [M.Nombre, M.Bien, Antes.Bien]);
    // el corpus del disenador paso de 100 s a 1.830 y nadie lo vio (18-oct-2026)
    if (Antes.Segundos >= 10) and (M.Segundos > Antes.Segundos * 1.5) and (M.Segundos - Antes.Segundos > 30) then
      Result := Result + [Format('tarda mucho mas: %s, %.0f s, eran %.0f', [M.Nombre, M.Segundos, Antes.Segundos])];
  end;
  if Algo <> '' then
    Result := Result + ['alguna comprobacion menos:' + Algo];
  if not AEntera then
    Exit;
  var Hoy := TDictionary<string, Boolean>.Create;
  try
    for var M in AHoy do
      Hoy.AddOrSetValue(M.Nombre, True);
    for var N in FAntes.Keys do
      if not Hoy.ContainsKey(N) then
        Result := Result + [NO_HA_CORRIDO + ': ' + N];
  finally
    Hoy.Free;
  end;
end;

procedure TPasada.Recuerda(const ANombre: string; ABien: Integer);
begin
  var M := Default(TMedida);
  M.Nombre := ANombre;
  M.Bien := ABien;
  M.Verde := True;
  FAntes.AddOrSetValue(ANombre, M);
end;

procedure TPasada.Guarda(const AHoy: TArray<TMedida>);
var
  Antes: TMedida;
begin
  var J := TJSONObject.Create;
  try
    for var M in AHoy do
    begin
      var Bien := M.Bien;
      // una bajada que nadie ha mirado no pasa a ser la base: la siguiente ya no avisaria. Una buena se acepta quitando su linea del fichero
      if FAntes.TryGetValue(M.Nombre, Antes) and (not M.Verde or MideMenos(M, Antes)) then
        Bien := Antes.Bien;
      J.AddPair(M.Nombre, TJSONObject.Create.AddPair('ms', TJSONNumber.Create(Round(M.Segundos * 1000))).AddPair('bien', TJSONNumber.Create(Bien)));
    end;
    // la que no ha corrido se queda: si no, la siguiente tampoco la echaria de menos
    for var N in FAntes.Keys do
      if J.Values[N] = nil then
        J.AddPair(N, TJSONObject.Create.AddPair('ms', TJSONNumber.Create(Round(FAntes[N].Segundos * 1000))).AddPair('bien',
          TJSONNumber.Create(FAntes[N].Bien)));
    TFile.WriteAllText(Fichero, J.Format(1), TEncoding.UTF8);
  finally
    J.Free;
  end;
end;

end.
