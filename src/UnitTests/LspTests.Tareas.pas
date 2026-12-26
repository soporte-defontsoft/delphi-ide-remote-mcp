unit LspTests.Tareas;

// Lsp.Tareas sin servidor: lo que la bateria (test_tareas_139) no puede esperar,
// los diez minutos que se guarda un resultado. Lo que nadie recogio va al buzon
// de su agente; lo recogido, no; y lo que sigue en marcha se queda.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTareasTests = class
  private
    FBuzon: string;
    function Cartas: Integer;
    function Estado(const AId: string): string;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure LoQueNadieRecogeVaAlBuzonUnaVez;
    [Test] procedure LoRecogidoNoVaAlBuzon;
    [Test] procedure LoQueSigueEnMarchaSeQueda;
    [Test] procedure UnErrorDelProtocoloAcabaFailed;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.JSON, System.SysUtils,
  Lsp.Casa, Lsp.Settings, Lsp.Tareas;

const
  UNA_RESPUESTA = '{"jsonrpc":"2.0","id":1,"result":{"content":[{"type":"text","text":"hecho"}]}}';

procedure TTareasTests.Setup;
begin
  // un buzon de la casa, como los de verdad: en otro sitio no se escribe
  FBuzon := BuzonDeMensajes('tareas-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
end;

procedure TTareasTests.TearDown;
begin
  if TDirectory.Exists(FBuzon) then
  begin
    for var F in TDirectory.GetFiles(FBuzon) do
      TFile.Delete(F);
    TDirectory.Delete(FBuzon);
  end;
end;

function TTareasTests.Cartas: Integer;
begin
  Result := (if TDirectory.Exists(FBuzon) then Length(TDirectory.GetFiles(FBuzon, '*.md')) else 0);
end;

{ El estado que da tasks/get ('' = no hay tal tarea), que es quien la recoge. }
function TTareasTests.Estado(const AId: string): string;
begin
  var P := TJSONObject.Create.AddPair('taskId', AId);
  try
    try
      var R := AtiendeTareas('tasks/get', P);
      try
        Result := R.GetValue<string>('status', '');
      finally
        R.Free;
      end;
    except
      on ETareaNoExiste do
        Result := '';
    end;
  finally
    P.Free;
  end;
end;

procedure TTareasTests.LoQueNadieRecogeVaAlBuzonUnaVez;
begin
  var Id := AbreTarea('delphi_build', CurrentWorkspaceName, FBuzon, TThread.GetTickCount64);
  AcabaTarea(Id, UNA_RESPUESTA);
  EntregaLasOlvidadas;
  Assert.AreEqual(0, Cartas, 'aun no han pasado los minutos');
  EntregaLasOlvidadas(0);
  EntregaLasOlvidadas(0);
  Assert.AreEqual(1, Cartas, 'nadie la recogio');
  Assert.AreEqual('', Estado(Id), 'y se olvido');
end;

procedure TTareasTests.LoRecogidoNoVaAlBuzon;
begin
  var Id := AbreTarea('delphi_build', CurrentWorkspaceName, FBuzon, TThread.GetTickCount64);
  AcabaTarea(Id, UNA_RESPUESTA);
  Assert.AreEqual('completed', Estado(Id));
  EntregaLasOlvidadas(0);
  Assert.AreEqual(0, Cartas);
end;

procedure TTareasTests.LoQueSigueEnMarchaSeQueda;
begin
  var Id := AbreTarea('delphi_build', CurrentWorkspaceName, FBuzon, TThread.GetTickCount64);
  EntregaLasOlvidadas(0);
  Assert.AreEqual('working', Estado(Id));
  Assert.AreEqual(0, Cartas);
  DescartaTarea(Id);
  Assert.AreEqual('', Estado(Id), 'descartada');
end;

procedure TTareasTests.UnErrorDelProtocoloAcabaFailed;
begin
  var Id := AbreTarea('delphi_build', CurrentWorkspaceName, FBuzon, TThread.GetTickCount64);
  AcabaTarea(Id, '{"jsonrpc":"2.0","id":1,"error":{"code":-32602,"message":"no"}}');
  Assert.AreEqual('failed', Estado(Id));
end;

initialization
  TDUnitX.RegisterTestFixture(TTareasTests);

end.
