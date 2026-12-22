unit LspTests.Procesos;

{ Los programas que lanza el servidor (Lsp.BuildRunner): uno que mata por su plazo lo dice (E3 de
  cierre-1-37-0: salia como un "exit 1" mas), y uno que acaba solo, no. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProcesosTests = class
  public
    [Test] procedure UnoCortadoPorSuPlazoLoDice;
    [Test] procedure UnoQueAcabaNoDiceNada;
  end;

implementation

uses
  System.SysUtils,
  Lsp.Texts,
  Lsp.BuildRunner;

function Cmd(const AOrden: string): string;
begin
  Result := '"' + GetEnvironmentVariable('SystemRoot') + '\System32\cmd.exe" /c ' + AOrden;
end;

procedure TProcesosTests.UnoCortadoPorSuPlazoLoDice;
var
  Codigo: Cardinal;
begin
  var S := RunCaptured(Cmd('echo empieza& for /L %i in (0,0,1) do @rem'), 1500, Codigo);
  Assert.IsTrue(S.Contains('empieza'), 'lo que escribio, delante: ' + S);
  Assert.IsTrue(S.Contains('[SYS-049]') and S.Contains('after 2 s'), 'y que se corto: ' + S);
  Assert.AreNotEqual(Cardinal(0), Codigo);
end;

procedure TProcesosTests.UnoQueAcabaNoDiceNada;
var
  Codigo: Cardinal;
begin
  var S := RunCaptured(Cmd('echo hola& exit 3'), 20000, Codigo);
  Assert.IsFalse(S.Contains('SYS-049'), S);
  Assert.AreEqual(Cardinal(3), Codigo);
end;

initialization
  TDUnitX.RegisterTestFixture(TProcesosTests);

end.
