unit Bat.RenderUnc118;

{ Literales UNC/dispositivo: decidir por texto antes de cualquier E/S.
  Mutante: retirar RutaSinTocarElDisco de Comprueba -> conexion o rechazo rojo.
  Un host TEST-NET nuevo por caso (mc.host_testnet_nuevo: Windows recuerda hosts
  fallidos, y uno recordado falla sin red). Que no se toca la red se mide en la
  tabla TCP mientras corre el preview (mc.red_durante: el SMB deja su SYN_SENT
  a :445 los ~21 s que espera); era "responde antes de 2 s", que la carga movia.

  De tests\python\test_render_unc_118.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRenderUnc118 = class(TPrueba)
  strict private
    LaBase, Jail, Form, Child: string;
    procedure Main;
    procedure Guarda(const Path: string; const Caption: string; const Clase: string = 'Dummy'; const Dentro: string = '');
    function Preview(const State: string = ''): string;
    procedure Control;
  public
    procedure Mide; override;
  end;

procedure TRenderUnc118.Main;
begin
  LaBase := OtraCarpeta('render-unc-118');
  Jail := LaBase + '\jail';
  CreaCarpeta(Jail);
  var Exe_ := CopiaExe(LaBase + '\srv', RENDERIZADORES + [CONVERSOR]);
  Arranca(['DELPHI_MCP_ROOTS=' + Jail], 90, '', Exe_);
  Form := Jail + '\DUMMY.dfm';
  Child := Jail + '\DUMMY-child.dfm';
  Control;
  for var Caso in ['form', 'hermano', 'state', 'dispositivo-largo', 'dispositivo-win32'] do
  begin
    var Ip := HostTestnetNuevo;
    var Value := '\\' + Ip + '\share\DUMMY.txt';
    if Caso = 'dispositivo-largo' then
      Value := '\\?\UNC\' + Ip + '\share\DUMMY.txt';
    if Caso = 'dispositivo-win32' then
      Value := '\\.\UNC\' + Ip + '\share\DUMMY.txt';
    Guarda(Form, IfThen(not MatchStr(Caso, ['hermano', 'state']), Value, 'DUMMY control'), 'Dummy',
      IfThen((Caso = 'hermano'), ' inline F: TDummyChild'#10' end'#10, ''));
    if Caso = 'hermano' then
      Guarda(Child, Value, 'DummyChild');
    var Before := Segundos;
    var Sale := '';
    var Red := RedDurante(Ip,
      procedure
      begin
        Sale := Preview(IfThen(Caso = 'state', 'Dummy.Caption=' + Value, ''));
      end);
    var Elapsed := Segundos - Before;
    Check(Caso + ' niega por propiedad', Es(Sale, SR_DESIGNER_LITERAL_FUERA_FMT) and Sale.Contains('Caption'),
      Copy(Sale, 1, 250));
    Check(Caso + Format(' no toca la red (%.1f s)', [Elapsed]), Red = nil, Junta(Red));
    Check(Caso + ' no revela valor', not Sale.Contains(Ip) and not Sale.Contains('share'), Copy(Sale, 1, 250));
    if Caso = 'hermano' then
      Borra(Child);
  end;
  Control;
  Check('servidor vivo', not Fallo(Llama('delphi_list', ['root', Jail])));
  Cierra(Srv);
  Borra(LaBase);
  Check('BASE borrada con exe', not Existe(LaBase));
end;

procedure TRenderUnc118.Guarda(const Path: string; const Caption: string; const Clase: string = 'Dummy'; const Dentro: string = '');
begin
  // dentro: el form toma la clase del hermano (un frame inline); los hermanos van a demanda (D4 de la 1.35), y el literal de
  // uno que el form no usa ya no le cuenta
  EscribeDos(Path, 'object ' + Clase + ': T' + Clase + #10' ClientWidth = 160'#10' ClientHeight = 100'#10' Caption = ''' +
    Caption + ''''#10 + Dentro + 'end'#10);
end;

function TRenderUnc118.Preview(const State: string = ''): string;
begin
  Result := Llama('delphi_designer', ['command', 'preview', 'path', Form, 'inline', 'false', 'out', Jail + '\DUMMY.png',
    'state', State]);
end;

procedure TRenderUnc118.Control;
begin
  Guarda(Form, 'DUMMY control');
  var Sale := Preview;
  Check('control positivo renderiza', TJson.De(Sale)['framework'].Txt = 'vcl', Copy(Sale, 1, 250));
end;

procedure TRenderUnc118.Mide;
begin
  Main;
end;

initialization
  Apunta('render_unc_118', 'render UNC 118', TRenderUnc118);

end.
