unit Bat.DosALaVez138;

{ 1.38 (R6): dos preguntas a la vez al MISMO motor, y ninguna vuelve vacia.

  DelphiLSP no admite dos preguntas de documento a la vez: de dos simultaneas casi la mitad volvian con null y alguna con
  -32603, en ficheros distintos y en el mismo; de una en una, todas bien (medido el 23-dic-2026 en un proyecto de 314
  unidades: 0 de 40 frente a 17 de 40). Dos delphi_references juntas -como las lanza un agente que pide dos cosas en el
  mismo mensaje- dejaban "unverified" llamadas que el motor resuelve, y contestaban LSP-003 en una posicion buena (dos
  informes de campo). Ahora van por turno (Lsp.Client.PideAlMotor). Por HTTP: por stdio llegan de una en una.

    V1 (guarda) dos agentes, 12 definition cada uno a la vez en dos unidades grandes: ninguna null
    V2 (guarda) ...y en la misma unidad (en la 1.37, roja unas veces si y otras no: 1 de 3; en el proyecto real, 17 de 40)
    V3 dos references a la vez: las dos enteras, sin nada sin verificar (ROJO en la 1.37, 3 de 3)

  De tests\python\test_dos_a_la_vez_138.py. }

interface

implementation

uses
  System.Generics.Collections, System.StrUtils, System.SysUtils, System.Math, Bat.Arnes, Bat.Prueba;

const
  TOKEN = 'test-token-dos-a-la-vez';
  RUTINAS = 6000;

type
  TDosALaVez138 = class(TPrueba)
  strict private
    D: string;
    Puerto: Integer;
    Textos: TDictionary<string, TArray<string>>;
    C: array [0 .. 1] of TCliente;
    function Unidad(const N: string; const Usa: string = ''): TArray<string>;
    function Pide(AQuien: TCliente; const U: string; K: Integer): string;
    function DosALaVez(ACuantas: Integer; AHace: TFunc<Integer, Integer, string>): TArray<string>;
    function Refs(N: Integer; const U: string): string;
    function Vacias(const A: TArray<string>): TArray<string>;
  public
    procedure Mide; override;
  end;

function TDosALaVez138.Unidad(const N: string; const Usa: string = ''): TArray<string>;
begin
  var Cuerpo: TArray<string> := [Format('unit %s;', [N]), 'interface',
    'uses Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, Vcl.Controls, Vcl.Forms,',
    '  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.Grids, Data.DB;'] + CadaNumero(0, RUTINAS - 1, function(I: Integer): string
begin
  Result := Format('function %s_%d(A: Integer): Integer;', [N, I]);
end);
  Cuerpo := Cuerpo + ['implementation'] + (if (Usa <> '') then [Usa] else nil);
  for var I := 0 to RUTINAS - 1 do
    Cuerpo := Cuerpo + [Format('function %s_%d(A: Integer): Integer;', [N, I]), 'begin',
      Format('  Result := A + %s_%d(%d);', [N, Max(0, I - 1), I]), 'end;'];
  Result := Cuerpo + ['end.'];
end;

{ La CABECERA de la rutina k en el implementation: ahi hover es null por como es el motor, y delphi_definition no tiene con que
  saber que solo hay que repetir (en una llamada si: reintenta, y la 1.37 pasaba). Lo que contesta. }
