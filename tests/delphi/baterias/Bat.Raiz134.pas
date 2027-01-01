unit Bat.Raiz134;

{ 1.34 (C4, informe de campo de un agente, 13-dic-2026): renombrar la RAIZ de un form o de un frame - su
  Name y su clase - lo negaban las dos tools (DSGN-085 en delphi_designer set prop=Name, RENAME-019 en
  delphi_rename_symbol) y lo mandaban al IDE. Medido con David en el IDE (14-dic): el Object Inspector cambia
  POR TEXTO la cabecera, la clase, los prefijos de sus metodos, la variable global, el comentario y el
  CreateForm del .dpr y el <Form> del .dproj, y deja SIN COMPILAR el resto de su unidad, las demas y el form
  que incrusta el frame (que al abrirlo, con Ignore y guardar, lo pierde). Ahora el form se renombra entero:
  el formato del IDE + cada referencia confirmada por el motor + las cabeceras de los forms que lo incrustan.

    R1 designer set prop=Name sobre la raiz de un frame incrustado: cada linea como la del IDE, y las demas
       referencias (su unidad, la del form que lo incrusta, una unidad suelta); el comentario intacto
    R2 el proyecto compila y el form que incrusta el frame se sigue leyendo (lint, el parser del IDE)
    R3 una cadena que nombra la clase (FindClass('TForm2')) o el Name ('Form2', la del manejador del form
       medido con el IDE) bloquea, como en un rename, y dice donde: nada escrito
    R4 rename_symbol sobre la variable de un form autocreado, preview: nada escrito, la nota, y el Caption
       igual al Name se queda (designerKept: el IDE de FMX tampoco lo cambia)
    R5 ...apply: la variable, el CreateForm EN SU SITIO (la principal sigue primera), los usos en otras
       unidades; compila
    R6 la clase nueva sin T: RENAME-025, nada escrito
    R7 un componente que ya se llama asi: RENAME-027, nada escrito
    R8 VCL con la clase SIN convencion (FormMain: TPrincipal): rename_symbol sobre la clase da T + Name, y la
       variable, que se llama como el Name, tambien; el IDE la dejaba y el proyecto no compilaba
    R9 un .dfm binario: RENAME-026, nada escrito

  De tests\python\test_raiz_134.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, System.JSON, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  FRAME_PAS = '''
    unit UFrameVenta;

    interface

    uses
      System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
      FMX.Types, FMX.Graphics, FMX.Controls, FMX.Forms, FMX.Dialogs, FMX.StdCtrls;

    type
      TDocumentoVentaFrame = class(TFrame)
        Button1: TButton;
        procedure Button1Click(Sender: TObject);
      private
      public
        class function Crea(AOwner: TComponent): TDocumentoVentaFrame;
      end;

    implementation

    {$R *.fmx}

    procedure TDocumentoVentaFrame.Button1Click(Sender: TObject);
    begin
      Button1.Text := ClassName; // TDocumentoVentaFrame en un comentario
    end;

    class function TDocumentoVentaFrame.Crea(AOwner: TComponent): TDocumentoVentaFrame;
    begin
      Result := TDocumentoVentaFrame.Create(AOwner);
    end;

    initialization
      RegisterClass(TDocumentoVentaFrame);

    end.

    ''';
  FRAME_FMX = '''
    object DocumentoVentaFrame: TDocumentoVentaFrame
      Size.Width = 320.000000000000000000
      Size.Height = 240.000000000000000000
      Size.PlatformDefault = False
      object Button1: TButton
        Position.X = 10.000000000000000000
        Position.Y = 10.000000000000000000
        TabOrder = 0
        Text = 'Button1'
        OnClick = Button1Click
      end
    end

    ''';
  FORM2_FMX = '''
    object Form2: TForm2
      Left = 0
      Top = 0
      Caption = 'Form2'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object Button1: TButton
        Position.X = 10.000000000000000000
        Position.Y = 10.000000000000000000
        TabOrder = 0
        Text = 'Button1'
        OnClick = Button1Click
      end
    end

    ''';
  MAIN_PAS = '''
    unit UMain;

    interface

    uses
      System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
      FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, UFrameVenta;

    type
      TFormMain = class(TForm)
        FrameVenta1: TDocumentoVentaFrame;
      private
      public
        procedure Abre;
      end;

    var
      FormMain: TFormMain;

    implementation

    uses
      UForm2;

    {$R *.fmx}

    procedure TFormMain.Abre;
    var
      F: TDocumentoVentaFrame;
    begin
      F := TDocumentoVentaFrame.Crea(Self);
      F.Parent := Self;
      Form2.Show;
    end;

    end.

    ''';
  MAIN_FMX = '''
    object FormMain: TFormMain
      Left = 0
      Top = 0
      Caption = 'FormMain'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      inline FrameVenta1: TDocumentoVentaFrame
        Position.X = 10.000000000000000000
        Position.Y = 10.000000000000000000
        TabOrder = 1
      end
    end

    ''';
  USA_PAS = '''
    unit UUsa;

    interface

    uses
      System.Classes, UFrameVenta;

    function NuevoFrame(AOwner: TComponent): TDocumentoVentaFrame;
    procedure MuestraForm2;

    implementation

    uses
      UForm2;

    function NuevoFrame(AOwner: TComponent): TDocumentoVentaFrame;
    begin
      Result := TDocumentoVentaFrame.Crea(AOwner);
    end;

    procedure MuestraForm2;
    begin
      Form2.Show;
    end;

    end.

    ''';

type
  TRaiz134 = class(TPrueba)
  strict private
    BOM: string;
    procedure Guarda(const P: string; const ElTexto: string);
    function Huellas: string;
    procedure Posicion(out ASale1: Integer; out ASale2: Integer; const P: string; const Linea: string);
    function BytesIntactos(const P: TJson): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRaiz134.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Como los deja delphi_create: un fuente en UTF-8 con BOM, un form ASCII SIN BOM (O1 de la 1.34: como lo guarda el IDE), y CRLF. (B4 del revisor de baterias de la 1.34: los forms iban con BOM y nadie media que el renombrado deje sin BOM uno que no lo tenia) }
