unit LspTests.Foto;

{ El deshacer del "todo o nada" (Lsp.TodoONada.TFotoDeFicheros): devuelve lo que
  la operacion escribio y NO pisa lo que otro cambio despues (verificacion de
  la tercera revision, 27-sep-2026: perder una edicion ajena con OK es peor
  que un deshacer que lo dice). }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFotoTests = class
  private
    FDir: string;
    function Ruta(const ANombre: string): string;
    procedure Escribe(const ANombre, ATexto: string);
    procedure EscribeLaOperacion(const ANombre, ATexto: string);
    function Lee(const ANombre: string): string;
  public
    [Setup] procedure Prepara;
    [TearDown] procedure Limpia;
    [Test] procedure DeshaceLoQueEscribioLaOperacion;
    [Test] procedure NoPisaLoQueOtroCambioDespues;
    [Test] procedure BorraElQueCreoLaOperacion;
    [Test] procedure NoBorraElQueOtroCambioDespues;
    [Test] procedure SinAnotarDeshaceComoSiempre;
    [Test] procedure LoCreadoSeQuedaSiAlgoNoVolvio;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Lsp.Texts,
  Lsp.Puertas,
  Lsp.TodoONada,
  LspTests.LoConocido; // EnUnaLlamada

procedure TFotoTests.Prepara;
begin
  // junto al ejecutor: dentro de la jaula con la que lo lanza el servidor
  // de pruebas (el deshacer escribe por la puerta de escritura)
  FDir := ExtractFilePath(ParamStr(0)) + 'foto-prueba';
  ForceDirectories(FDir);
end;

procedure TFotoTests.Limpia;
begin
  for var F in TDirectory.GetFiles(FDir) do
    TFile.Delete(F);
  RemoveDir(FDir);
end;

function TFotoTests.Ruta(const ANombre: string): string;
begin
  Result := TPath.Combine(FDir, ANombre);
end;

procedure TFotoTests.Escribe(const ANombre, ATexto: string);
begin
  TFile.WriteAllText(Ruta(ANombre), ATexto, TEncoding.ASCII);
end;

{ Un paso de la operacion: escribe y lo apunta en la llamada, como el escritor de la jaula. }
procedure TFotoTests.EscribeLaOperacion(const ANombre, ATexto: string);
begin
  Escribe(ANombre, ATexto);
  ApuntaEscritoEnLaLlamada(Ruta(ANombre), TFile.ReadAllBytes(Ruta(ANombre)));
end;

function TFotoTests.Lee(const ANombre: string): string;
begin
  Result := TFile.ReadAllText(Ruta(ANombre), TEncoding.ASCII);
end;

procedure TFotoTests.DeshaceLoQueEscribioLaOperacion;
var
  Foto: TFotoDeFicheros;
  R: string;
begin
  Escribe('a.txt', 'antes');
  EnUnaLlamada(
    procedure
    begin
      Foto.Toma([Ruta('a.txt')]);
      EscribeLaOperacion('a.txt', 'la operacion');
      R := Foto.Restaura;
    end);
  Assert.AreEqual('', R, 'todo volvio');
  Assert.AreEqual('antes', Lee('a.txt'));
end;

procedure TFotoTests.NoPisaLoQueOtroCambioDespues;
var
  Foto: TFotoDeFicheros;
  R: string;
begin
  Escribe('a.txt', 'antes');
  EnUnaLlamada(
    procedure
    begin
      Foto.Toma([Ruta('a.txt')]);
      EscribeLaOperacion('a.txt', 'la operacion');
      Escribe('a.txt', 'otro agente');
      R := Foto.Restaura;
    end);
  Assert.AreEqual('otro agente', Lee('a.txt'), 'lo del otro se queda');
  Assert.IsTrue(R.Contains(MsgText(SF_FOTO_CAMBIADO_POR_OTRO)), 'y se dice: ' + R);
end;

procedure TFotoTests.BorraElQueCreoLaOperacion;
var
  Foto: TFotoDeFicheros;
  R: string;
begin
  Foto.Toma([Ruta('b.txt')]);
  Escribe('b.txt', 'nuevo');
  R := Foto.Restaura;
  Assert.AreEqual('', R, 'todo volvio');
  Assert.IsFalse(TFile.Exists(Ruta('b.txt')), 'el que creo la operacion se va');
end;

procedure TFotoTests.NoBorraElQueOtroCambioDespues;
var
  Foto: TFotoDeFicheros;
  R: string;
begin
  EnUnaLlamada(
    procedure
    begin
      Foto.Toma([Ruta('b.txt')]);
      EscribeLaOperacion('b.txt', 'nuevo');
      Escribe('b.txt', 'otro agente');
      R := Foto.Restaura;
    end);
  Assert.IsTrue(TFile.Exists(Ruta('b.txt')), 'el del otro no se borra');
  Assert.AreEqual('otro agente', Lee('b.txt'));
  Assert.IsTrue(R.Contains(MsgText(SF_FOTO_CAMBIADO_POR_OTRO)), 'y se dice: ' + R);
end;

procedure TFotoTests.SinAnotarDeshaceComoSiempre;
var
  Foto: TFotoDeFicheros;
  R: string;
begin
  Escribe('a.txt', 'antes');
  Foto.Toma([Ruta('a.txt')]);
  Escribe('a.txt', 'la operacion');
  R := Foto.Restaura;
  Assert.AreEqual('', R, 'todo volvio');
  Assert.AreEqual('antes', Lee('a.txt'));
end;

{ Lo que NO volvio deja lo creado: el destino de un move cuyo origen no se
  puede devolver es la UNICA copia (revisor de la noche, A-1; el revisor 2,
  B-11: ninguna bateria pasaba por esta rama). }
procedure TFotoTests.LoCreadoSeQuedaSiAlgoNoVolvio;
var
  Foto: TFotoDeFicheros;
  R: string;
begin
  Escribe('a.txt', 'la unica copia');
  Foto.Toma([Ruta('a.txt'), Ruta('b.txt')]);
  // la operacion: un move de a.txt a b.txt
  Escribe('b.txt', 'la unica copia');
  TFile.Delete(Ruta('a.txt'));
  // y algo impide devolver a.txt: una carpeta en su sitio
  TDirectory.CreateDirectory(Ruta('a.txt'));
  try
    R := Foto.Restaura;
    Assert.IsTrue(TFile.Exists(Ruta('b.txt')), 'lo creado se queda: ' + R);
    Assert.AreEqual('la unica copia', Lee('b.txt'));
    Assert.IsTrue(R.Contains(MsgText(SF_FOTO_LO_CREADO_SE_QUEDA)), 'y se dice: ' + R);
  finally
    RemoveDir(Ruta('a.txt'));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFotoTests);

end.
