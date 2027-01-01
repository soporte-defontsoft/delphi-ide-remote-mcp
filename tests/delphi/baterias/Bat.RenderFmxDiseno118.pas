unit Bat.RenderFmxDiseno118;

{ El renderizador FMX carga los componentes del form del agente EN DISENO (PonEnDiseno), y la variante de control
  (SetDesigning(False)) en ejecucion: lo mide su estado (csDesigning de un TMediaPlayer), que la unidad DUMMY anota al
  cargar. Las dos variantes (con URenderFmxReachDummy, de src\Render\Pruebas, que el producto no enlaza) las hace y
  compila el propio servidor (mc.variante_del_renderizador; hasta la 1.29 eran exes a mano y la bateria salia sin
  checks, I10).

  Por su EFECTO ya no se mide (7-nov-2026): el fichero que nombre el form, o lo niega la puerta del servidor por su
  texto (DSGN-115: bajo Windows o Program Files, que el contenedor si lee) o el contenedor del renderizador no lo
  lee (las raices, desde la 1.24); y la red tampoco la tiene ese contenedor (K8 de test_delphi_test_contenedor, el
  mismo Lsp.Sandbox): un TWebBrowser no navegaba ni en ejecucion. El modo diseno es la tercera barrera. El marcador
  se lee MIENTRAS dibuja: el servidor borra la carpeta del render al acabar.

  De tests\python\test_render_fmx_diseno_118.py. }

interface

implementation

uses
  Bat.Ide, System.IOUtils, System.SysUtils, System.JSON, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TRenderFmxDiseno118 = class(TPrueba)
  strict private
    Form: string;
    function LoQueDejo: TArray<string>;
    procedure Con_(const Mode, Helper, ComoSeDice, Marca: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderFmxDiseno118.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES + [CONVERSOR];
end;

{ Los DUMMY-media.txt que ha escrito el componente, esten donde esten. }
function TRenderFmxDiseno118.LoQueDejo: TArray<string>;
begin
  Result := Ficheros(Base, 'DUMMY-media.txt', True);
end;

procedure TRenderFmxDiseno118.Con_(const Mode, Helper, ComoSeDice, Marca: string);
var
  Sale: string;
begin
  for var F in LoQueDejo do
    Borra(F);
  var Suyo := CopiaExe(Base + '\' + Mode, Ayudantes);
  CopiaFichero(Helper, ExtractFileDir(Suyo) + '\DelphiFormRenderFmx.exe');
  var S: TCliente := Arranca([], 110, '', Suyo, 'fmx-' + Mode);
  Sale := '';
  var Hilo := EnHilo(procedure
    begin
      Sale := S.Call('delphi_designer', ['command', 'preview', 'path', Form, 'out', Jaula + '\' + Mode + '.png', 'inline', 'false']);
    end);
  Hilo.Start;
  var Marker: TArray<string> := nil;
  while Hilo.Vivo do
  begin
    if Marker = nil then
    try
      for var F in LoQueDejo do
        if Crudo(F) <> '' then
          Marker := Marker + [Crudo(F)];
    except
      Marker := nil; // lo esta escribiendo
    end;
    Sleep(100);
  end;
  Hilo.Espera;
  var R := TJson.De(Sale);
  Check(Mode + ' dibuja FMX sin ignorar propiedades', (R['framework'].Txt = 'fmx') and not R['ignored'].Algo, Copy(Sale, 1, 900));
  Check(Mode + ' el componente del agente se carga ' + ComoSeDice, Iguales(Marker, [Marca]), Junta(Marker));
  Check(Mode + ' servidor vivo', not Fallo(S.Call('delphi_list', ['root', Jaula])));
  Cierra(S);
end;

procedure TRenderFmxDiseno118.Mide;
begin
  Form := Jaula + '\DUMMY-media.fmx';
  EscribeDos(Form, 'object Dummy: TDummy'#10' ClientWidth = 160'#10' ClientHeight = 100'#10' object Player1: TMediaPlayer'#10' end'#10 +
    ' object Measure: TDummyFmxMeasure'#10' end'#10'end'#10);
  var Hacedor: TCliente := Arranca([], 110, '', '', 'fmx-variantes');
  var EnDiseno := VarianteDelRenderizador(Hacedor, Jaula, 'Fmx', nil, ['URenderFmxReachDummy.pas'], 'Diseno');
  var EnEjecucion := VarianteDelRenderizador(Hacedor, Jaula, 'Fmx', [['FormRender.Comun.pas',
    '  TComponentCrack(AComp).SetDesigning(True);',
    '  TComponentCrack(AComp).SetDesigning(False); // DUMMY: el control, en ejecucion']], ['URenderFmxReachDummy.pas'], 'Ejecucion');
  Cierra(Hacedor);
  Check('las dos variantes las compila el servidor', TFile.Exists(EnDiseno) and TFile.Exists(EnEjecucion));
  Con_('design', EnDiseno, 'en diseno', 'diseno=True');
  Con_('runtime', EnEjecucion, 'en ejecucion', 'diseno=False');
  Recoge;
  Check('BASE borrada con los exes', not Existe(Base));
end;

initialization
  Apunta('render_fmx_diseno_118', 'render FMX diseno 118', TRenderFmxDiseno118, True); // compila una variante del renderizador

end.
