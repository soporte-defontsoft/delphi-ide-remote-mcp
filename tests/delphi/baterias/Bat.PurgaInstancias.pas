unit Bat.PurgaInstancias;

{ E2E battery: the startup purge empties the temporaries (the server's house
  and the delphi_test containers of the house) only when this is the ONLY live
  instance of the exe. (The temp folder of every root was purged too until
  1.23, V31: nothing of the server lives in a root, and test_purga_temporales
  measures that the startup leaves them alone.)

  Pending point 2 of 1.11.0: the purge ran in the FIRST instance (a mutex keyed
  by the exe's folder). A stdio instance started while the service ran was not
  first, so it did not purge - right. But when the SERVICE restarted, its new
  process took the free mutex, became "first" and emptied __delphi-temp, the
  temp folder of every root and the containers of the house: also what the
  stdio instance had in flight (a test's copy, a commit's message file).

  This battery reproduces it with a copy of the exe: instance A (the service)
  and instance B (stdio, same exe); something "in flight" of B is planted in
  the house; A is killed and restarted with B alive. What
  B had must survive. The control: with B gone, a lone start DOES purge - so the
  first check cannot pass because the purge simply does nothing.

  De tests\python\test_purga_instancias.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

const
  TOKEN = 'purga-token-123';

type
  TPurgaInstancias = class(TPrueba)
  strict private
    Casa: string;
    VivoCasa: string;
    procedure Planta;
  public
    procedure Mide; override;
  end;

procedure TPurgaInstancias.Planta;
begin
  CreaCarpeta(Casa);
  EscribeDos(VivoCasa, 'en vuelo');
end;

procedure TPurgaInstancias.Mide;
begin
  var Port := PuertoLibre;
  var SRV_ := Base + '\srv';
  EscribeDos(SRV_ + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10, [Port]) +
    Format('[Workspace.Purga]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  Casa := SRV_ + '\' + TEMPORALES;
  VivoCasa := Casa + '\vivo-de-la-stdio.txt';
  var A: TServidorHttp := nil;
  try
    // el servicio
    A := ArrancaHttp(Port);
    // otra instancia del MISMO exe
    Arranca(['DELPHI_MCP_ROOTS=']);
    Check('fixture: la instancia stdio del mismo exe contesta', Srv.Entera('ping') <> '');
    Planta;
    // el servicio se reinicia con la stdio viva
    Para(A);
    A := ArrancaHttp(Port);
    Check('P1 el servicio que rearranca con otra instancia VIVA del mismo exe no vacia la casa', Existe(VivoCasa), VivoCasa);
    // control: sin la stdio, un arranque a solas SI purga
    Cierra(Srv);
    Para(A);
    A := ArrancaHttp(Port);
    Check('P3 control: a solas, el arranque SI vacia la casa (P1 no pasa porque la purga no haga nada)', not Existe(VivoCasa),
      VivoCasa);
  finally
    Recoge;
  end;
end;

initialization
  Apunta('purga_instancias', 'startup purge vs a live instance battery', TPurgaInstancias);

end.
