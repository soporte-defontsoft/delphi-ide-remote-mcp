unit Bat.NoSeAbriria141;

{ 1.41: el disenador no deja escrito un form que ni el IDE abre ni un programa crea.

  Cuatro fallos encontrados el 1-ene-2027 con operaciones al azar sobre los ejemplos del IDE y con la paleta entera:

    1. insert le escribia Position.X y Position.Y, que esa clase no publica: "Property Position.X does not exist" al crear
       el form (medido con un programa). La respuesta lo decia en su lint, y lo escribia igual.
    2. El lector del IDE no cargaba lo propuesto (un TargetControl dentro del propio TMultiView), y se tomaba por "no
       contesta": se escribia, con ok y con la frase dentro de una nota de otra cosa. Por seis puertas.
    3. insert de un TActionManager (VCL) no ponia en el uses la unidad de su estilo, que el IDE si pone: el programa
       compilaba y reventaba al crear el form (una violacion de acceso leyendo StyleName).
    4. lint avisaba, y set lo negaba, de una subpropiedad que dos descendientes publican con tipos distintos: cogia el
       primero (EnhancedCode de una respuesta de Indy: un texto en POP3, un objeto en SMTP).

      I1 insert de un TMultiView: sin Position, sin avisos de lint, y el lector del IDE lo carga entero
      I2 control: un TPanel si lleva su sitio
      N1..N5 set parent= de su TargetControl dentro de el, set TargetControl= de uno de dentro, de el mismo, por props y por
         items: DSGN-289 con lo que dijo el lector, y el form y su unidad como estaban
      C1 control: mover ese mismo control a otro sitio se escribe
      C2 control: en un form que YA no cargaba, un set de otra cosa no se niega por ello
      A1 insert de un TActionManager: la unidad de su estilo, en el uses, y el lector del IDE lo carga
      A2 ...y un TActionToolBar suelto, que tambien la necesita
      A3 control: un TActionList no la pide
      T1 un TActionManager con otro estilo de los de Delphi (XP Style): un set de otra cosa lo conserva, y lint limpio; T2
         ...y set StyleName lo pone
      T3 ...con uno que esta instalacion no tiene (Ribbon - Luna): se conserva, y el lint lo dice (DSGN-154). El arreglo
         de A1 traia uno solo, y el lector lo ponia en lugar de cualquier otro, callando (segundo lector de la 1.41)
      E1 insert de un TIdSMTPServer: lo que escribe el IDE pasa el lint; E2 ...y set pone su EnhancedCode.Subject
      E3 control: una subpropiedad que no publica ninguno se sigue negando (DSGN-087)

  Rojo contra la 1.40.0: A1, A2, T1 (el lint), E1, E2, I1, N1, N2, N3, N4, N5 (y, por la Position de I1, los que miran si el form carga entero).

  De tests\python\test_no_se_abriria_141.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TNoSeAbriria141 = class(TPrueba)
  strict private
    FForm: string;
    FSano, FSuUnidad: string;
    function Disena(const AOrden: string; const AMas: array of const): string;
    function Carga: Boolean;
    function ComoEstaba: Boolean;
    procedure Vuelve(const AForm: string);
    procedure SeNiega(const ALetra, AQue: string; const AMas: array of const);
    procedure DeAccion(const ALetra, AClase: string; APide: Boolean);
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TNoSeAbriria141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TNoSeAbriria141.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TNoSeAbriria141.Disena(const AOrden: string; const AMas: array of const): string;
begin
  var A := Obj(['command', AOrden, 'path', FForm]);
  Anade(A, AMas);
  Result := Llama('delphi_designer', A, 300);
end;

{ El lector del IDE carga el form entero: ni se para ni se salta nada. }
function TNoSeAbriria141.Carga: Boolean;
begin
  var J := TJson.De(Disena('preview', []));
  Result := J['fidelity'].Hay and not J['ignored'].Algo;
end;

function TNoSeAbriria141.ComoEstaba: Boolean;
begin
  Result := (Crudo(FForm) = FSano) and (Crudo(ChangeFileExt(FForm, '.pas')) = FSuUnidad);
end;

procedure TNoSeAbriria141.Vuelve(const AForm: string);
begin
  EscribeCrudo(FForm, AForm);
  EscribeCrudo(ChangeFileExt(FForm, '.pas'), FSuUnidad);
end;

procedure TNoSeAbriria141.SeNiega(const ALetra, AQue: string; const AMas: array of const);
begin
  var R := Disena('set', AMas);
  Check(Format('%s %s: DSGN-289 con lo que dijo el lector, y nada escrito. ROJO contra 1.40.0', [ALetra, AQue]),
    Es(R, SR_DESIGNER_YA_NO_SE_ABRIRIA_FMT) and R.Contains('TMultiView') and ComoEstaba, Copy(R, 1, 500));
  Vuelve(FSano);
end;

{ Una clase de acciones, sola en un proyecto suyo: si pide la unidad del estilo de las ActionBand. }
procedure TNoSeAbriria141.DeAccion(const ALetra, AClase: string; APide: Boolean);
begin
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', Jaula + '\' + AClase]);
  FForm := Jaula + '\' + AClase + '\UMain.dfm';
  var R := Disena('insert', ['classname', AClase, 'component', 'Uno']);
  Check(Format('%s insert de un %s: %s, y carga%s', [ALetra, AClase, (if APide then 'la unidad de su estilo en el uses' else 'sin ella'),
    (if APide then '. ROJO contra 1.40.0' else '')]), (TJson.De(R)['inserted'].Txt = 'Uno') and
    (Crudo(ChangeFileExt(FForm, '.pas')).Contains('Vcl.PlatformDefaultStyleActnCtrls') = APide) and Carga, Copy(R, 1, 500));
end;

procedure TNoSeAbriria141.Mide;
begin
  Arranca([], 300);
  for var Marco in ['vcl', 'fmx'] do
  begin
    var Tabla := EsperaTabla(Srv, Marco);
    Check(Format('fixture: tabla del disenador %s lista', [Marco]), TablaLista(Tabla), Copy(Tabla, 1, 200));
  end;
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', Jaula + '\app']);
  FForm := Jaula + '\app\UMain.fmx';
  Check('fixture: el proyecto nace', Existe(FForm), Copy(R, 1, 200));
  R := Disena('insert', ['classname', 'TMultiView', 'component', 'Menu']);
  var J := TJson.De(R);
  Check('I1 insert de un TMultiView: sin la Position que no publica, sin avisos, y el IDE lo carga entero. ROJO contra 1.40.0',
    (J['inserted'].Txt = 'Menu') and not J['lint'].Algo and not Crudo(FForm).Contains('Position') and Carga, Copy(R, 1, 400));
  R := Disena('insert', ['classname', 'TPanel', 'component', 'Panel']);
  Check('I2 control: un TPanel lleva su sitio', Crudo(FForm).Contains('Position.X = 10') and Carga, Copy(R, 1, 300));
  R := Disena('insert', ['items', Lista([Obj(['classname', 'TLayout', 'component', 'Fondo']),
    Obj(['classname', 'TLayout', 'component', 'Otro']), Obj(['classname', 'TToolBar', 'component', 'Barra', 'parent', 'Menu'])])]);
  R := R + Disena('set', ['component', 'Menu', 'prop', 'TargetControl', 'value', 'Fondo']);
  FSano := Crudo(FForm);
  FSuUnidad := Crudo(ChangeFileExt(FForm, '.pas'));
  Check('fixture: el menu con su TargetControl fuera, y el form carga', FSano.Contains('TargetControl = Fondo') and Carga,
    Copy(R, 1, 300));
  SeNiega('N1', 'set parent= de su TargetControl dentro de el', ['component', 'Fondo', 'parent', 'Barra']);
  SeNiega('N2', 'TargetControl = uno de dentro', ['component', 'Menu', 'prop', 'TargetControl', 'value', 'Barra']);
  SeNiega('N3', 'TargetControl = el mismo', ['component', 'Menu', 'prop', 'TargetControl', 'value', 'Menu']);
  SeNiega('N4', 'lo mismo por props', ['component', 'Menu', 'props', 'TargetControl=Barra;Tag=3']);
  SeNiega('N5', '...y por items', ['items', Lista([Obj(['component', 'Menu', 'prop', 'TargetControl', 'value', 'Barra']),
    Obj(['component', 'Panel', 'prop', 'Tag', 'value', '3'])])]);
  R := Disena('set', ['component', 'Fondo', 'parent', 'Otro']);
  Check('C1 control: el mismo control, a otro sitio: escrito, y carga',
    (TJson.De(R)['moved'].Txt = 'Fondo') and (Crudo(FForm) <> FSano) and Carga, Copy(R, 1, 300));
  Vuelve(FSano.Replace('TargetControl = Fondo', 'TargetControl = Barra'));
  Check('fixture: un form que ya no carga', not Carga);
  R := Disena('set', ['component', 'Panel', 'prop', 'Tag', 'value', '7']);
  Check('C2 control: en un form que ya no cargaba, un set de otra cosa se escribe', Crudo(FForm).Contains('Tag = 7'), Copy(R, 1, 400));
  DeAccion('A1', 'TActionManager', True);
  DeAccion('A2', 'TActionToolBar', True);
  DeAccion('A3 control:', 'TActionList', False);
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', Jaula + '\estilos']);
  FForm := Jaula + '\estilos\UMain.dfm';
  Disena('insert', ['classname', 'TActionManager', 'component', 'Acciones']);
  var ConEl := Crudo(FForm);
  var L: string;
  for var Estilo in ['XP Style', 'Ribbon - Luna'] do
  begin
    var Suyo := Estilo = 'XP Style';
    var Letra := (if Suyo then 'T1' else 'T3');
    var SuLinea := 'StyleName = ''' + Estilo + '''';
    EscribeCrudo(FForm, ConEl.Replace('StyleName = ''Platform Default''', SuLinea));
    var Habia := Crudo(FForm).Contains(SuLinea);
    L := Disena('lint', []);
    R := Disena('set', ['component', 'Acciones', 'prop', 'Left', 'value', '99']);
    Check(Format('%s un TActionManager con el estilo ''%s'': set de otra cosa lo conserva', [Letra, Estilo]), Habia and
      Crudo(FForm).Contains(SuLinea) and Crudo(FForm).Contains('Left = 99'), Copy(R, 1, 500));
    Check(Format('%s ...y el lint: %s', [Letra, (if Suyo then 'limpio. ROJO contra 1.40.0' else 'que no esta, sin darlo por bueno')]),
      (if Suyo then Abre(L, SN_DESIGNER_LINT_OK_FMT) else Abre(L, SN_DESIGNER_LINT_SIN_LECTOR_FMT) and L.Contains(Estilo)), Copy(L, 1, 500));
  end;
  EscribeCrudo(FForm, ConEl);
  R := Disena('set', ['component', 'Acciones', 'prop', 'StyleName', 'value', '''XP Style''']);
  Check('T2 set StyleName a otro de los de Delphi: escrito', Crudo(FForm).Contains('StyleName = ''XP Style''') and Carga, Copy(R, 1, 500));
  R := Disena('insert', ['classname', 'TIdSMTPServer', 'component', 'Correo']);
  L := Disena('lint', []);
  Check('E1 insert de un TIdSMTPServer: lo que escribe el IDE pasa el lint. ROJO contra 1.40.0', (TJson.De(R)['inserted'].Txt = 'Correo') and
    Crudo(FForm).Contains('EnhancedCode.Subject = 5') and Abre(L, SN_DESIGNER_LINT_OK_FMT), Copy(L, 1, 500));
  R := Disena('set', ['component', 'Correo', 'prop', 'ReplyUnknownCommand.EnhancedCode.Subject', 'value', '7']);
  Check('E2 ...y set lo cambia. ROJO contra 1.40.0', Crudo(FForm).Contains('EnhancedCode.Subject = 7') and Carga, Copy(R, 1, 400));
  R := Disena('set', ['component', 'Correo', 'prop', 'ReplyUnknownCommand.NoExiste', 'value', '7']);
  Check('E3 control: lo que no publica ninguno, negado', Es(R, SR_DESIGNER_SET_INVALIDO_FMT), Copy(R, 1, 400));
end;

initialization
  Apunta('no_se_abriria_141', 'no se abriria 1.41', TNoSeAbriria141);

end.
