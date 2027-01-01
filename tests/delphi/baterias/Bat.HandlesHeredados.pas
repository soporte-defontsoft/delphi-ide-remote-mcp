unit Bat.HandlesHeredados;

{ Contrato E2E: el motor no recibe los sockets HTTP del servidor.
  La copia publicada 1.11.2 hereda el listener y una conexion aceptada.
  La bateria inspecciona una fixture propia mientras esta viva; despues la
  cierra. La liberacion final del puerto es una guarda de limpieza.

  De tests\python\test_handles_heredados.py. }

interface

implementation

uses
  Bat.Handles, Bat.Maquina, System.SysUtils, Winapi.Windows, Bat.Arnes, Bat.Prueba;

type
  THandlesHeredados = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure THandlesHeredados.Mide;
begin
  var Port := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Server]'#10'BindIP=127.0.0.1'#10'Port=%d'#10'[Workspace.Probe]'#10 +
    'Token=probe-handles-local'#10'Roots=%s'#10, [Port, Jaula]));
  Writeln('PORT_BEFORE ', Port, ' ', EstadoDelPuerto(Port));
  var P := ArrancaHttp(Port);
  var C: TCliente := Cliente(Port, 'probe-handles-local', 120, 'codex-handles-probe');
  Exige(C.Inicio <> '', 'el servidor no saluda');
  var D := Jaula + '\Probe';
  C.Call('delphi_create', ['kind', 'project-vcl', 'name', 'Probe', 'dir', D]);
  C.Call('delphi_symbols', ['path', D + '\UMain.pas']);
  var Engines := HijosDe(P.Pid, 'DelphiLSP.exe');
  Exige(Engines <> nil, 'no ha arrancado ningun motor');
  Check('H1 fixture: la tabla identifica el listener heredable del servidor', HeredaElPuerto(P.Pid, Port), IntToStr(Port));
  for var Pid in Engines do
    Check(Format('H2 motor %d: no recibe el listener ni las conexiones HTTP', [Pid]), not HeredaElPuerto(Pid, Port), IntToStr(Port));
  Para(P);
  var State := '';
  for var I := 1 to 30 do
  begin
    State := EstadoDelPuerto(Port);
    if State = 'FREE' then
      Break;
    Sleep(100);
  end;
  Check('H3 guarda: tras cerrar la fixture el puerto queda libre', State = 'FREE', State);
end;

initialization
  Apunta('handles_heredados', 'herencia de handles LSP', THandlesHeredados);

end.
