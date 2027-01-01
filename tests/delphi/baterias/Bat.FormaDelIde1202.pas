unit Bat.FormaDelIde1202;

{ La forma de las lineas de un form, por su juez (3b del censo de jueces de la
  1.20.2). LineasDeForm lee un designer de texto por lineas, en la forma en que
  lo escribe el IDE (ObjectBinaryToText); el parser del IDE lo lee por tokens.
  Medido el 18-oct-2026 en produccion: un form con el '>' de una coleccion en su
  propia linea carga en el IDE y lint decia CLEAN; set Left=20 escribia un
  Left = 20 NUEVO encima de la coleccion sin tocar el Left = 10 de debajo, que
  seguia mandando, y contestaba ok con "line": 0. Ahora quien lee o escribe por
  lineas pregunta al parser (Lsp.DesignerBin.LineaQueElParserLeeDistinta), y lo
  que no lee igual se niega (DSGN-160) o se avisa (DSGN-161).

    F1 delphi_edit escribe el '>' suelto: su aviso lo dice (DSGN-161; ROJO en
       produccion: nada)
    F2 set Left: negado y nada escrito (ROJO: un Left duplicado y ok)
    F3 tree, get, layout y check-binding: negados (ROJO: contestaban con otras
       lineas)
    F4 lint: DSGN-161, no CLEAN (ROJO: CLEAN)
    F5 preview: negado (ROJO: dibujaba sin juzgar los literales de esas lineas)
    F6 el remedio: to-binary y to-text lo dejan como el IDE, y set cambia el
       Height que habia (control; Height y no Left/Top desde la 1.22.1: un
       TStatusBar nace con Align = alBottom y el IDE guarda la posicion que da
       su alineacion, storedAs)
    F7 un .style con dos propiedades en una linea: view negado y el lint de
       estilos lo dice (notInTheIdeShape; ROJO: lo leia); bien escrito, control
    F8 una propiedad dos veces en su objeto - la forma del IDE con
       DefineProperties (ImageIndex de una accion FMX, Left y Top de un form
       FMX: 14 forms de los Samples) -: ni avisada ni negada; set deja la que
       guarda el IDE (una en VCL, desde la 1.22.1) y dice como previous la que
       cuenta, la ultima (ROJO: cambiaba la primera y la segunda seguia mandando)
    F9 algo detras del end de la raiz (un end de mas, como en un frame de
       Hermes): el lint lo dice (DSGN-162; ROJO: CLEAN), y la raiz se sigue
       leyendo y editando como la lee el IDE

  De tests\python\test_forma_del_ide_1202.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SUELTO = '  object StatusBar1: TStatusBar'#13#10'    Panels = <'#13#10'      item'#13#10'        Width = 50'#13#10'   ' +
      '   end'#13#10'      >'#13#10'    SimplePanel = False';

type
  TFormaDelIde1202 = class(TPrueba)
  strict private
    function LeeUno(const Ruta: string): string;
    function EnLinea(N: Integer): string;
    function LineaDelAviso(const Nombre: string; N: Integer): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TFormaDelIde1202.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TFormaDelIde1202.LeeUno(const Ruta: string): string;
begin
  Result := Crudo(Ruta);
end;

function TFormaDelIde1202.EnLinea(N: Integer): string;
begin
  // ', line %d: ' de DSGN-160
  Result := TrozoDeFormato(SR_DSGN_FORMA_DISTINTA_FMT, 1, [IntToStr(N)]);
end;

function TFormaDelIde1202.LineaDelAviso(const Nombre: string; N: Integer): string;
begin
  // '*** Line %d: ' de DSGN-161 / DSGN-162, sin su etiqueta
  Result := EnDos(TrozoDeFormato(Nombre, 0, [IntToStr(N)]), '] ')[1];
end;

procedure TFormaDelIde1202.Mide;
begin
  var Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Arranca(['LOCALAPPDATA=' + Appdata], 300);
  // la linea que nombran los avisos de la forma del IDE, por sus formatos del catalogo
  var Proy := Jaula + '\lin';
  var DFM := Proy + '\UMain.dfm';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PLin', 'dir', Proy], 120);
  Check('fixture: el proyecto VCL', not Fallo(R) and TFile.Exists(DFM), Copy(R, 1, 200));
  EsperaInfo(Srv, ['command', 'info', 'classname', 'TStatusBar', 'framework', 'vcl', 'filter', 'Panels'], '"Panels"');
  R := Llama('delphi_designer', ['command', 'insert', 'path', DFM, 'classname', 'TStatusBar']);
  Check('fixture: un TStatusBar', not Fallo(R) and LeeUno(DFM).Contains('StatusBar1'), Copy(R, 1, 200));
  // F1
  R := Llama('delphi_edit', ['path', DFM, 'old', '  object StatusBar1: TStatusBar', 'new', SUELTO]);
  Check('F1 delphi_edit escribe el > suelto (el IDE lo carga)', not Fallo(R) and LeeUno(DFM).Contains('      >'#13#10),
    Copy(R, 1, 200));
  Check('F1 ...y su aviso dice que no es la forma del IDE (DSGN-161)', Es(R, SN_DSGN_FORMA_DISTINTA_FMT), Cola(R, 400));
  // la linea del > suelto
  var NSuelto := IndexStr('      >', LeeUno(DFM).Split([#13#10])) + 1;
  // F2
  var Antes := LeeUno(DFM);
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'StatusBar1', 'prop', 'Left', 'value', '20']);
  Check('F2 set Left: negado (DSGN-160), nada escrito', Es(R, SR_DSGN_FORMA_DISTINTA_FMT) and (LeeUno(DFM) = Antes),
    Copy(R, 1, 300));
  // F3
  var LosCmd1: TArray<string> := ['tree', 'get', 'layout', 'check-binding'];
  var LosExtra1: TArray<TJson> := [Dic([]), Dic(['component', 'StatusBar1']), Dic([]), Dic([])];
  for var N1 := 0 to 3 do
  begin
    var Cmd := LosCmd1[N1];
    var Extra := LosExtra1[N1];
    R := Llama('delphi_designer', Con(Extra, ['command', Cmd, 'path', DFM]));
    Check(Format('F3 %s: negado (DSGN-160), con la linea del > (%d)', [Cmd, NSuelto]), Es(R, SR_DSGN_FORMA_DISTINTA_FMT) and
      R.Contains(EnLinea(NSuelto)), Copy(R, 1, 300));
  end;
  // F4
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('F4 lint: DSGN-161 con su linea, no CLEAN', Es(R, SN_DSGN_FORMA_DISTINTA_FMT) and
    R.Contains(LineaDelAviso(SN_DSGN_FORMA_DISTINTA_FMT, NSuelto)) and not Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
  // F5
  R := Llama('delphi_designer', ['command', 'preview', 'path', DFM], 180);
  Check('F5 preview: negado (DSGN-160)', Es(R, SR_DSGN_FORMA_DISTINTA_FMT), Copy(R, 1, 300));
  // F6
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', DFM], 120);
  Check('F6 to-binary lo lee (el parser del IDE)', not Fallo(R), Copy(R, 1, 250));
  R := Llama('delphi_designer', ['command', 'to-text', 'path', DFM], 120);
  var ElTexto := LeeUno(DFM);
  Check('F6 ...to-text lo deja como el IDE: end> pegado', not Fallo(R) and ElTexto.Contains('      end>'#13#10) and
    not ElTexto.Contains('      >'#13#10), Copy(R, 1, 250));
  // los set de F6/F8/F9: exito es no fallar; not mc.rechazado dejaba pasar un INTERNAL (revisor de baterias de la 1.27)
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'StatusBar1', 'prop', 'Height', 'value', '20']);
  ElTexto := LeeUno(DFM);
  Check('F6 ...y set cambia el Height que habia, uno solo', not Fallo(R) and (Veces('    Height = 20'#13#10, ElTexto) = 1) and
    not ElTexto.Contains('    Height = 19'#13#10), Copy(R, 1, 250));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('F6 ...y lint: CLEAN', Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 250));
  // F8
  R := Llama('delphi_edit', ['path', DFM, 'old', '    Height = 20', 'new', '    Height = 20'#13#10'    Height = 30']);
  Check('F8 delphi_edit escribe un segundo Height: forma del IDE, sin aviso de forma', not Fallo(R) and
    not Es(R, SN_DSGN_FORMA_DISTINTA_FMT) and not Es(R, SN_DSGN_DETRAS_DE_LA_RAIZ_FMT), Cola(R, 400));
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'StatusBar1', 'prop', 'Height', 'value', '40']);
  ElTexto := LeeUno(DFM);
  Check('F8 set Height con dos: queda la que guarda el IDE, una, con el valor nuevo', not Fallo(R) and
    (Veces('    Height = 40'#13#10, ElTexto) = 1) and not ElTexto.Contains('    Height = 20') and
    not ElTexto.Contains('    Height = 30'), Copy(R, 1, 250));
  Check('F8 ...y su previous es el que contaba, el ultimo (30)', R.Replace(' ', '').Contains('"previous":"30"'),
    Copy(R, 1, 250));
  // F9
  var T := LeeUno(DFM);
  EscribeCrudo(DFM, T + '  end'#13#10);
  var NDetras := Veces(#10, T) + 1;
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('F9 un end de mas detras de la raiz: lint lo dice (DSGN-162) con su linea, no CLEAN',
    Es(R, SN_DSGN_DETRAS_DE_LA_RAIZ_FMT) and R.Contains(LineaDelAviso(SN_DSGN_DETRAS_DE_LA_RAIZ_FMT, NDetras)) and
    not Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM]);
  Check('F9 ...y tree lee la raiz como el IDE', not Fallo(R) and R.Contains('StatusBar1'), Copy(R, 1, 250));
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'StatusBar1', 'prop', 'Height', 'value', '12']);
  Check('F9 ...y set la edita', not Fallo(R) and LeeUno(DFM).Contains('    Height = 12'#13#10), Copy(R, 1, 250));
  // F7
  var Estilos := Jaula + '\estilos';
  CreaCarpeta(Estilos);
  var STY := Estilos + '\e.style';
  var MAL := 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''uno'''#13#10'    Height = ' +
      '10.000000000000000000 Width = 20.000000000000000000'#13#10'  end'#13#10'end'#13#10;
  Escribe(STY, MAL);
  R := Llama('delphi_styles', ['command', 'view', 'path', STY]);
  var NDos := IndexStr('    Height = 10.000000000000000000 Width = 20.000000000000000000', MAL.Split([#13#10])) + 1;
  Check(Format('F7 view de un .style con dos propiedades en una linea: negado (DSGN-160), con su linea (%d)', [NDos]),
    Es(R, SR_DSGN_FORMA_DISTINTA_FMT) and R.Contains(EnLinea(NDos)), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'lint', 'path', STY], 180);
  Check('F7 ...y el lint de estilos lo dice (notInTheIdeShape), no clean', R.Contains('notInTheIdeShape') and
    R.Replace(' ', '').Contains('"clean":false'), Copy(R, 1, 400));
  Escribe(STY, MAL.Replace(' Width = ', #13#10'    Width = '));
  R := Llama('delphi_styles', ['command', 'view', 'path', STY]);
  Check('F7 control: bien escrito, view lo lee', not Fallo(R) and R.Contains('uno') and not Es(R, SR_DSGN_FORMA_DISTINTA_FMT),
    Copy(R, 1, 300));
end;

initialization
  Apunta('forma_del_ide_1202', 'la forma de las lineas por su juez 1202', TFormaDelIde1202);

end.