procedure TRaiz134.Guarda(const P: string; const ElTexto: string);
begin
  var Datos := AUtf8(ElTexto.Replace(#10, #13#10));
  EscribeCrudo(P, IfThen(P.EndsWith('.fmx') or P.EndsWith('.dfm'), Datos, BOM + Datos));
end;

function TRaiz134.Huellas: string;
begin
  var Sale := TJSONObject.Create;
  for var F in Debajo(Jaula) do
    if MatchStr(ExtractFileExt(F), ['.pas', '.dpr', '.dfm', '.fmx', '.dproj']) and not TRegEx.IsMatch(F.Substring(Length(Jaula)),
      '\\(' + TRegEx.Escape(PAPELERA) + '|Win32|Win64|__history|__recovery)\\') then
      Anade(Sale, [F, HuellaDe(F)]);
  Result := EnJson(Sale);
end;

{ La linea 0-based de 'linea' (entera, sin sangria) y la columna de su primer caracter. }
procedure TRaiz134.Posicion(out ASale1: Integer; out ASale2: Integer; const P: string; const Linea: string);
begin
  var Todos3 := TalCual(P).Split([#13#10]);
  for var I := 0 to High(Todos3) do
  begin
    var L := Todos3[I];
    if L.Trim = Linea then
    begin
      ASale1 := I;
      ASale2 := Length(L) - Length(L.TrimLeft);
      Exit;
    end;
  end;
  raise EBateria.Create(Format('no esta %s en %s', [Repr(Linea), P]));
end;

function TRaiz134.BytesIntactos(const P: TJson): Boolean;
var
  ComoNacio: Boolean;
begin
  var B := Crudo(P.Txt);
  if P.Txt.EndsWith('.fmx') or P.Txt.EndsWith('.dfm') then
  begin
    ComoNacio := not B.StartsWith(BOM) and EsAscii(B);
  end
  else
    ComoNacio := B.StartsWith(BOM);
  Result := ComoNacio and not B.Replace(#13#10, '').Contains(#10);
end;

procedure TRaiz134.Mide;
begin
  // to-binary (R9) va por el ayudante
  var FMX := Jaula + '\Fmx';
  var VCL := Jaula + '\Vcl';
  BOM := 'ï»¿';
  var Form2PAS := '''
    unit UForm2;

    interface

    uses
      System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
      FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls;

    type
      TForm2 = class(TForm)
        Button1: TButton;
        procedure Button1Click(Sender: TObject);
      private
      public
      end;

    var
      Form2: TForm2;

    implementation

    {$R *.fmx}

    procedure TForm2.Button1Click(Sender: TObject);
    begin
      Form2.Caption := 'Form2';
    end;

    end.

    ''';
  Arranca([], 300);
  // el proyecto FMX, nacido por las tools y con los fuentes medidos con el IDE
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'RaizApp', 'dir', FMX]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var DPR := FMX + '\RaizApp.dpr';
  var Dproj := FMX + '\RaizApp.dproj';
  R := Llama('delphi_create', ['kind', 'frame-fmx', 'name', 'UFrameVenta', 'formname', 'DocumentoVentaFrame', 'project',
    Dproj]);
  Exige(not Fallo(R), R);
  R := Llama('delphi_create', ['kind', 'form-fmx', 'name', 'UForm2', 'formname', 'Form2', 'project', Dproj]);
  Exige(not Fallo(R), R);
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UUsa', 'project', Dproj, 'content', USA_PAS.Replace(#10, #13#10)]);
  Exige(not Fallo(R), R);
  var P_2 := DicDe(['UFrameVenta.pas', 'UFrameVenta.fmx', 'UForm2.pas', 'UForm2.fmx', 'UMain.pas', 'UMain.fmx', 'UUsa.pas'],
    function(N: string): string
begin
  Result := FMX + '\' + N;
end);
  var Filas1: TArray<TArray<string>> := [
    ['UFrameVenta.pas', FRAME_PAS],
    ['UFrameVenta.fmx', FRAME_FMX],
    ['UForm2.pas', Form2PAS],
    ['UForm2.fmx', FORM2_FMX],
    ['UMain.pas', MAIN_PAS],
    ['UMain.fmx', MAIN_FMX],
    ['UUsa.pas', USA_PAS]];
  for var Fila in Filas1 do
  begin
    var N := Fila[0];
    var T := Fila[1];
    Guarda(P_2.Debe(N).Txt, T);
  end;
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64']);
  Exige(TJson.De(R)['success'].Si, Copy(R, 1, 600));
  for var Fw in ['vcl', 'fmx'] do
  begin
    var Rt := EsperaTabla(Srv, Fw);
    Exige(TablaLista(Rt), Dice([Fw, Copy(Rt, 1, 300)]));
  end;
  // R1: el frame, por la puerta del disenador
  R := Llama('delphi_designer', ['command', 'set', 'path', P_2.Debe('UFrameVenta.fmx').Copia, 'component',
    'DocumentoVentaFrame', 'prop', 'Name', 'value', 'DocumentoVenta']);
  var J := TJson.De(R);
  Check('R1 set prop=Name sobre la raiz: aplicado (era DSGN-085)', J['applied'].Si, Copy(R, 1, 600));
  Check('R1 la nota dice quien escribe cada cosa: el changeset y, el <Form> del .dproj, su escritor (RENAME-032; ' +
      'RENAME-004 decia "todas por el changeset")', Es(R, SN_RENAME_RAIZ_APLICADA) and not Es(R, SN_RENAME_APPLIED_NOTE),
    Cola(R, 600));
  Check('R1 la respuesta dice el form: Name y clase, la clase T + Name', (J['form']['newName'].Txt = 'DocumentoVenta') and
    (J['form']['newClass'].Txt = 'TDocumentoVenta'), Copy(R, 1, 400));
  var Esperado := FRAME_PAS.Replace('TDocumentoVentaFrame', 'TDocumentoVenta').Replace('// TDocumentoVenta en un comentario',
    '// TDocumentoVentaFrame en un comentario');
  Check('R1 su unidad: la clase, los prefijos, el tipo de retorno, el Create y el RegisterClass; el comentario intacto ' +
      '(el IDE dejaba el retorno y el Create: no compilaba)',
    TalCual(P_2.Debe('UFrameVenta.pas').Txt) = Esperado.Replace(#10, #13#10), TalCual(P_2.Debe('UFrameVenta.pas').Txt));
  Check('R1 su designer: la cabecera como la escribe el IDE, lo demas intacto',
    TalCual(P_2.Debe('UFrameVenta.fmx').Txt) = FRAME_FMX.Replace('object DocumentoVentaFrame: TDocumentoVentaFrame',
    'object DocumentoVenta: TDocumentoVenta').Replace(#10, #13#10), TalCual(P_2.Debe('UFrameVenta.fmx').Txt));
  Check('R1 el form que lo incrusta: su inline (el IDE lo dejaba, y con Ignore y guardar perdia el frame)',
    TalCual(P_2.Debe('UMain.fmx').Txt) = MAIN_FMX.Replace('TDocumentoVentaFrame', 'TDocumentoVenta').Replace(#10, #13#10),
    TalCual(P_2.Debe('UMain.fmx').Txt));
  Check('R1 su unidad y la unidad suelta: el campo, la local, la llamada y la funcion',
    (TalCual(P_2.Debe('UMain.pas').Txt) = MAIN_PAS.Replace('TDocumentoVentaFrame', 'TDocumentoVenta').Replace(#10,
    #13#10)) and (TalCual(P_2.Debe('UUsa.pas').Txt) = USA_PAS.Replace('TDocumentoVentaFrame', 'TDocumentoVenta').Replace(#10,
    #13#10)), Dice([TalCual(P_2.Debe('UMain.pas').Txt), TalCual(P_2.Debe('UUsa.pas').Txt)]));
  var DprLeido := TalCual(DPR);
  Check('R1 el .dpr: el Name entre llaves de su entrada, como el IDE',
    DprLeido.Contains('UFrameVenta in ''UFrameVenta.pas'' {DocumentoVenta: TFrame},') and
    not DprLeido.Contains('DocumentoVentaFrame'), DprLeido);
  var DprojLeido := TalCual(Dproj);
  Check('R1 el .dproj: su <Form>', DprojLeido.Contains('<Form>DocumentoVenta</Form>') and
    not DprojLeido.Contains('DocumentoVentaFrame'), Junta(LosQue(DprojLeido.Split([#13#10]), function(const L: string): Boolean
begin
  Result := L.Contains('<Form>');
end)));
  Check('R1 los fuentes con su BOM, los forms ASCII sin el (como los guarda el IDE), y su CRLF',
    Todos(P_2.Textos, function(const N: string): Boolean
begin
  Result := BytesIntactos(P_2.Debe(N));
end), Junta(LosQue(P_2.Textos, function(const N: string): Boolean
begin
  Result := not BytesIntactos(P_2.Debe(N));
end)));
  // R2: el juez: compila, y el form que lo incrusta se sigue leyendo
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64']);
  Check('R2 el proyecto compila tras renombrar el frame', TJson.De(R)['success'].Si, Copy(R, 1, 600));
  R := Llama('delphi_designer', ['command', 'lint', 'path', P_2.Debe('UMain.fmx').Copia]);
  Check('R2 el form que incrusta el frame: LINT CLEAN (el IDE decia "Class TDocumentoVentaFrame not found")',
    Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 400));
  // R3: una cadena que nombra la clase en codigo se dice, como en un rename; hasta la 1.41 lo negaba (revisor de baterias de la 1.34: R3a iba PRIMERO,
  // con el 'Form2' del manejador aun en UForm2.pas, y esa cadena sola ya bloquea - medido: sin el FindClass en el fixture, R3a
  // seguia verde. Ahora el manejador primero; luego, sin el, la cadena de la CLASE sola, y la negativa nombra su sitio y no el
  // del manejador)
  var L0: Integer;
  var C0: Integer;
  Posicion(L0, C0, P_2.Debe('UForm2.pas').Txt, 'Form2: TForm2;');
  // ...la cadena del manejador, que es el Name: FindComponent('Form2') no se distingue de ella
  var Antes := Huellas;
  R := Llama('delphi_rename_symbol', ['path', P_2.Debe('UForm2.pas').Copia, 'line', L0, 'character', C0, 'newname', 'Otro']);
  Check('R3 ''Form2'' en el codigo de su manejador: aplicable, y dice el sitio (RENAME-051)',
    TJson.De(R)['applicable'].Si and Es(R, SN_RENAME_STRINGS_FMT) and R.Contains('UForm2.pas:26') and (Huellas = Antes),
    Copy(R, 1, 600));
  Form2PAS := Form2PAS.Replace('''Form2'';', '''Segundo'';');
  Guarda(P_2.Debe('UForm2.pas').Txt, Form2PAS);
  Guarda(P_2.Debe('UUsa.pas').Txt, USA_PAS.Replace('TDocumentoVentaFrame', 'TDocumentoVenta').Replace('  Form2.Show;',
    '  if FindClass(''TForm2'') = nil then;'#10'  Form2.Show;'));
  Antes := Huellas;
  R := Llama('delphi_rename_symbol', ['path', P_2.Debe('UForm2.pas').Copia, 'line', L0, 'character', C0, 'newname', 'Otro']);
  J := TJson.De(R);
  Check('R3 FindClass(''TForm2'') sola (el manejador ya no la nombra): aplicable, y RENAME-051 (por la clase) nombra ' +
      'UUsa.pas con su linea y no el manejador', J['applicable'].Si and Es(R, SN_RENAME_STRINGS_FMT) and
    R.Contains('UUsa.pas:') and R.Contains('FindClass(''TForm2'')') and not R.Contains('UForm2.pas:26') and (Huellas = Antes), Copy(R, 1, 600));
  Guarda(P_2.Debe('UUsa.pas').Txt, USA_PAS.Replace('TDocumentoVentaFrame', 'TDocumentoVenta'));
  // R4: el form autocreado, por su variable: preview
  Antes := Huellas;
  R := Llama('delphi_rename_symbol', ['path', P_2.Debe('UForm2.pas').Copia, 'line', L0, 'character', C0, 'newname', 'Otro']);
  J := TJson.De(R);
  var Forma := J['form'];
  Check('R4 preview sobre la variable de un form: aplicable, el form entero (RENAME-030) y nada escrito',
    J['applicable'].Si and Es(R, SN_RENAME_RAIZ_NOTE) and (Huellas = Antes), Copy(R, 1, 600));
  Check('R4 la variable lleva el Name y se renombra con el; la clase T + Name', (Forma['newVariable'].Txt = 'Otro') and
    (Forma['newClass'].Txt = 'TOtro'), Forma.Txt);
  var Guardadas := Aciertos(TJson.De(R), 'designerKept');
  Check('R4 el Caption igual al Name se queda, y se dice (designerKept, RENAME-029)',
    Alguno(Guardadas, function(const G: TJson): Boolean
begin
  Result := G['text'].Trae('Caption = ''Form2''');
end) and Es(R, SN_RENAME_RAIZ_GUARDADAS_FMT), Juntos(Guardadas));
  var Filas := Aciertos(TJson.De(R), 'changes');
  Check('R4 cada fila trae la linea como esta (text) y como queda (new)', (Filas <> nil) and
    Todos(Filas, function(const F: TJson): Boolean
begin
  Result := F.Trae('text') and F.Trae('new');
end), Juntos(Copy(Filas, 0, 3)));
  // R5: ...apply
  R := Llama('delphi_rename_symbol', ['path', P_2.Debe('UForm2.pas').Copia, 'line', L0, 'character', C0, 'newname', 'Otro',
    'mode', 'apply']);
  J := TJson.De(R);
  Check('R5 apply: aplicado', J['applied'].Si, Copy(R, 1, 600));
  Check('R5 su designer: la cabecera; el Caption se queda',
    TalCual(P_2.Debe('UForm2.fmx').Txt) = FORM2_FMX.Replace('object Form2: TForm2', 'object Otro: TOtro').Replace(#10, #13#10),
    TalCual(P_2.Debe('UForm2.fmx').Txt));
  Check('R5 su unidad: la clase, la variable, el prefijo y el uso de la variable en su manejador',
    TalCual(P_2.Debe('UForm2.pas').Txt) = Form2PAS.Replace('TForm2', 'TOtro').Replace('  Form2: TOtro;',
    '  Otro: TOtro;').Replace('  Form2.Caption', '  Otro.Caption').Replace(#10, #13#10), TalCual(P_2.Debe('UForm2.pas').Txt));
  Check('R5 los usos de la variable en las otras unidades', TalCual(P_2.Debe('UMain.pas').Txt).Contains('  Otro.Show;') and
    TalCual(P_2.Debe('UUsa.pas').Txt).Contains('  Otro.Show;') and not (TalCual(P_2.Debe('UMain.pas').Txt) +
    TalCual(P_2.Debe('UUsa.pas').Txt)).Contains('Form2.Show'), '');
  DprLeido := TalCual(DPR);
  Check('R5 el .dpr: su entrada y su CreateForm EN SU SITIO (la principal sigue la primera)',
    DprLeido.Contains('UForm2 in ''UForm2.pas'' {Otro},') and DprLeido.Contains('Application.CreateForm(TOtro, Otro);') and
    (0 <= DprLeido.IndexOf('Application.CreateForm(TFormMain, FormMain);')) and
    (DprLeido.IndexOf('Application.CreateForm(TFormMain, FormMain);') < DprLeido.IndexOf('Application.CreateForm(TOtro, ' +
        'Otro);')), DprLeido);
  Check('R5 el .dproj: su <Form>', TalCual(Dproj).Contains('<Form>Otro</Form>') and
    not TalCual(Dproj).Contains('<Form>Form2</Form>'), '');
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64']);
  Check('R5 compila (el IDE dejaba el uso en su manejador y en otras unidades)', TJson.De(R)['success'].Si, Copy(R, 1, 600));
  // R6 y R7: lo que no se puede, sin escribir nada
  Antes := Huellas;
  var L1: Integer;
  var C1: Integer;
  Posicion(L1, C1, P_2.Debe('UForm2.pas').Txt, 'TOtro = class(TForm)');
  R := Llama('delphi_rename_symbol', ['path', P_2.Debe('UForm2.pas').Copia, 'line', L1, 'character', C1, 'newname', 'Ventana',
    'mode', 'apply']);
  Check('R6 la clase de un form sin la T: RENAME-025 y nada escrito', Es(R, SR_RENAME_RAIZ_SIN_T_FMT) and
    TJson.De(R)['applied'].No and (Huellas = Antes), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'set', 'path', P_2.Debe('UForm2.fmx').Copia, 'component', 'Otro', 'prop', 'Name',
    'value', 'Button1']);
  Check('R7 el Name de un componente suyo: RENAME-027 y nada escrito', Es(R, SR_RENAME_RAIZ_NOMBRE_OCUPADO_FMT) and
    (Huellas = Antes), Copy(R, 1, 500));
  // R8: VCL, la clase sin convencion
  R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'RaizVcl', 'dir', VCL]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Vpas := VCL + '\UMain.pas';
  var Vdfm := VCL + '\UMain.dfm';
  var Vdpr := VCL + '\RaizVcl.dpr';
  var Vdproj := VCL + '\RaizVcl.dproj';
  var Filas2: TArray<TArray<string>> := [
    [Vpas, 'TFormMain', 'TPrincipal'],
    [Vdfm, 'TFormMain', 'TPrincipal'],
    [Vdpr, 'TFormMain', 'TPrincipal']];
  for var Fila in Filas2 do
  begin
    var P := Fila[0];
    var A := Fila[1];
    var B := Fila[2];
    Guarda(P, TalCual(P).Replace(A, B).Replace(#13#10, #10));
  end;
  var L2: Integer;
  var C2: Integer;
  Posicion(L2, C2, Vpas, 'TPrincipal = class(TForm)');
  R := Llama('delphi_rename_symbol', ['path', Vpas, 'line', L2, 'character', C2, 'newname', 'TVentana', 'mode', 'apply']);
  Check('R8 la clase sin convencion, por rename_symbol: aplicado', TJson.De(R)['applied'].Si, Copy(R, 1, 600));
  var VpasLeido := TalCual(Vpas);
  var VdfmLeido := TalCual(Vdfm);
  var VdprLeido := TalCual(Vdpr);
  Check('R8 T + Name, y la variable que se llamaba como el Name tambien (el IDE la dejaba: FormMain: TVentana)',
    VpasLeido.Contains('TVentana = class(TForm)') and VpasLeido.Contains('  Ventana: TVentana;') and
    not VpasLeido.Contains('FormMain'), VpasLeido);
  Check('R8 el .dfm, el .dpr y el .dproj', VdfmLeido.StartsWith('object Ventana: TVentana'#13#10) and
    VdprLeido.Contains('UMain in ''UMain.pas'' {Ventana}') and
    VdprLeido.Contains('Application.CreateForm(TVentana, Ventana);') and TalCual(Vdproj).Contains('<Form>Ventana</Form>'),
    Dice([Copy(VdfmLeido, 1, 60), VdprLeido]));
  R := Llama('delphi_build', ['project', Vdproj, 'platform', 'Win64']);
  Check('R8 compila', TJson.De(R)['success'].Si, Copy(R, 1, 600));
  // R9: un .dfm binario no se escribe a medias
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', Vdfm]);
  Exige(not Fallo(R), Copy(R, 1, 300));
  Antes := Huellas;
  var L3: Integer;
  var C3: Integer;
  Posicion(L3, C3, Vpas, 'TVentana = class(TForm)');
  R := Llama('delphi_rename_symbol', ['path', Vpas, 'line', L3, 'character', C3, 'newname', 'TPantalla', 'mode', 'apply']);
  Check('R9 un .dfm binario: RENAME-026 y nada escrito', Es(R, SR_RENAME_RAIZ_BINARIO_FMT) and
    TJson.De(R)['applied'].No and (Huellas = Antes), Copy(R, 1, 500));
end;

initialization
  Apunta('raiz_134', 'renombrar la raiz de un form o un frame (C4 de la 1.34)', TRaiz134);

end.
