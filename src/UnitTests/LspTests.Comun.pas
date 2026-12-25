unit LspTests.Comun;

{ Lo comun de la suite. Un test que en ESTA maquina no puede medir lo suyo (sin la
  ayuda instalada, sin forma 8.3...) lo DICE en una linea NOTA y
  pasa: un Assert.Pass a secas contaba como pasado y no se veia, y la suite salia
  "todos pasados" sin haber medido esos. test_engine_dunitx reimprime las NOTA, y
  run_all las lista entre lo que no se midio (revisor de baterias de la 1.27). }

interface

uses
  System.SysUtils; // TProc

procedure NoSeMide(const AMotivo: string);

{ AHilos hilos hacen AQue A LA VEZ: cada uno avisa de que esta en la salida y
  espera la senal; cuando estan todos -lo dicen ellos, no una espera- salen
  juntos. Devuelve lo que lanzaron, clase y mensaje, uno por linea ('' =
  ninguno). Estaba a mano en FabricarALaVezNoChoca (LspTests.Motor), con 30 ms
  de "todos en la salida"; el segundo que lo necesito fue CrearCarpeta
  (LspTests.ReclamaArbol, 25-dic-2026). }
function ErroresDeHacerloALaVez(AHilos: Integer; const AQue: TProc): string;

implementation

uses
  System.Classes,
  System.SyncObjs,
  DUnitX.TestFramework;

procedure NoSeMide(const AMotivo: string);
begin
  // en su linea: el registrador de consola de DUnitX escribe sus puntos sin salto
  WriteLn;
  WriteLn('NOTA no se mide: ' + AMotivo);
  Assert.Pass(AMotivo);
end;

function ErroresDeHacerloALaVez(AHilos: Integer; const AQue: TProc): string;
var
  Salida: TEvent;
  Listos: TCountdownEvent;
  Cerrojo: TCriticalSection;
  Errores: TStringList;
  Hilos: TArray<TThread>;
  I: Integer;
begin
  Errores := TStringList.Create;
  Cerrojo := TCriticalSection.Create;
  Salida := TEvent.Create(nil, True, False, '');
  Listos := TCountdownEvent.Create(AHilos);
  try
    SetLength(Hilos, AHilos);
    for I := 0 to AHilos - 1 do
    begin
      Hilos[I] := TThread.CreateAnonymousThread(
        procedure
        begin
          Listos.Signal;
          Salida.WaitFor;
          try
            AQue();
          except
            on E: Exception do
            begin
              Cerrojo.Enter;
              try
                Errores.Add(E.ClassName + ': ' + E.Message);
              finally
                Cerrojo.Leave;
              end;
            end;
          end;
        end);
      Hilos[I].FreeOnTerminate := False;
      Hilos[I].Start;
    end;
    Listos.WaitFor; // todos en la salida
    Salida.SetEvent;
    for I := 0 to AHilos - 1 do
    begin
      Hilos[I].WaitFor;
      Hilos[I].Free;
    end;
    Result := Errores.Text.Trim;
  finally
    Listos.Free;
    Salida.Free;
    Cerrojo.Free;
    Errores.Free;
  end;
end;

end.
