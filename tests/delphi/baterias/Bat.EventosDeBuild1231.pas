unit Bat.EventosDeBuild1231;

{ Los eventos de build (V18 de la 1.23.1): el aviso buildEventsSkipped dice que se salto lo que
  se HABRIA ejecutado. El juez son los targets del IDE, no una lista: en la 37.0 (medido)
  CodeGear.Common.Targets ejecuta $(PreBuildEvent) y $(PostBuildEvent), $(PreLinkEvent) solo lo
  ejecuta CodeGear.Cpp.Targets, y PostLinkEvent y BuildEvent ninguno. La DEFENSA no cambia: un
  evento con texto, sea el que sea, se vacia en la orden de msbuild y nunca corre.

    E1 solo un PostLinkEvent con texto: compila y NO dice buildEventsSkipped (ROJA contra 519a945:
       lo decia de un evento que el IDE tampoco habria ejecutado); el evento no corre
    E2 solo un BuildEvent: igual (roja)
    E3 solo un PreLinkEvent (los targets de Delphi no lo ejecutan): igual (roja)
    E4 control: un PreBuildEvent: compila, lo dice y no corre
    E5 control: PostBuildEvent + PostLinkEvent: lo dice (uno de los dos se habria ejecutado)

  De tests\python\test_eventos_de_build_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEventosDeBuild1231 = class(TPrueba)
  strict private
    Original: string;
    Marca: string;
    Proyecto: string;
    procedure Con(const Eventos: TArray<string>);
  public
    procedure Mide; override;
  end;

{ El .dproj del IDE con un grupo de eventos delante del primer Import: cada evento escribiria la marca si corriese. }
procedure TEventosDeBuild1231.Con(const Eventos: TArray<string>);
begin
  var Grupo := Format('<PropertyGroup>%s</PropertyGroup>'#13#10'    ',
    [string.Join('', Cada(Eventos, function(E: string): string
begin
  Result := Format('<%s>cmd /c echo x &gt; "%s"</%s>', [E, Marca, E]);
end))]);
  var I := Original.IndexOf('<Import Project=');
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Copy(Original, 1, I) + Grupo + Original.Substring(I)));
end;

procedure TEventosDeBuild1231.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Dir := Base + '\fixture';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Proyecto := Dir + '\Fixture.dproj';
  Original := TextoUtf8(Proyecto);
  Exige(Original.Contains('<Import Project='), Copy(Original, 1, 200));
  Marca := Dir + '\marca.txt';
  // control de "no corre": la orden de cada evento, ejecutada a mano, SI deja la marca; sin el, "sin marca" pasaba tambien con
  // una orden que no podia escribirla (revisor de baterias de la 1.27)
  EjecutaLinea(Format('cmd /c echo x > "%s"', [Marca]));
  Check('control: la orden del evento, si corre, deja la marca', Existe(Marca), Marca);
  var LosNombre1: TArray<string> := ['E1', 'E2', 'E3', 'E4', 'E5'];
  var LosEventos1: TArray<TArray<string>> := [['PostLinkEvent'], ['BuildEvent'], ['PreLinkEvent'], ['PreBuildEvent'],
    ['PostBuildEvent', 'PostLinkEvent']];
  var LosAvisa1: TArray<Boolean> := [False, False, False, True, True];
  for var N1 := 0 to 4 do
  begin
    var Nombre := LosNombre1[N1];
    var Eventos := LosEventos1[N1];
    var Avisa := LosAvisa1[N1];
    if Existe(Marca) then
      Borra(Marca);
    Con(Eventos);
    var Sale := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Debug'], 600);
    var J := TJson.De(Sale);
    var Caso := Format('%s %s', [Nombre, string.Join('+', Eventos)]);
    Check(Format('%s: compila', [Caso]), J['success'].Si, Copy(Sale, 1, 300));
    Check(Format('%s: %s buildEventsSkipped', [Caso, IfThen(Avisa, 'dice', 'NO dice')]), J['buildEventsSkipped'].Si = Avisa,
      Copy(Sale, 1, 300));
    Check(Format('%s: el evento no corre (sin marca)', [Caso]), not Existe(Marca), Marca);
  end;
end;

initialization
  Apunta('eventos_de_build_1231', 'eventos de build 1.23.1 (V18)', TEventosDeBuild1231);

end.
