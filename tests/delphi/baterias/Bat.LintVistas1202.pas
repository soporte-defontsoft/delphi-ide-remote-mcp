unit Bat.LintVistas1202;

{ El lint y el preview de una VISTA FMX, y el componente sin campo (1.20.2).

  Medido el 18-oct-2026, con la corpus por fin con sus renderizadores: 31 de las
  78 vistas FMX de los Samples (<unidad>.<Vista>.fmx) "no cargaban" - DSGN-038
  "Ancestor for 'X' not found" - y delphi_edit tras un cambio en una vista
  gritaba EDIT-127 "the app dies creating the form - on Android". El IDE carga la
  vista ENCIMA de su maestro (<unidad>.fmx), y lo declara en el .pas del maestro
  con la directiva R '*.<Vista>.fmx'; el renderizador la leia sola. Y el lint de
  un Sample de Embarcadero que compila y corre daba "has no published field"
  como si no cargara: TReader no necesita el campo, solo encontrar la CLASE
  (System.Classes: GetFieldClass, por los campos publicados, o GetClass, por las
  registradas).

    V1 una vista que el .pas del maestro declara: LINT CLEAN (leida sobre el
       maestro; el FontColor obliga a preguntar al lector del IDE)
    V2 su preview la dibuja (Edit1 sale) sin nada ignorado
    V3 control: un 'inherited Fantasma' que el maestro NO tiene sigue siendo un
       aviso (DSGN-038, "Ancestor for 'Fantasma' not found")
    V4 la misma vista con la directiva COMENTADA: leida sin ancestro, DSGN-154
       "no confirmado" con su motivo - nunca "no carga"
    V5 su preview: la nota DSGN-156, no DSGN-114 ("no abrira")
    V6 un ($R) sin argumento delante de la directiva de la vista: CLEAN (el
       primer trozo, por EL troceador de Lsp.Pascal; un Split()[0] leia fuera
       del array y el renderizador caia con un EAccessViolation)
    B1 VCL: Label2 sin campo, con Label1 (un TLabel) con el: ningun aviso
    B2 ...y Memo1 sin campo y sin ningun campo TMemo: el aviso, condicional
       (EClassNotFound si la clase no esta registrada)
    B3 FMX: un TMainMenu y un TComboEdit sin campo ni otro campo de su clase:
       ningun aviso, que sus unidades los registran al ejecutar (hecho R de la
       tabla, RegisterFmxClasses; cuatro Samples salian como que no cargaban)
    G1 un TCalendar de la VCL (Vcl.Samples.Calendar, no estandar: se cargan los
       paquetes del IDE) con su Color: LINT CLEAN. Un paquete FMX activaba el grupo
       de clases de FMX (RegisterFmxClasses) y GetClass daba el TCalendar de FMX:
       "Color does not exist" (100 avisos falsos de la corpus eran esto)
    G2 su preview lo dibuja como control (no sale en nonVisual)
    R1 un modulo de datos .dfm de un proyecto FMX (su .pas lo dice con el grupo
       de clases que escribe el IDE, CLASSGROUP 'FMX.Controls.TControl') con el
       Source y el Destination de un TImageList de FMX: no "no carga" (se
       juzgaba con la VCL: "Property Source does not exist")
    R1b control: el mismo con el grupo de la VCL: el aviso de Source
    R2 una raiz TForm3D (UsingDesignCamera, que su form no tiene): no "no carga"
       (el lector la lee en una form; lo de su clase lo juzga la tabla)
    R2b control: una propiedad que TForm3D no tiene: el aviso
    S1 (si hay Samples) la vista Delphi de ListCollections CLEAN (leida sin su
       ancestro la miden V4/V5; C++ no: este MCP es solo de Delphi)
    S2 el TitlebarPanel de la VCL, con un TActionManager: el lector lo carga y
       LINT CLEAN. Hasta la 1.41 se saltaba "No ActionBand style unit" y un AV de
       vclactnband (al ayudante le faltaba la unidad del estilo): DSGN-154
    S3 el IBX2FDMigration: "InterBase library gds32.dll not found", excepcion que
       NO es suya (el ayudante lo dice por la clase, IGNORED=<de quien>|...: el
       codigo de un componente en este entorno): DSGN-154 con el motivo, no un
       aviso. V3 es su control: un "Ancestor for X not found" SI es del lector y
       sigue siendo aviso
    S4 el ListViewMultiDetailAppearance: su ItemAppearanceClassName es una clase
       del PROYECTO (la registra MultiDetailAppearanceU) que el lector no carga:
       lo saltado bajo ItemAppearanceObjects no se confirma (DSGN-154), no es
       un aviso; y su preview lo dice (DSGN-163) en vez de "no abrira"
    S4b ...y su preview dice lo que el lint: la clase y la propiedad que eligen
       las partes (EL resumen, Lsp.FormRender.ResumenDeIgnoradas; el preview
       solo decia lo que dijo el lector: S2 de la revision del preview, 7-dic-2026)
    (S2-S4, ROJAS contra h1c: salian como avisos del form en el corpus)

  V1, V2 y V4 son ROJAS contra bb246ed (la vista se leia sola); B1 tambien.
  V6, contra el renderizador con el Split()[0]: el AV medido en vivo contra
  produccion el 18-oct-2026, antes y despues de desplegar el troceador.

  De tests\python\test_lint_vistas_1202.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TLintVistas1202 = class(TPrueba)
  strict private
    function Dsg(const Args: array of const; T: Integer = 200): string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLintVistas1202.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLintVistas1202.Dsg(const Args: array of const; T: Integer = 200): string;
begin
  Result := Llama('delphi_designer', Args, T);
end;

procedure TLintVistas1202.Guarda(const Ruta: string; const ElTexto: string);
begin
  Escribe(Ruta, Crlf(ElTexto));
end;

procedure TLintVistas1202.Mide;
begin
  Arranca([], 300);
  var Parcial := TrozoDeFormato(SF_DSGN_LECTOR_SIN_ANCESTRO_FMT, 0);
  Check('preparacion: las tablas del disenador estan', Todos(Tablas(Srv), TablaLista));
  // vistas
  var PF := Jaula + '\fmx';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'PVista', 'dir', PF]);
  Check('preparacion: proyecto FMX', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Maestro := PF + '\UMain.fmx';
  var PAS := PF + '\UMain.pas';
  R := Dsg(['command', 'insert', 'path', Maestro, 'classname', 'TEdit', 'component', 'Edit1']);
  Check('preparacion: Edit1 en el maestro, con su campo', TJson.De(R)['inserted'].Txt = 'Edit1', Copy(R, 1, 200));
  var PasLeido := TextoUtf8(PAS);
  Check('preparacion: el .pas del maestro lleva su R *.fmx', PasLeido.Contains('{$R *.fmx}'), Copy(PasLeido, 1, 300));
  // la vista como la escribe el IDE: la directiva en el .pas y el fichero
  Guarda(PAS, PasLeido.Replace('{$R *.fmx}', '{$R *.fmx}'#10'{$R *.SmXhdpiPh.fmx ANDROID}'));
  var Vista := PF + '\UMain.SmXhdpiPh.fmx';
  var Cuerpo := '''
    inherited FormMain_SmXhdpiPh: TFormMain_SmXhdpiPh
      ClientHeight = 480
      ClientWidth = 320
      DesignerMasterStyle = 0
      inherited Edit1: TEdit
        FontColor = claRed
      end
    %send

    ''';
  Guarda(Vista, Format(Cuerpo, ['']));
  R := Dsg(['command', 'lint', 'path', Vista]);
  Check('V1 una vista que el .pas del maestro declara: LINT CLEAN (leida sobre su maestro)',
    Abre(R, SN_DESIGNER_LINT_OK_FMT) and not R.Contains('Ancestor for'), Copy(R, 1, 400));
  var J := TJson.De(Dsg(['command', 'preview', 'path', Vista, 'inline', False, 'out', Jaula + '\v.png']));
  Check('V2 su preview la dibuja (Edit1) sin nada ignorado', (J['components'].Num >= 1) and not (J['ignored'].Algo),
    Copy(J.Txt, 1, 400));
  Guarda(Vista, Format(Cuerpo, ['  inherited Fantasma: TButton'#10'  end'#10]));
  R := Dsg(['command', 'lint', 'path', Vista]);
  Check('V3 control: un inherited que el maestro NO tiene sigue siendo un aviso (DSGN-038)',
    Abre(R, SN_DESIGNER_LINT_BAD_FMT) and R.Contains('Fantasma'), Copy(R, 1, 400));
  Guarda(Vista, Format(Cuerpo, ['']));
  Guarda(PAS, PasLeido.Replace('{$R *.fmx}', '{$R *.fmx}'#10'// {$R *.SmXhdpiPh.fmx ANDROID}'));
  R := Dsg(['command', 'lint', 'path', Vista]);
  Check('V4 con la directiva COMENTADA: leida sin ancestro, DSGN-154 "no confirmado" (nunca "no carga")',
    Abre(R, SN_DESIGNER_LINT_SIN_LECTOR_FMT) and R.Contains(Parcial) and not Es(R, SN_DESIGNER_LINT_BAD_FMT), Copy(R, 1, 400));
  J := TJson.De(Dsg(['command', 'preview', 'path', Vista, 'inline', False, 'out', Jaula + '\v4.png']));
  Check('V5 su preview: la nota DSGN-156 (leida sin un ancestro), no DSGN-114 ("no abrira")',
    Es(J['ignoredNote'].Txt, SN_DESIGNER_PREVIEW_IGNORADAS_PARCIAL_FMT) and
    not Es(J['ignoredNote'].Txt, SN_DESIGNER_PREVIEW_IGNORADAS), Copy(J.Txt, 1, 400));
  Guarda(PAS, PasLeido.Replace('{$R *.fmx}', '{$R *.fmx}'#10'{$R}'#10'{$R *.SmXhdpiPh.fmx ANDROID}'));
  R := Dsg(['command', 'lint', 'path', Vista]);
  Check('V6 un {$R} vacio delante de la directiva de la vista: LINT CLEAN, sin AV del renderizador',
    Abre(R, SN_DESIGNER_LINT_OK_FMT) and not R.Contains('Access violation'), Copy(R, 1, 400));
  // componente sin campo
  var PV := Jaula + '\vcl';
  R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PCampos', 'dir', PV]);
  Check('preparacion: proyecto VCL', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var DFM := PV + '\UMain.dfm';
  var Pasv := PV + '\UMain.pas';
  var Filas1: TArray<TArray<string>> := [
    ['TLabel', 'Label1'],
    ['TLabel', 'Label2'],
    ['TMemo', 'Memo1']];
  for var Fila in Filas1 do
  begin
    var Clase := Fila[0];
    var Nombre := Fila[1];
    R := Dsg(['command', 'insert', 'path', DFM, 'classname', Clase, 'component', Nombre]);
    Check(Format('preparacion: %s con su campo', [Nombre]), TJson.De(R)['inserted'].Txt = Nombre, Copy(R, 1, 200));
  end;
  var PasvLeido := TextoUtf8(Pasv);
  var Sin := TRegEx.Replace(PasvLeido, '(?m)^\s*(Label2: TLabel|Memo1: TMemo);\r?\n', '');
  Check('preparacion: Label2 y Memo1 sin campo (Label1 lo conserva)', not Sin.Contains('Label2: TLabel') and
    not Sin.Contains('Memo1: TMemo') and Sin.Contains('Label1: TLabel'), Copy(Sin, 1, 500));
  Guarda(Pasv, Sin);
  R := Dsg(['command', 'lint', 'path', DFM]);
  Check('B1 Label2 sin campo, con otro campo TLabel en la clase: ningun aviso suyo (el lint contesto, con el de Memo1)',
    not R.Contains('Label2') and Es(R, SN_DESIGNER_LINT_BAD_FMT), Copy(R, 1, 500));
  Check('B2 Memo1 sin campo y sin ningun campo TMemo: el aviso, que dice cuando carga (EClassNotFound)',
    Abre(R, SN_DESIGNER_LINT_BAD_FMT) and R.Contains('Memo1') and R.Contains('EClassNotFound'), Copy(R, 1, 500));
  // B3: lo mismo en FMX con clases que su unidad registra al ejecutar (FMX.Menus, FMX.ComboEdit: RegisterFmxClasses): TReader
  // las crea sin campo
  var PRG := Jaula + '\registradas';
  CreaCarpeta(PRG);
  Guarda(PRG + '\UReg.pas', '''
    unit UReg;

    interface

    uses
      System.SysUtils, System.Classes, FMX.Types, FMX.Controls, FMX.Forms,
      FMX.Menus, FMX.Edit, FMX.ComboEdit;

    type
      TFormReg = class(TForm)
      private
      public
      end;

    var
      FormReg: TFormReg;

    implementation

    {$R *.fmx}

    end.

    ''');
  Guarda(PRG + '\UReg.fmx', '''
    object FormReg: TFormReg
      Left = 0
      Top = 0
      Caption = 'Reg'
      ClientHeight = 300
      ClientWidth = 400
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object MainMenu1: TMainMenu
      end
      object ComboEdit1: TComboEdit
        Position.X = 40.000000000000000000
        Position.Y = 40.000000000000000000
      end
    end

    ''');
  R := Dsg(['command', 'lint', 'path', PRG + '\UReg.fmx']);
  Check('B3 FMX: MainMenu1 y ComboEdit1 sin campo, con sus clases registradas al ejecutar: LINT CLEAN',
    not R.Contains('MainMenu1') and not R.Contains('ComboEdit1') and Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 500));
  // grupos de clases de la RTL (VCL/FMX)
  var PGR := Jaula + '\grupos';
  R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PGrupos', 'dir', PGR]);
  Check('preparacion: proyecto VCL de grupos', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Dfmg := PGR + '\UMain.dfm';
  R := Dsg(['command', 'insert', 'path', Dfmg, 'classname', 'TCalendar', 'component', 'Calendar1']);
  Check('preparacion: Calendar1, un TCalendar de la VCL, con su campo', TJson.De(R)['inserted'].Txt = 'Calendar1',
    Copy(R, 1, 200));
  R := Dsg(['command', 'set', 'path', Dfmg, 'component', 'Calendar1', 'prop', 'Color', 'value', 'clInfoBk']);
  Check('preparacion: su Color (la tabla VCL lo publica)', not Fallo(R) and Texto(Dfmg).Contains('clInfoBk'), Copy(R, 1, 200));
  R := Dsg(['command', 'lint', 'path', Dfmg]);
  Check('G1 un TCalendar de la VCL con su Color: LINT CLEAN (no el TCalendar de FMX)', Abre(R, SN_DESIGNER_LINT_OK_FMT) and
    not R.Contains('does not exist'), Copy(R, 1, 400));
  J := TJson.De(Dsg(['command', 'preview', 'path', Dfmg, 'inline', False, 'out', Jaula + '\g.png']));
  Check('G2 su preview lo dibuja como control (no sale en nonVisual) sin nada ignorado', J['components'].Algo and
    not (J['ignored'].Algo) and not Alguno(J['nonVisual'].Lista, function(const N: TJson): Boolean
begin
  Result := (N['name'].Txt = 'Calendar1');
end), Copy(J.Txt, 1, 400));
  // raices que no son una form (1.20.2)
  var PR := Jaula + '\raices';
  CreaCarpeta(PR);
  var PASDM := '''
    unit UDm;

    interface

    uses
      System.SysUtils, System.Classes, System.ImageList, FMX.ImgList;

    type
      TDm = class(TDataModule)
        ImageList1: TImageList;
      end;

    var
      Dm: TDm;

    implementation

    {%%CLASSGROUP '%s'}

    {$R *.dfm}

    end.

    ''';
  var DFMDM := '''
    object Dm: TDm
      Height = 150
      Width = 215
      object ImageList1: TImageList
        Source = <>
        Destination = <>
        Left = 40
        Top = 24
      end
    end

    ''';
  Guarda(PR + '\UDm.pas', Format(PASDM, ['FMX.Controls.TControl']));
  Guarda(PR + '\UDm.dfm', DFMDM);
  R := Dsg(['command', 'lint', 'path', PR + '\UDm.dfm']);
  // un lint que contesta (revisor de baterias de la 1.27)
  Check('R1 un modulo de datos .dfm de un proyecto FMX (su CLASSGROUP): Source/Destination de FMX, no "no carga"',
    not Fallo(R) and not Es(R, SN_DESIGNER_LINT_BAD_FMT) and not R.Contains('Source'), Copy(R, 1, 400));
  Guarda(PR + '\UDm.pas', Format(PASDM, ['Vcl.Controls.TControl']));
  R := Dsg(['command', 'lint', 'path', PR + '\UDm.dfm']);
  Check('R1b control: el mismo con el grupo de la VCL: el aviso de Source (el marco lo dice la marca)',
    Es(R, SN_DESIGNER_LINT_BAD_FMT) and R.Contains('Source'), Copy(R, 1, 400));
  var PAS3D := '''
    unit UTresD;

    interface

    uses
      System.SysUtils, System.Classes, FMX.Types, FMX.Controls, FMX.Forms3D, FMX.Types3D;

    type
      TFormTresD = class(TForm3D)
        Timer1: TTimer;
      end;

    var
      FormTresD: TFormTresD;

    implementation

    {$R *.fmx}

    end.

    ''';
  // Left/Top de un no visual: guardados por codigo, la tabla no los juzga y se pregunta al lector (sin el, R2 pasaba tambien
  // contra el servidor de antes: no media nada)
  var FMX3D := '''
    object FormTresD: TFormTresD
      Left = 0
      Top = 0
      Caption = 'Tres D'
      ClientHeight = 200
      ClientWidth = 300
      UsingDesignCamera = False
    %s  FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      object Timer1: TTimer
        Left = 24
        Top = 16
      end
    end

    ''';
  Guarda(PR + '\UTresD.pas', PAS3D);
  Guarda(PR + '\UTresD.fmx', Format(FMX3D, ['']));
  R := Dsg(['command', 'lint', 'path', PR + '\UTresD.fmx']);
  // un lint que contesta (revisor de baterias de la 1.27)
  Check('R2 una raiz TForm3D (UsingDesignCamera, que su form no tiene): no "no carga"', not Fallo(R) and
    not Es(R, SN_DESIGNER_LINT_BAD_FMT), Copy(R, 1, 400));
  Guarda(PR + '\UTresD.fmx', Format(FMX3D, ['  Colorr = claBlack'#10]));
  R := Dsg(['command', 'lint', 'path', PR + '\UTresD.fmx']);
  Check('R2b control: una propiedad que TForm3D no tiene sigue siendo un aviso', Es(R, SN_DESIGNER_LINT_BAD_FMT) and
    R.Contains('Colorr'), Copy(R, 1, 400));
  // Samples, si los hay
  var SAM := VariableDeRsvars(Srv, 'BDSCOMMONDIR') + '\Samples';
  var DEL := SAM + '\Object Pascal\Multi-Device Samples\User ' +
      'Interface\ListCollections\ListExpressionsSampleFormUnit1.SmXhdpiPh.fmx';
  if TFile.Exists(DEL) then
  begin
    R := Dsg(['command', 'lint', 'path', DEL]);
    Check('S1 la vista Delphi de un Sample (ListCollections): LINT CLEAN', Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
  end
  else
    Writeln('NOTA: S1 no se mide: no estan los Samples de esta instalacion');
  // lo que el lector dice de un Sample y NO es del fichero: se copia el proyecto entero a la jaula (el lint lee el .pas de al
  // lado)
  var Filas2: TArray<TArray<string>> := [
    ['S2', 'Object Pascal\VCL\Titlebar\TitlebarPanel', 'Main.dfm', ''],
    ['S3', 'Object Pascal\Database\FireDAC\Tool\reFind\IBX2FDMigration\Demo', 'DataMod.dfm', 'gds32'],
    ['S4', 'Object Pascal\Multi-Device Samples\User Interface\ListView\ListViewMultiDetailAppearance',
      'MultiDetailMainFormU.fmx', 'TMultiDetailItemAppearance']];
  for var Fila in Filas2 do
  begin
    var Clave := Fila[0];
    var Dir := Fila[1];
    var Form := Fila[2];
    var Pista := Fila[3];
    var Origen := SAM + '\' + Dir;
    if not TFile.Exists(Origen + '\' + Form) then
    begin
      Writeln(Format('NOTA: %s no se mide: no esta %s', [Clave, Dir + '\' + Form]));
      Continue;
    end;
    var Destino := Jaula + '\' + Clave;
    TDirectory.Copy(Origen, Destino);
    R := Dsg(['command', 'lint', 'path', Destino + '\' + Form], 300);
    if Clave = 'S2' then
    begin
      Check('S2 Main.dfm, con un TActionManager: el lector lo carga, LINT CLEAN. ROJO contra 1.40.0',
        Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 500));
      Continue;
    end;
    Check(Format('%s %s: lo que el lector dijo no es del fichero (%s): DSGN-154 con el motivo, no un aviso',
      [Clave, Form, Pista]), Abre(R, SN_DESIGNER_LINT_SIN_LECTOR_FMT) and R.Contains(Pista) and
      not Es(R, SN_DESIGNER_LINT_BAD_FMT), Copy(R, 1, 500));
    if Clave = 'S4' then
    begin
      J := TJson.De(Dsg(['command', 'preview', 'path', Destino + '\' + Form, 'inline', False, 'out', Jaula + '\s4.png'], 300));
      Check('S4 su preview: DSGN-163 (no confirmado), no DSGN-114 ("no abrira")',
        Es(J['ignoredUnconfirmedNote'].Txt, SN_DESIGNER_PREVIEW_IGNORADAS_NO_CONFIRMADAS_FMT) and
        not Es(J['ignoredNote'].Txt, SN_DESIGNER_PREVIEW_IGNORADAS), Copy(J.Txt, 1, 500));
      var Nota := J['ignoredUnconfirmedNote'];
      Check('S4b ...y dice lo que el lint: la clase y la propiedad que eligen las partes (TMultiDetailItemAppearance, ' +
          'ItemAppearanceClassName). ROJO contra e109b1cd', Nota.Trae(Pista) and Nota.Trae('ItemAppearanceClassName') and
        R.Contains(Pista), Dice([Copy(Nota.Txt, 1, 600), Copy(R, 1, 300)]));
    end;
  end;
end;

initialization
  Apunta('lint_vistas_1202', 'lint de vistas y campos 1202', TLintVistas1202);

end.
