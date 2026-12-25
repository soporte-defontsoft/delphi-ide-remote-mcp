unit LspTests.JuezCompilador;

// Lo que el juez de un rename (Lsp.JuezCompilador, 1.38) sabe de cuanto tarda dcc con un proyecto: una pasada que
// se sabe que no cabe en lo que le queda al cliente no se lanza, y se dice. Aqui, solo la cuenta - lo que se apunta
// y lo que se contesta -: ningun proyecto de bateria tarda en compilar lo que espera un cliente (50 s), y el corte
// de verdad se mide en vivo. Sin disco ni procesos: vale en cualquier pasada.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLoQueTardaUnaPasadaTests = class
  private
    function Proyecto: string;
  public
    [Test] procedure SinNadaApuntadoCabe;
    [Test] procedure LaQueAcaboDiceLoQueTarda;
    [Test] procedure LaCortadaSoloSeReintentaConMasPlazo;
    [Test] procedure UnaQueAcabaBorraLasCortadas;
    [Test] procedure CadaProyectoLoSuyoYPorSuRuta;
  end;

implementation

uses
  System.SysUtils,
  Lsp.Casa,           // FragmentoUnico
  Lsp.Texts,
  Lsp.JuezCompilador;

const
  QUE = 'La pasada';

// uno nuevo en cada prueba: lo apuntado es del proceso
function TLoQueTardaUnaPasadaTests.Proyecto: string;
begin
  Result := 'C:\no-esta\' + FragmentoUnico + '\P.dproj';
end;

procedure TLoQueTardaUnaPasadaTests.SinNadaApuntadoCabe;
begin
  Assert.AreEqual('', TJuezCompilador.NoCabeUnaPasada(Proyecto, QUE, 1),
    'de un proyecto del que no se sabe nada no se niega una pasada');
end;

procedure TLoQueTardaUnaPasadaTests.LaQueAcaboDiceLoQueTarda;
var
  P: string;
begin
  P := Proyecto;
  TJuezCompilador.ApuntaPasada(P, 30000, False);
  Assert.AreEqual('', TJuezCompilador.NoCabeUnaPasada(P, QUE, 30000), 'con lo que tardo, cabe');
  Assert.AreEqual(MsgFmt(SF_JUEZ_NO_CABE_FMT, [QUE, 30, 29]), TJuezCompilador.NoCabeUnaPasada(P, QUE, 29999),
    'con menos de lo que tardo no se lanza, y dice lo que tarda y lo que queda');
  // la ultima es la que vale: el proyecto cambia
  TJuezCompilador.ApuntaPasada(P, 12000, False);
  Assert.AreEqual('', TJuezCompilador.NoCabeUnaPasada(P, QUE, 12000), 'la ultima medida sustituye a la anterior');
end;

procedure TLoQueTardaUnaPasadaTests.LaCortadaSoloSeReintentaConMasPlazo;
var
  P: string;
begin
  P := Proyecto;
  TJuezCompilador.ApuntaPasada(P, 46000, True);
  Assert.AreEqual(MsgFmt(SF_JUEZ_NO_CUPO_FMT, [QUE, 46, 46]), TJuezCompilador.NoCabeUnaPasada(P, QUE, 46000),
    'con el plazo que ya no basto no se lanza otra');
  Assert.AreEqual(MsgFmt(SF_JUEZ_NO_CUPO_FMT, [QUE, 46, 20]), TJuezCompilador.NoCabeUnaPasada(P, QUE, 20000),
    'ni con menos');
  Assert.AreEqual('', TJuezCompilador.NoCabeUnaPasada(P, QUE, 46001), 'con mas plazo si se intenta');
  // una cortada con menos plazo no baja el liston
  TJuezCompilador.ApuntaPasada(P, 20000, True);
  Assert.AreEqual(MsgFmt(SF_JUEZ_NO_CUPO_FMT, [QUE, 46, 46]), TJuezCompilador.NoCabeUnaPasada(P, QUE, 46000),
    'una cortada con menos plazo no dice nada nuevo');
  // y una con mas lo sube
  TJuezCompilador.ApuntaPasada(P, 48000, True);
  Assert.AreEqual(MsgFmt(SF_JUEZ_NO_CUPO_FMT, [QUE, 48, 47]), TJuezCompilador.NoCabeUnaPasada(P, QUE, 47000),
    'la cortada con mas plazo es la que cuenta');
end;

procedure TLoQueTardaUnaPasadaTests.UnaQueAcabaBorraLasCortadas;
var
  P: string;
begin
  P := Proyecto;
  TJuezCompilador.ApuntaPasada(P, 46000, True);
  TJuezCompilador.ApuntaPasada(P, 40000, False);
  Assert.AreEqual('', TJuezCompilador.NoCabeUnaPasada(P, QUE, 41000), 'acabo en 40 s: con 41 cabe, aunque antes se cortase con 46');
  Assert.AreEqual(MsgFmt(SF_JUEZ_NO_CABE_FMT, [QUE, 40, 39]), TJuezCompilador.NoCabeUnaPasada(P, QUE, 39000),
    'y con 39 no, por lo que tarda');
  // la de despues, cortada con lo poco que le quedaba, no tapa lo que tarda la de antes
  TJuezCompilador.ApuntaPasada(P, 8000, True);
  Assert.AreEqual('', TJuezCompilador.NoCabeUnaPasada(P, QUE, 45000), 'una cortada con 8 s no niega la de 45');
  Assert.AreEqual(MsgFmt(SF_JUEZ_NO_CUPO_FMT, [QUE, 8, 8]), TJuezCompilador.NoCabeUnaPasada(P, QUE, 8000),
    'y con 8 s no se vuelve a lanzar');
end;

procedure TLoQueTardaUnaPasadaTests.CadaProyectoLoSuyoYPorSuRuta;
var
  P, Otro: string;
begin
  P := Proyecto;
  Otro := Proyecto;
  TJuezCompilador.ApuntaPasada(P, 46000, True);
  Assert.AreEqual('', TJuezCompilador.NoCabeUnaPasada(Otro, QUE, 1000), 'lo de un proyecto no es de otro');
  Assert.AreNotEqual('', TJuezCompilador.NoCabeUnaPasada(P.ToUpper, QUE, 1000),
    'el mismo proyecto escrito con otras mayusculas es el mismo');
end;

initialization

TDUnitX.RegisterTestFixture(TLoQueTardaUnaPasadaTests);

end.