function TDosALaVez138.Pide(AQuien: TCliente; const U: string; K: Integer): string;
begin
  var Cabecera := Format('function %s_%d(A: Integer): Integer;', [U, K]);
  var Suyas := Textos[U];
  var Linea := High(Suyas);
  while Suyas[Linea] <> Cabecera do
    Dec(Linea);
  Result := AQuien.Call('delphi_definition', ['path', D + '\' + U + '.pas', 'line', Linea, 'character', Suyas[Linea].IndexOf(U) + 1], 300);
end;

{ Lo que pide cada agente, cada uno en su hilo; las respuestas de los dos, juntas. }
function TDosALaVez138.DosALaVez(ACuantas: Integer; AHace: TFunc<Integer, Integer, string>): TArray<string>;
var
  Res: array [0 .. 1] of TArray<string>;
begin
  Res[0] := nil;
  Res[1] := nil;
  var Hs := EnHilos(2, procedure(N: Integer)
    begin
      var Suyas: TArray<string> := nil;
      for var K := 0 to ACuantas - 1 do
        Suyas := Suyas + [AHace(N, K)];
      TMonitor.Enter(Self);
      Res[N] := Suyas;
      TMonitor.Exit(Self);
    end);
  for var H in Hs do
    H.Start;
  for var H in Hs do
    H.Espera(280);
  Result := Res[0] + Res[1];
end;

function TDosALaVez138.Refs(N: Integer; const U: string): string;
begin
  var Linea := IndexStr(Format('function %s_%d(A: Integer): Integer;', [U, 77]), Textos[U]);
  Result := C[N].Call('delphi_references', ['path', D + '\' + U + '.pas', 'line', Linea, 'character', 12], 300);
end;

{ Las que han vuelto sin sitio. }
function TDosALaVez138.Vacias(const A: TArray<string>): TArray<string>;
begin
  Result := LosQue(A, function(const R: string): Boolean
    begin
      Result := not TJson.De(R)['line0'].Hay;
    end);
end;

procedure TDosALaVez138.Mide;
begin
  D := Jaula + '\P';
  Puerto := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini',
    Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Dos]'#10'Token=%s'#10'Roots=%s'#10,
    [Puerto, TOKEN, Jaula]));
  var Proc := ArrancaHttp(Puerto, nil, '', True);
  for var N := 0 to 1 do
    C[N] := Cliente(Puerto, TOKEN, 300, 'dos');
  Textos := TDictionary<string, TArray<string>>.Create;
  try
    var LasDos: TArray<string> := ['UUno', 'UDos'];
    for var Una in LasDos do
      Textos.Add(Una, Unidad(Una));
    C[0].Call('delphi_create', ['kind', 'project-vcl', 'name', 'PDos', 'dir', D], 120);
    for var Una in LasDos do
      EscribeCrudo(D + '\' + Una + '.pas', string.Join(#13#10, Textos[Una]) + #13#10);
    C[0].Call('delphi_config', ['command', 'add-unit', 'project', D + '\PDos.dproj', 'paths', Lista(['UUno.pas', 'UDos.pas'])], 60);
    // calientes: que lo que se mida sea la coincidencia, no el arranque
    for var Una in LasDos do
      for var V := 1 to 20 do
        if Vacias([Pide(C[0], Una, 50)]) = nil then
          Break;
    var T0 := Segundos;
    var Solas: TArray<string> := nil;
    for var K := 60 to 65 do
      for var Una in LasDos do
        Solas := Solas + [Pide(C[0], Una, K)];
    Check('fixture: de una en una, todas se resuelven', Vacias(Solas) = nil, Copy(Junta(Copy(Vacias(Solas), 0, 3)), 1, 300));
    Writeln(Format('  (una pregunta: %.2f s)', [(Segundos - T0) / Length(Solas)]));
    var Rs := DosALaVez(12, function(N, K: Integer): string
      begin
        Result := Pide(C[N], LasDos[N], 100 + K);
      end);
    Check('V1 24 definition de dos agentes a la vez, cada uno en su unidad: ninguna vuelve vacia', (Length(Rs) = 24) and (Vacias(Rs) = nil),
      Dice([Length(Vacias(Rs)), Copy(Junta(Copy(Vacias(Rs), 0, 3)), 1, 300)]));
    Rs := DosALaVez(12, function(N, K: Integer): string
      begin
        Result := Pide(C[N], 'UUno', 200 + 50 * N + K);
      end);
    Check('V2 ...y los dos en la misma', (Length(Rs) = 24) and (Vacias(Rs) = nil),
      Dice([Length(Vacias(Rs)), Copy(Junta(Copy(Vacias(Rs), 0, 3)), 1, 300)]));
    Rs := DosALaVez(1, function(N, K: Integer): string
      begin
        Result := Refs(N, LasDos[N]);
      end);
    var Sitios: TArray<string> := nil;
    for var R in Rs do
      Sitios := Sitios + [Format('%d sitios, sin verificar %s', [Length(Dentro(Dentro(TJson.De(R)['confirmed'].Lista, 'files'), 'hits')),
        TJson.De(R)['unverified'].Txt])];
    Check('V3 dos references a la vez: las dos, con sus tres sitios y nada sin verificar (ROJO en la 1.37)',
      Iguales(Sitios, ['3 sitios, sin verificar []', '3 sitios, sin verificar []']), Junta(Sitios));
  finally
    Textos.Free;
  end;
end;

initialization
  Apunta('dos_a_la_vez_138', '1.38: dos preguntas a la vez al mismo motor', TDosALaVez138);

end.
