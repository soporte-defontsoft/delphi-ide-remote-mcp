unit Bat.Atomos;

{ Los atomos que el RTL de Delphi deja en la tabla GLOBAL de la sesion: con 16384 llena no nacia un proceso mas (18-oct-2026). Quien
  muere sin finalizar deja los suyos. Limpiarlos lo hace Lsp.AtomosRtl, el del servidor; aqui se miran. }

interface

uses
  System.Generics.Collections, System.SyncObjs, Bat.Prueba;

type
  TAtomoRtl = record
    Nombre: string;
    Vivo: Boolean; // su hilo o su proceso existen y no han terminado (un id reutilizado cuenta como vivo)
  end;

function AtomosRtl: TArray<TAtomoRtl>;
{ Los nombres de los que hay ahora: la foto de ANTES. }
function NombresDeAtomos: TArray<string>;
{ Los de procesos muertos que NO estaban en esa foto: lo que dejo lo que corrio entre medias. Por nombres nuevos y no por la cuenta:
  un atomo viejo cuyo id reutilizado era de un hilo vivo pasa a 'muerto' en cuanto ese hilo acaba. }
function AtomosDejados(const AAntes: TArray<string>): TArray<string>;
{ Si es de ese proceso, de ese hilo principal: por su nombre exacto (Delphi<pid>, FIREMONKEY<pid>_) o por el hilo del final. }
function EsAtomoDe(const ANombre: string; APid, ATid: Integer): Boolean;
function AtomosDe(APid, ATid: Integer): TArray<string>;
{ El hilo principal de un proceso vivo (el primero de los suyos en la foto de Windows); 0 si no esta. }
function HiloPrincipal(APid: Integer): Integer;

type
  { QUIEN deja cada atomo mientras corre una suite: lo suyo (lo que desciende de ARaiz) o un programa de FUERA. La tabla es de toda la
    sesion de Windows, y la puerta de la 1.37 salio roja dos veces con 0 fallos por programas VCL de otros. Se mira en VIVO: el atomo,
    su proceso y de quien desciende. Lo que habia al empezar y no es de ARaiz es de fuera; uno nuevo, de quien sea su padre. En la DUDA
    es de la suite: solo se perdona lo que se vio. }
  TVigiaDeAjenos = class
  strict private
    FRaiz: Integer;
    FAjeno: TDictionary<Integer, Boolean>;
    FPadres: TDictionary<Integer, Integer>;   // los de la mirada anterior
    FDeFuera: TDictionary<string, string>;    // atomo -> el exe de fuera que lo tenia
    FCerrojo: TCriticalSection;
    FFin: Boolean;
    FHilo: IHilo;
    procedure Mira(APrimera: Boolean);
  public
    constructor Create(ARaiz: Integer);
    destructor Destroy; override;
    { Los de esos que no se vio que fueran de fuera. }
    function SoloNuestros(const AAtomos: TArray<string>): TArray<string>;
    { El exe de fuera que tenia ese atomo; '' si no es de fuera. }
    function DeFuera(const AAtomo: string): string;
    function LosDeFuera: string;
    procedure Para;
  end;

implementation

uses
  Winapi.Windows, Winapi.TlHelp32, System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes;

const
  FORMA = '^(?:(ControlOfs|WndProcPtr)[0-9A-F]+?([0-9A-F]{8})|(FIREMONKEY)([0-9A-F]{8})_([0-9A-F]{8})|(Delphi)([0-9A-F]{8}))$';

{ Existe Y no ha terminado: un muerto EXISTE mientras alguien tenga un handle, y su id no se reutiliza mientras exista. }
function Acabado(AHandle: THandle; AEsHilo: Boolean): Boolean;
var
  Codigo: DWORD;
begin
  if AHandle = 0 then
    Exit(True);
  try
    if AEsHilo then
      Result := GetExitCodeThread(AHandle, Codigo) and (Codigo <> STILL_ACTIVE)
    else
      Result := GetExitCodeProcess(AHandle, Codigo) and (Codigo <> STILL_ACTIVE);
  finally
    CloseHandle(AHandle);
  end;
end;

