unit Bat.CapturasEnEspera1182;

{ 2ab-R3 de la 1.18.2 (revisor del 2ab, medido): con inline=false por HTTP una
  captura NUESTRA se quedaba en nuestra casa hasta que alguien la descargaba o
  hasta la purga del arranque: una credencial (tambien de solo lectura) podia
  llenar el disco del servidor capturando sin descargar nunca. Ahora, al dejar
  una esperando su enlace, las de esa carpeta de mas de una hora y las que pasan
  de las 50 mas nuevas se borran (PurgaCapturasEnEspera, por el borrado de las
  capturas, ConsumeAgentCapture).

  Se siembran en la casa del agente 3 capturas de hace dos horas y 55 recientes;
  un preview inline=false por HTTP deja la suya esperando.

    Q1 las de hace dos horas se van (ROJO en produccion: siguen)
    Q2 quedan 50 en total, la nueva incluida (ROJO en produccion: 59)
    Q3 control: la nueva se descarga por su enlace (sigue esperando)

  Y por WORKSPACE, no por agente (J5 del revisor de cierre, medido: el agente es
  el nombre que elige el cliente, y uno que cambiaba de nombre dejaba una carpeta
  sin purgar en cada sesion). Se siembran ademas en la casa de 'bob' (el mismo
  workspace) 2 de hace dos horas y 10 recientes, mas viejas que las de ana:
    Q4 las de hace dos horas de bob se van (ROJO en produccion)
    Q5 el tope es del workspace: las 10 de bob, las mas viejas, se van y quedan
       50 entre los dos (ROJO en produccion: 60)

  De tests\python\test_capturas_en_espera_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba;

const
  FORM = 'object FormPrueba: TFormPrueba'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Prueba'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 400'#13#10'end'#13#10;
  TOKEN = 'espera1182-op-0123456789';

type
  TCapturasEnEspera1182 = class(TPrueba)
  strict private
    function J(const T: string): TJson;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCapturasEnEspera1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TCapturasEnEspera1182.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TCapturasEnEspera1182.Mide;
var
  I: Integer;
  P: string;
begin
  var SRV_ := Base + '\srv';
  var Raiz := Base + '\op';
  CreaCarpeta(Raiz);
  var Prueba := Raiz + '\Prueba.dfm';
  Escribe(Prueba, FORM, Ansi);
  var Puerto := PuertoLibre;
  EscribeDos(SRV_ + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'Roots=%s'#10, [Puerto, TOKEN, Raiz]));
  ArrancaHttp(Puerto, nil, '', True);
  // la siembra DESPUES del arranque: la purga del arranque barre la casa (la primera version sembraba antes y media esa purga,
  // no la de la espera)
  var Casa := CasaDeCapturas(SRV_, 'ana', 'Op') + '\designer';
  CreaCarpeta(Casa);
  var PNG := #$0089'PNG'#13#10#26#10;
  var Viejas: TArray<string> := nil;
  for I := 0 to 2 do
  begin
    P := Casa + '\' + Format('vieja%d.png', [I]);
    EscribeCrudo(P, PNG);
    Envejece(P, 2 * 3600);
    Viejas := Viejas + [P];
  end;
  for I := 0 to 54 do
  begin
    P := Casa + '\' + Format('reciente%.2d.png', [I]);
    EscribeCrudo(P, PNG);
    // de hace diez minutos a ahora, en orden
    Envejece(P, 600 - I);
  end;
  var CasaBOB := CasaDeCapturas(SRV_, 'bob', 'Op') + '\designer';
  CreaCarpeta(CasaBOB);
  var ViejasBob: TArray<string> := nil;
  for I := 0 to 1 do
  begin
    P := CasaBOB + '\' + Format('vieja%d.png', [I]);
    EscribeCrudo(P, PNG);
    Envejece(P, 2 * 3600);
    ViejasBob := ViejasBob + [P];
  end;
  for I := 0 to 9 do
  begin
    P := CasaBOB + '\' + Format('reciente%.2d.png', [I]);
    EscribeCrudo(P, PNG);
    // hace veinte minutos: mas viejas que las de ana
    Envejece(P, 1200 - I);
  end;
  var Op: TCliente := Cliente(Puerto, TOKEN, 180, 'ana');
  var R := Op.Call('delphi_designer', ['command', 'preview', 'path', Prueba, 'inline', False], 180);
  var JLeido := J(R);
  var Quedan := Ficheros(Casa, '*.png');
  Check('Q1 las capturas en espera de hace dos horas se van', not Alguno(Viejas, function(const V: string): Boolean
begin
  Result := Existe(V);
end), Junta(Cada(LosQue(Viejas, function(const V: string): Boolean
begin
  Result := Existe(V);
end), function(V: string): string
begin
  Result := ExtractFileName(V);
end)));
  Check('Q2 quedan 50 en total, la nueva incluida', Length(Quedan) = 50, IntToStr(Length(Quedan)));
  Check('Q4 las de hace dos horas en la carpeta de OTRO agente del workspace (bob) se van',
    not Alguno(ViejasBob, function(const V: string): Boolean
begin
  Result := Existe(V);
end), Junta(Cada(LosQue(ViejasBob, function(const V: string): Boolean
begin
  Result := Existe(V);
end), function(V: string): string
begin
  Result := ExtractFileName(V);
end)));
  var DeBob := Ficheros(CasaBOB, '*.png');
  Check('Q5 el tope es del workspace: las de bob, las mas viejas, se van; 50 entre los dos', (DeBob = nil) and
    (Length(Quedan) + Length(DeBob) = 50), Dice([Length(Quedan), Length(DeBob)]));
  var Dl := JLeido['download'];
  var Bajada := PideSuelto(Format('http://127.0.0.1:%d%s', [Puerto, Dl.Txt]), TOKEN);
  Check('Q3 control: la nueva sigue esperando y se baja por su enlace (200, un PNG)', Dl.Algo and (Bajada.Codigo = 200) and
    Bajada.Cuerpo.StartsWith(PNG), Dice([Copy(R, 1, 300), Bajada.Codigo]));
  // (revisor de baterias, 18-oct-2026) la EDAD sola, lejos del tope: con 70 en el workspace el tope de 50 se lleva primero las
  // mas viejas, y Q1/Q4 seguian verdes sin la regla de la edad. Ahora 3 viejas y 5 recientes, y nada mas
  for P in Ficheros(Casa, '*.png') + Ficheros(CasaBOB, '*.png') do
    Borra(P);
  var Viejas2: TArray<string> := nil;
  var Recientes2: TArray<string> := nil;
  for I := 0 to 2 do
  begin
    P := Casa + '\' + Format('vieja2_%d.png', [I]);
    EscribeCrudo(P, PNG);
    Envejece(P, 2 * 3600);
    Viejas2 := Viejas2 + [P];
  end;
  for I := 0 to 4 do
  begin
    P := Casa + '\' + Format('reciente2_%d.png', [I]);
    EscribeCrudo(P, PNG);
    Recientes2 := Recientes2 + [P];
  end;
  var R2 := Op.Call('delphi_designer', ['command', 'preview', 'path', Prueba, 'inline', False], 180);
  Check('Q6 la EDAD sola, lejos del tope: las de hace dos horas se van y las recientes se quedan', not Fallo(R2) and
    not Alguno(Viejas2, function(const V: string): Boolean
begin
  Result := Existe(V);
end) and Todos(Recientes2, function(const P: string): Boolean
begin
  Result := Existe(P);
end), Dice([Copy(R2, 1, 200), Junta(Cada(LosQue(Viejas2, function(const V: string): Boolean
begin
  Result := Existe(V);
end), function(V: string): string
begin
  Result := ExtractFileName(V);
end)), Junta(Cada(LosQue(Recientes2, function(const P: string): Boolean
begin
  Result := not Existe(P);
end), function(P: string): string
begin
  Result := ExtractFileName(P);
end))]));
end;

initialization
  Apunta('capturas_en_espera_1182', 'capturas en espera por enlace 1182 (2ab-R3)', TCapturasEnEspera1182);

end.
