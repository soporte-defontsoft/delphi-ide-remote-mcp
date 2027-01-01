unit Bat.VistaFmx1231;

{ 1.23.1 (V122) - an FMX view (<unit>.<View>.fmx) is a form of its MASTER's
  unit, as the IDE writes it: the master's .pas declares it with
  ($R *.<View>.fmx ...), and its root is a class the IDE makes up
  (inherited FormMain_Windows: TFormMain_Windows, as in the Samples). The
  server looked for <unit>.<View>.pas and judged the view against that made-up
  class. Measured on 28-oct-2026 against the build of V121 (a9d6e81):

    V1 check-binding of a view: DSGN-023 (no UMain.Windows.pas); now it is
       judged against the master's class, TFormMain, and comes out clean
    V2 insert into a view: DSGN-076 ("has the name of the form file"); now the
       component lands in the view and its field in TFormMain, in UMain.pas
    V3 moving UMain.pas alone warned only about UMain.fmx; now also about the
       view it declares (FILE-051)
    V4 control: a form whose name has a dot but that no unit declares
       (UMain.Copia.fmx) is still a form of its own name: DSGN-023

  V1-V3 are RED against the build before (pass its exe as argument); V4 is
  green with both. The judge is the directive (Lsp.DesignerForma.VistasDeUnidad,
  the same one the renderer reads the view with).

  De tests\python\test_vista_fmx_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TVistaFmx1231 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TVistaFmx1231.SitioDelExe: string;
begin
  Result := '';
end;

function TVistaFmx1231.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TVistaFmx1231.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var D := Base + '\vis';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Vis', 'dir', D]);
  Check('preparacion: el FMX', not Fallo(R), Copy(R, 1, 200));
  var PAS_2 := D + '\UMain.pas';
  var Vista_2 := D + '\UMain.Windows.fmx';
  var Copia := D + '\UMain.Copia.fmx';
  // la directiva de la vista en la unidad del maestro y la vista, como las escribe el IDE
  var T := TalCual(PAS_2);
  Check('preparacion: la unidad tiene su {$R *.fmx}', T.Contains('{$R *.fmx}'), Copy(T, 1, 300));
  T := StringReplace(T, '{$R *.fmx}', '{$R *.fmx}'#13#10'{$R *.Windows.fmx MSWINDOWS}', []);
  EscribeCrudo(PAS_2, 'ï»¿' + AUtf8(T));
  
  var Ruta := Vista_2;
  var Raiz := 'FormMain_Windows: TFormMain_Windows';
  EscribeCrudo(Ruta, 'ï»¿' + AUtf8(Format('inherited %s'#13#10'  DesignerMasterStyle = 0'#13#10'end'#13#10, [Raiz])));
  Ruta := Copia;
  Raiz := 'FormMain_Copia: TFormMain_Copia';
  EscribeCrudo(Ruta, 'ï»¿' + AUtf8(Format('inherited %s'#13#10'  DesignerMasterStyle = 0'#13#10'end'#13#10, [Raiz])));
  // V1
  var J := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', Vista_2]));
  Check('V1 check-binding de la vista: contra la clase del maestro (TFormMain), limpio', (J['class'].Txt = 'TFormMain') and
    J['clean'].Si, Copy(J.Txt, 1, 300));
  // V2
  R := Llama('delphi_designer', ['command', 'insert', 'path', Vista_2, 'classname', 'TRectangle', 'component', 'RectVista']);
  var Vista := TalCual(Vista_2);
  var Pas := TalCual(PAS_2);
  var Clase := Pas.Substring(Pas.IndexOf('TFormMain = class'), Pas.IndexOf('private') - (Pas.IndexOf('TFormMain = class')));
  Check('V2 insert en la vista: el bloque en la vista y el campo en TFormMain (UMain.pas)', not Fallo(R) and
    Vista.Contains('object RectVista: TRectangle') and Clase.Contains('RectVista: TRectangle;'),
    Dice([Copy(R, 1, 200), Clase]));
  // V4 (antes de mover: el maestro, presente)
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', Copia]);
  Check('V4 control: un form con punto que ninguna unidad declara sigue buscando la suya (DSGN-023)',
    Abre(R, SR_DESIGNER_NO_UNIT_FMT), Copy(R, 1, 200));
  // V3
  var Otra := Base + '\otra';
  R := Llama('delphi_move', ['path', PAS_2, 'dest', Otra + '\UMain.pas']);
  var Avisos := LosQue(Lineas(R), function(const L: string): Boolean
begin
  Result := Abre(L, SN_FILE_PAR_PARTIDO_FMT);
end);
  Check('V3 mover UMain.pas solo avisa tambien de la vista que declara (UMain.Windows.fmx)',
    Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('UMain.Windows.fmx');
end) and Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('UMain.fmx');
end), Copy(R, 1, 600));
  Cierra(Srv);
end;

initialization
  Apunta('vista_fmx_1231', 'vista-fmx-1231 battery', TVistaFmx1231);

end.