function AtomosRtl: TArray<TAtomoRtl>;
var
  Nombre: array [0 .. 511] of Char;
  A: TAtomoRtl;
begin
  Result := nil;
  for var I := $C000 to $FFFF do
  begin
    if GlobalGetAtomName(I, Nombre, Length(Nombre)) = 0 then
      Continue;
    var M := TRegEx.Match(string(Nombre), FORMA);
    if not M.Success then
      Continue;
    A.Nombre := Nombre;
    if M.Groups[1].Value <> '' then
      A.Vivo := not Acabado(OpenThread($0800, False, StrToInt('$' + M.Groups[2].Value)), True)
    else if M.Groups[3].Value <> '' then
      A.Vivo := not Acabado(OpenProcess($1000, False, StrToInt('$' + M.Groups[4].Value)), False)
    else
      A.Vivo := not Acabado(OpenProcess($1000, False, StrToInt('$' + M.Groups[7].Value)), False);
    Result := Result + [A];
  end;
end;

function NombresDeAtomos: TArray<string>;
begin
  Result := nil;
  for var A in AtomosRtl do
    Result := Result + [A.Nombre];
end;

function AtomosDejados(const AAntes: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var A in AtomosRtl do
    if not A.Vivo and not MatchStr(A.Nombre, AAntes) then
      Result := Result + [A.Nombre];
end;

function EsAtomoDe(const ANombre: string; APid, ATid: Integer): Boolean;
begin
  var M := TRegEx.Match(ANombre, FORMA);
  Result := M.Success and ((ANombre = Format('Delphi%.8X', [APid])) or ANombre.StartsWith(Format('FIREMONKEY%.8X_', [APid])) or
    ((M.Groups[1].Value <> '') and (ATid <> 0) and (M.Groups[2].Value = Format('%.8X', [ATid]))));
end;

function AtomosDe(APid, ATid: Integer): TArray<string>;
begin
  Result := LosQue(NombresDeAtomos,
    function(const N: string): Boolean
    begin
      Result := EsAtomoDe(N, APid, ATid);
    end);
end;

function GetProcessIdOfThread(AHilo: THandle): DWORD; stdcall; external kernel32;

{ El proceso que tiene ese atomo: el de su nombre, o el de su hilo; 0 si ya no hay. }
function DuenoDelAtomo(const ANombre: string): Integer;
begin
  Result := 0;
  var M := TRegEx.Match(ANombre, FORMA);
  if not M.Success then
    Exit;
  if M.Groups[1].Value = '' then
    Exit(StrToInt('$' + (if M.Groups[3].Value <> '' then M.Groups[4].Value else M.Groups[7].Value)));
  var H := OpenThread($0800, False, StrToInt('$' + M.Groups[2].Value));
  if H = 0 then
    Exit;
  Result := GetProcessIdOfThread(H);
  CloseHandle(H);
end;

constructor TVigiaDeAjenos.Create(ARaiz: Integer);
begin
  inherited Create;
  FRaiz := ARaiz;
  FAjeno := TDictionary<Integer, Boolean>.Create;
  FPadres := TDictionary<Integer, Integer>.Create;
  FDeFuera := TDictionary<string, string>.Create;
  FCerrojo := TCriticalSection.Create;
  Mira(True);
  FHilo := EnHilo(
    procedure
    begin
      while not FFin do
      begin
        Sleep(300);
        Mira(False);
      end;
    end);
  FHilo.Start;
end;

destructor TVigiaDeAjenos.Destroy;
begin
  Para;
  FAjeno.Free;
  FPadres.Free;
  FDeFuera.Free;
  FCerrojo.Free;
  inherited;
end;

procedure TVigiaDeAjenos.Para;
begin
  FFin := True;
  if FHilo <> nil then
    FHilo.Espera(5);
end;

procedure TVigiaDeAjenos.Mira(APrimera: Boolean);
var
  P: TProcessEntry32;
  Padres: TDictionary<Integer, Integer>;
  Nombres_: TDictionary<Integer, string>;

  { La cadena hasta la raiz, en la misma foto y sin dar vueltas (un padre puede ser ya otro). }
  function Desciende(APid: Integer): Boolean;
  begin
    var Vistos: TArray<Integer> := nil;
    var Padre := Padres[APid];
    while Padres.ContainsKey(Padre) and (TArray.IndexOf<Integer>(Vistos, Padre) < 0) do
    begin
      if Padre = FRaiz then
        Exit(True);
      Vistos := Vistos + [Padre];
      Padre := Padres[Padre];
    end;
    Result := False;
  end;

  { Uno nuevo: de quien sea su padre, por lo ULTIMO que se supo de el, aunque haya muerto; sin saberlo, nuestro. }
  function EsAjeno(APid: Integer): Boolean;
  begin
    if APid = FRaiz then
      Exit(False);
    if APrimera then
      Exit(not Desciende(APid));
    var Padre := Padres[APid];
    if (Padre <> APid) and (Padre <> FRaiz) and Padres.ContainsKey(Padre) and not FPadres.ContainsKey(Padre) and not Desciende(APid) then
      Exit(EsAjeno(Padre)); // los padres antes que los hijos: en una mirada pueden haber nacido los dos
    Result := (Padre <> FRaiz) and FAjeno.ContainsKey(Padre) and FAjeno[Padre];
  end;

begin
  Padres := TDictionary<Integer, Integer>.Create;
  Nombres_ := TDictionary<Integer, string>.Create;
  FCerrojo.Enter;
  try
    var Foto := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if Foto = INVALID_HANDLE_VALUE then
      Exit; // una mirada perdida solo hace que se perdone menos
    P.dwSize := SizeOf(P);
    var Sigue := Process32First(Foto, P);
    while Sigue do
    begin
      Padres.AddOrSetValue(P.th32ProcessID, P.th32ParentProcessID);
      Nombres_.AddOrSetValue(P.th32ProcessID, P.szExeFile);
      Sigue := Process32Next(Foto, P);
    end;
    CloseHandle(Foto);
    for var Pid in Padres.Keys do
      if not FPadres.ContainsKey(Pid) then
        FAjeno.AddOrSetValue(Pid, EsAjeno(Pid));
    for var A in AtomosRtl do
    begin
      if not A.Vivo then
        Continue;
      var Dueno := DuenoDelAtomo(A.Nombre);
      if (Dueno = 0) or not Padres.ContainsKey(Dueno) then
        Continue;
      if FAjeno.ContainsKey(Dueno) and FAjeno[Dueno] then
        FDeFuera.AddOrSetValue(A.Nombre, Nombres_[Dueno])
      else
        FDeFuera.Remove(A.Nombre);
    end;
    FPadres.Free;
    FPadres := Padres;
    Padres := nil;
  finally
    FCerrojo.Leave;
    Padres.Free;
    Nombres_.Free;
  end;
end;

function TVigiaDeAjenos.DeFuera(const AAtomo: string): string;
begin
  FCerrojo.Enter;
  try
    if not FDeFuera.TryGetValue(AAtomo, Result) then
      Result := '';
  finally
    FCerrojo.Leave;
  end;
end;

function TVigiaDeAjenos.SoloNuestros(const AAtomos: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var A in AAtomos do
    if DeFuera(A) = '' then
      Result := Result + [A];
end;

function TVigiaDeAjenos.LosDeFuera: string;
begin
  Result := '';
  FCerrojo.Enter;
  try
    for var Par in FDeFuera do
      Result := Result + Par.Key + '=' + Par.Value + ' ';
  finally
    FCerrojo.Leave;
  end;
end;

function HiloPrincipal(APid: Integer): Integer;
var
  T: TThreadEntry32;
begin
  Result := 0;
  var Foto := CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0);
  if Foto = INVALID_HANDLE_VALUE then
    Exit;
  try
    T.dwSize := SizeOf(T);
    var Sigue := Thread32First(Foto, T);
    while Sigue and (Result = 0) do
    begin
      if Integer(T.th32OwnerProcessID) = APid then
        Result := T.th32ThreadID;
      Sigue := Thread32Next(Foto, T);
    end;
  finally
    CloseHandle(Foto);
  end;
end;

end.
