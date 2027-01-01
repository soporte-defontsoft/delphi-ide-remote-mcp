unit Bat.Escritorio;

{ Lo que un renderizador deja ver en el escritorio del servidor, que ninguna bateria miraba (produccion es un servicio sin
  escritorio y las baterias leen respuestas): cada 100 ms, las ventanas VISIBLES de los DelphiFormRender* que son de aplicacion
  (WS_EX_APPWINDOW: salen en la barra), sus cuadros de dialogo (un MessageBox modal que ademas los deja colgados hasta el plazo) y
  si uno tiene el primer plano (roba el foco). Medido el 18/19-oct-2026 en el escritorio de David durante el corpus: siete
  "Delphiformrenderfmx" en la barra, cuadros de FireDAC y el foco perdido; solo lo vio una persona delante del monitor. }

interface

uses
  Winapi.Windows, System.Classes, System.Generics.Collections;

type
  TVigilante = class
  strict private
    FHilo: TThread;
    FVentanas, FCuadros, FFoco, FMuestras: Integer;
    FQuienes: TDictionary<HWND, string>;
    procedure Vigila;
    procedure Apunta(AVentana: HWND; APid, AHilo: DWORD; const AClase: string);
  private
    procedure Mira(AVentana: HWND);
  public
    constructor Create; // vigila desde ya
    destructor Destroy; override;
    procedure Para;
    { Las cuentas y, de cada ventana vista, quien era. }
    function Resumen: string;
    property Ventanas: Integer read FVentanas;
    property Cuadros: Integer read FCuadros;
    property Foco: Integer read FFoco;
    { Cuantas veces ha mirado: con cero no hay vigilancia, y lo demas no dice nada. }
    property Muestras: Integer read FMuestras;
  end;

implementation

uses
  System.SysUtils;

const
  PROCESS_QUERY_LIMITED_INFORMATION = $1000; // Winapi.Windows no la trae

function QueryFullProcessImageName(hProcess: THandle; dwFlags: DWORD; lpExeName: PChar; var lpdwSize: DWORD): BOOL; stdcall;
  external kernel32 name 'QueryFullProcessImageNameW';

{ El exe se pregunta CADA vez, nunca por una cache por pid: Windows los reutiliza, y el nombre de un renderizador muerto se le
  colgaba al proceso que heredaba su numero (31-oct-2026: un FMX ajeno conto 1087 muestras). }
function ExeDe(APid: DWORD): string;
var
  Texto: array[0..1023] of Char;
  N: DWORD;
begin
  Result := '';
  var H := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, APid);
  if H = 0 then
    Exit;
  N := Length(Texto);
  if QueryFullProcessImageName(H, 0, Texto, N) then
    Result := ExtractFileName(string(Texto));
  CloseHandle(H);
end;

function EsDeRender(APid: DWORD): Boolean;
begin
  Result := ExeDe(APid).StartsWith('DelphiFormRender', True);
end;

function CadaVentana(AVentana: HWND; AVigilante: LPARAM): BOOL; stdcall;
begin
  TVigilante(AVigilante).Mira(AVentana);
  Result := True;
end;

constructor TVigilante.Create;
begin
  inherited Create;
  FQuienes := TDictionary<HWND, string>.Create;
  FHilo := TThread.CreateAnonymousThread(Vigila);
  FHilo.FreeOnTerminate := False;
  FHilo.Start;
end;

destructor TVigilante.Destroy;
begin
  Para;
  FHilo.Free;
  FQuienes.Free;
  inherited;
end;

procedure TVigilante.Para;
begin
  FHilo.Terminate;
  FHilo.WaitFor;
end;

procedure TVigilante.Vigila;
var
  Pid: DWORD;
begin
  while not TThread.CheckTerminated do
  begin
    EnumWindows(@CadaVentana, LPARAM(Self));
    var Delante := GetForegroundWindow;
    if Delante <> 0 then
    begin
      var Hilo := GetWindowThreadProcessId(Delante, Pid);
      if EsDeRender(Pid) then
      begin
        Inc(FFoco);
        Apunta(Delante, Pid, Hilo, 'con el foco');
      end;
    end;
    Inc(FMuestras);
    Sleep(100);
  end;
end;

procedure TVigilante.Mira(AVentana: HWND);
var
  Pid: DWORD;
  Clase: array[0..63] of Char;
begin
  if not IsWindowVisible(AVentana) then
    Exit;
  var Hilo := GetWindowThreadProcessId(AVentana, Pid);
  if not EsDeRender(Pid) then
    Exit;
  GetClassName(AVentana, Clase, Length(Clase));
  if string(Clase) = '#32770' then
    Inc(FCuadros)
  else if GetWindowLong(AVentana, GWL_EXSTYLE) and WS_EX_APPWINDOW <> 0 then
    Inc(FVentanas)
  else
    Exit;
  Apunta(AVentana, Pid, Hilo, Clase);
end;

procedure TVigilante.Apunta(AVentana: HWND; APid, AHilo: DWORD; const AClase: string);
var
  Titulo: array[0..127] of Char;
begin
  if FQuienes.ContainsKey(AVentana) then
    Exit;
  Titulo[0] := #0;
  GetWindowText(AVentana, Titulo, Length(Titulo));
  FQuienes.Add(AVentana, Format('muestra %d: %s (pid %d, hilo %d), clase %s, titulo "%s", estilo %.8x', [FMuestras, ExeDe(APid), APid,
    AHilo, AClase, string(Titulo), GetWindowLong(AVentana, GWL_EXSTYLE)]));
end;

function TVigilante.Resumen: string;
begin
  Result := Format('ventanas de aplicacion visibles %d, cuadros %d, muestras con el foco %d (de %d) %s', [FVentanas, FCuadros, FFoco,
    FMuestras, string.Join(' || ', Copy(FQuienes.Values.ToArray, 0, 6))]);
end;

end.
