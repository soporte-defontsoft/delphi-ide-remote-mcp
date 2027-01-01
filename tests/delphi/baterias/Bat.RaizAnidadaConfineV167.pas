unit Bat.RaizAnidadaConfineV167;

{ V167 (1.23.1): confinement uses the MOST SPECIFIC root, not the first one
  declared.

  With nested roots (D:\W and D:\W\agents) and AgentConfinement=1, the agent's
  segment - and so whether a write is confined - was taken from the FIRST root
  that contained the path, so it depended on the ORDER the roots were declared:
  writing <W>\agents\alice\x as alice was CREATED with the roots in one order
  and GUARD-015 in the other. PathDenied and ConfinamientoPorLaRutaReal now pick
  the longest matching root, like RaizQueContiene (the "which root contains this"
  namer). The outcome is the same in both orders.

    N1 roots [W, W\agents]: alice writes W\agents\alice\x -> CREATED (her folder
       under the most specific root). RED against 06f59ce in THIS order (GUARD-015)
    N2 roots [W\agents, W]: the same write -> CREATED (unchanged, already worked)
    N3 (both orders) alice writes W\agents\bob\x -> GUARD-015 (bob's folder)

  De tests\python\test_raiz_anidada_confine_v167.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-workspace';

type
  TRaizAnidadaConfineV167 = class(TPrueba)
  strict private
    procedure Lanza(out ASale1: string; out ASale2: string; const Orden: TArray<string>; const Etiqueta_: string);
  public
    procedure Mide; override;
  end;

procedure TRaizAnidadaConfineV167.Lanza(out ASale1: string; out ASale2: string; const Orden: TArray<string>; const Etiqueta_: string);
begin
  var LaBase := OtraCarpeta('raiz_anidada_v167\' + Etiqueta_);
  var W := LaBase + '\W';
  var AG := W + '\agents';
  for var D in [W + '\alice', AG + '\alice', AG + '\bob'] do
    CreaCarpeta(D);
  var Raices := string.Join(';', Cada(Orden, function(R: string): string
begin
  Result := IfThen((R = 'W'), W, AG);
end));
  var Port := PuertoLibre;
  EscribeDos(LaBase + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10'AgentConfinement=1'#10,
    [TOKEN, Raices]));
  ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + Raices, 'DELPHI_MCP_BIND_IP=127.0.0.1'], CopiaExe(LaBase, []));
  var A: TCliente := Cliente(Port, TOKEN, 120, 'alice');
  var Prop := A.Call('delphi_textedit', ['path', AG + '\alice\x.txt', 'create', True, 'content', 'x']);
  var Ajeno := A.Call('delphi_textedit', ['path', AG + '\bob\x.txt', 'create', True, 'content', 'x']);
  ASale1 := Prop;
  ASale2 := Ajeno;
  Exit;
end;

procedure TRaizAnidadaConfineV167.Mide;
begin
  // N1: W primero (el orden que fallaba en 06f59ce)
  var Prop1: string;
  var Ajeno1: string;
  Lanza(Prop1, Ajeno1, ['W', 'W\agents'], 'Wfirst');
  Check('N1 raices [W, W\agents]: alice escribe en W\agents\alice (su carpeta bajo la raiz mas especifica) -> CREADO',
    Abre(Prop1, SK_TEXT_CREADO_ENCODING_FINALES_FMT), Copy(Prop1, 1, 200));
  // N2: W\agents primero (ya funcionaba)
  var Prop2: string;
  var Ajeno2: string;
  Lanza(Prop2, Ajeno2, ['W\agents', 'W'], 'AGfirst');
  Check('N2 raices [W\agents, W]: la misma escritura -> CREADO (mismo resultado, sin depender del orden)',
    Abre(Prop2, SK_TEXT_CREADO_ENCODING_FINALES_FMT), Copy(Prop2, 1, 200));
  // N3: el confinamiento sigue negando la carpeta de otro agente, en los dos ordenes
  Check('N3 en los dos ordenes, escribir en W\agents\bob se niega (confinamiento)', Es(Ajeno1, SR_AGENT_CONFINED_FMT) and
    Es(Ajeno2, SR_AGENT_CONFINED_FMT), Dice([Copy(Ajeno1, 1, 120), Copy(Ajeno2, 1, 120)]));
end;

initialization
  Apunta('raiz_anidada_confine_v167', 'V167 raiz anidada confine battery', TRaizAnidadaConfineV167);

end.
