unit Bat.Llamadas;

{ Lo que tarda el servidor en cada cosa que le piden las baterias: la tabla de donde se le puede ganar velocidad. Cada bateria apunta las
  suyas y, si la lanzo una pasada, las dice al acabar, sumadas por lo que se pide; el lanzador las junta. Lo que se pide desde varios hilos
  se solapa: la suma puede pasar de lo que duro la bateria. }

interface

uses
  System.JSON;

type
  TLlamadas = record
    Bateria, Que: string;
    Veces: Integer;
    Ms, Peor: UInt64;
  end;

{ Como se llama lo que se pide: la tool, y lo que la hace ser una cosa u otra (la orden, la plataforma). }
function QuePide(const ATool: string; AArgs: TJSONObject): string;
procedure ApuntaLlamada(const AQue: string; AMs: UInt64);
{ En una bateria, al acabar. Sin pasada no dice nada. }
procedure DiceLasLlamadas;

{ En el lanzador: que las que lance las digan; las que dijo una; y las de todas, a un fichero junto a este programa y, las que mas suman,
  en lineas. }
procedure PideLasLlamadas;
function LlamadasDe(const ABateria, ASalida: string): TArray<TLlamadas>;
function GuardaLasLlamadas(const ATodas: TArray<TLlamadas>): TArray<string>;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.SyncObjs, System.Generics.Collections, System.Generics.Defaults,
  System.Math;

const
  SE_PIDEN = 'BATERIAS_LLAMADAS';
  LINEA = 'LLAMADAS';
  { Lo que distingue dos llamadas a la misma tool; lo demas (rutas, textos) es de cada bateria. }
  LO_QUE_DISTINGUE: TArray<string> = ['command', 'kind', 'target', 'platform'];
  LAS_QUE_SE_DICEN = 15;

var
  Mias: TDictionary<string, TLlamadas>;
  Cerrojo: TCriticalSection;

function QuePide(const ATool: string; AArgs: TJSONObject): string;
begin
  Result := ATool;
  if AArgs <> nil then
    for var K in LO_QUE_DISTINGUE do
    begin
      var V := AArgs.GetValue(K);
      if (V is TJSONString) and (V.Value <> '') and (Length(V.Value) < 30) then
        Result := Result + ' ' + V.Value.Replace(#9, ' ').Replace(#10, ' ').Replace(#13, ' ');
    end;
end;

procedure Suma(ADonde: TDictionary<string, TLlamadas>; const AQue: string; AVeces: Integer; AMs, APeor: UInt64);
var
  L: TLlamadas;
begin
  if not ADonde.TryGetValue(AQue, L) then
    L := Default(TLlamadas);
  L.Que := AQue;
  Inc(L.Veces, AVeces);
  Inc(L.Ms, AMs);
  L.Peor := Max(L.Peor, APeor);
  ADonde.AddOrSetValue(AQue, L);
end;

procedure ApuntaLlamada(const AQue: string; AMs: UInt64);
begin
  Cerrojo.Enter;
  try
    Suma(Mias, AQue, 1, AMs, AMs);
  finally
    Cerrojo.Leave;
  end;
end;

procedure DiceLasLlamadas;
begin
  if GetEnvironmentVariable(SE_PIDEN) = '' then
    Exit;
  Cerrojo.Enter;
  try
    for var L in Mias.Values do
      Writeln(string.Join(#9, [LINEA, L.Que, L.Veces.ToString, L.Ms.ToString, L.Peor.ToString]));
    Mias.Clear;
  finally
    Cerrojo.Leave;
  end;
end;

procedure PideLasLlamadas;
begin
  SetEnvironmentVariable(SE_PIDEN, '1');
end;

function LlamadasDe(const ABateria, ASalida: string): TArray<TLlamadas>;
begin
  Result := nil;
  for var Texto in ASalida.Split([#10]) do
  begin
    var C := Texto.TrimRight.Split([#9]);
    if (Length(C) <> 5) or (C[0] <> LINEA) then
      Continue;
    var L: TLlamadas;
    L.Bateria := ABateria;
    L.Que := C[1];
    L.Veces := StrToInt(C[2]);
    L.Ms := StrToUInt64(C[3]);
    L.Peor := StrToUInt64(C[4]);
    Result := Result + [L];
  end;
end;

procedure LasQueMasSuman(var ALista: TArray<TLlamadas>);
begin
  TArray.Sort<TLlamadas>(ALista, TComparer<TLlamadas>.Construct(
    function(const A, B: TLlamadas): Integer
    begin
      Result := CompareValue(B.Ms, A.Ms);
      if Result = 0 then
        Result := CompareText(A.Que + A.Bateria, B.Que + B.Bateria);
    end));
end;

function GuardaLasLlamadas(const ATodas: TArray<TLlamadas>): TArray<string>;
begin
  Result := nil;
  if ATodas = nil then
    Exit;
  var Lista := Copy(ATodas);
  LasQueMasSuman(Lista);
  var Lineas := TStringList.Create;
  var PorQue := TDictionary<string, TLlamadas>.Create;
  try
    Lineas.Add(string.Join(#9, ['bateria', 'que', 'veces', 'ms', 'peor_ms']));
    var Total: UInt64 := 0;
    for var L in Lista do
    begin
      Lineas.Add(string.Join(#9, [L.Bateria, L.Que, L.Veces.ToString, L.Ms.ToString, L.Peor.ToString]));
      Suma(PorQue, L.Que, L.Veces, L.Ms, L.Peor);
      Inc(Total, L.Ms);
    end;
    var Fichero := ChangeFileExt(ParamStr(0), '.llamadas.tsv');
    Lineas.SaveToFile(Fichero, TEncoding.UTF8);
    Lista := PorQue.Values.ToArray;
    LasQueMasSuman(Lista);
    Result := [Format('el servidor, sumando lo que tardo en contestar: %.0f s; por bateria y por lo que se le pide, en %s',
      [Total / 1000, ExtractFileName(Fichero)])];
    for var L in Copy(Lista, 0, LAS_QUE_SE_DICEN) do
      Result := Result + [Format('   %7.0f s  %5d veces  %7.2f s de media  %6.1f la peor  %s', [L.Ms / 1000, L.Veces,
        L.Ms / 1000 / L.Veces, L.Peor / 1000, L.Que])];
  finally
    PorQue.Free;
    Lineas.Free;
  end;
end;

initialization
  Mias := TDictionary<string, TLlamadas>.Create;
  Cerrojo := TCriticalSection.Create;

finalization
  Mias.Free;
  Cerrojo.Free;

end.
