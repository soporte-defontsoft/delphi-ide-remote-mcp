unit Bat.DesignerFmx1231;

{ delphi_designer insert en FMX escribe lo que guarda el IDE al soltar un
  control: ALINEADO, con el TabOrder que le da su padre y con la unidad que
  registra su presentacion estilada en el uses (1.23.1, V68, V72 y V69).

  Medido el 27-oct-2026 con el juez (el renderizador en --writeback): la VCL
  alinea al cargar; FMX no alinea lo que cuelga del form hasta que algo lo
  realinea (la preview lo hace al pintar), y un TPanel Align=Bottom se escribia
  en 10,10 sin su tamano: al cargar se estiraba y lo anclado a la derecha salia
  fuera. El IDE escribe Position.Y y Size del alineado (Samples, Mobile Tasks,
  FormMain.fmx:94-99). Y FMX solo mete un hijo en la lista de tabulacion de su
  padre fuera de la lectura: un boton nuevo en un panel HEREDADO salia con
  TabOrder = 0 junto al 0 del heredado (la VCL da 1).

    A1 insert TPanel Align=Bottom en un form de 640x480: Position.Y = 360,
       Size.Width = 640 y sin Position.X, como el IDE
    A2 ...un TButton Align=Right dentro: Position.X = 560 (alineado en su padre)
    A3 ...un TLayout Align=Client: Size 640x360
    A4 (el oraculo) la preview, que alinea al pintar, los pone en esos sitios
    A5 la nota del insert alineado dice que lo coloca su Align (decia DSGN-169,
       "esta clase no guarda posicion", o "cae en 10,10")
    A6 VCL: un TPanel alBottom sale alineado como siempre, y su nota ya no dice
       10,10 (la VCL alineaba al cargar; la nota mentia ya en la 1.23.0)
    T1 form heredado: un boton nuevo en el panel heredado, TabOrder = 1 (tras el
       BtnCerrar heredado, 0)
    P1 insert TStringGrid: FMX.Grid.Style al uses (la unidad que registra su
       presentacion estilada; FMX.Grid no la usa: sin ella compila y FMX pinta
       su aviso en lugar del grid - V69)
    P2 control: insert TSpinBox no anade FMX.SpinBox.Style (FMX.SpinBox ya la usa)
    P3 check-binding sin FMX.Grid.Style: presentationUnitsMissing lo dice
    P4 control: con ella, la lista vacia
    T2 control: un boton escrito a mano DENTRO de un panel y SIN linea TabOrder
       sigue sin ella tras un set (solo el que se suelta entra en el tabulador:
       FMX no mete en el de un control al que lee sin ella, y el IDE tampoco se
       la pone; el form si mete a sus hijos al leer, TCommonCustomForm.DoAddObject)
    S1 (B2 de la 1.28) set TextSettings.Font.Size=24 y FontColor=claRed en un
       TLabel: StyledSettings escrito SIN Size ni FontColor, como lo deja el IDE
       (lo puesto va al objeto YA CARGADO: FMX lo saca en
       TTextSettingsInfo.DoTextChanged, fuera de csReading). Leido con el form,
       set decia OK y no habia StyledSettings: el estilo lo tapaba (roja contra
       f3938de, medido en produccion el 5-nov)
    S2 ...y la preview lo pinta ROJO (el estilo lo pintaba negro)
    S3 control: un set de una cadena (Text, por la lectura de siempre) no anade
       StyledSettings

  De tests\python\test_designer_fmx_1231.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Maquina, System.JSON, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  BASE_PAS = '''
    unit UBase;

    interface

    uses
      System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
      FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls;

    type
      TFormBase = class(TForm)
        PnlBotones: TPanel;
        BtnCerrar: TButton;
      private
      public
      end;

    var
      FormBase: TFormBase;

    implementation

    {$R *.fmx}

    end.

    ''';
  BASE_FMX = '''
    object FormBase: TFormBase
      Left = 0
      Top = 0
      Caption = 'FormBase'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object PnlBotones: TPanel
        Align = Bottom
        Position.Y = 439.000000000000000000
        Size.Width = 640.000000000000000000
        Size.Height = 41.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 0
        object BtnCerrar: TButton
          Anchors = [akTop, akRight]
          Position.X = 557.000000000000000000
          Position.Y = 8.000000000000000000
          TabOrder = 0
          Text = 'Cerrar'
        end
      end
    end

    ''';
  HIJA_PAS = '''
    unit UHija;

    interface

    uses
      System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
      FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, UBase,
      FMX.StdCtrls, FMX.Controls.Presentation;

    type
      TFormHija = class(TFormBase)
      private
      public
      end;

    var
      FormHija: TFormHija;

    implementation

    {$R *.fmx}

    end.

    ''';
  HIJA_FMX = '''
    inherited FormHija: TFormHija
      Caption = 'FormHija'
      inherited PnlBotones: TPanel
        inherited BtnCerrar: TButton
          Text = 'Salir'
        end
      end
    end

    ''';

type
  TDesignerFmx1231 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Props(const Fichero: string; const Nombre: string): TJson;
    function Num(const P: TJson; const K: string): Double;
    procedure Guarda(const Ruta: string; const ElTexto: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerFmx1231.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerFmx1231.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ {propiedad: valor) del nivel propio del bloque de nombre. }
function TDesignerFmx1231.Props(const Fichero: string; const Nombre: string): TJson;
begin
  var Dentro_ := False;
  var Sangria_ := 0;
  var Res := TJSONObject.Create;
  for var L in Lineas(TalCual(Fichero)) do
  begin
    var T := L.Trim;
    if not Dentro_ then
    begin
      if T.StartsWith('object ' + Nombre + ':') or T.StartsWith('inherited ' + Nombre + ':') then
      begin
        Dentro_ := True;
        Sangria_ := Length(L) - Length(L.TrimLeft) + 2;
      end;
      Continue;
    end;
    if (T.StartsWith('object ') or T.StartsWith('inherited ') or T.StartsWith('inline ')) or (T = 'end') then
      Break;
    if (Length(L) - Length(L.TrimLeft) = Sangria_) and T.Contains(' = ') then
    begin
      var Par := EnDos(T, ' = ');
      Res.AddPair(Par[0], Par[1]);
    end;
  end;
  Result := TJson.De(EnJson(Res));
end;

function TDesignerFmx1231.Num(const P: TJson; const K: string): Double;
begin
  // lo que no esta, o no es un numero, no es ninguno de los que se esperan
  if not TryStrToFloat(P[K].Txt, Result, TFormatSettings.Invariant) then
    Result := -1;
end;

procedure TDesignerFmx1231.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(ElTexto.Replace(#10, #13#10)));
end;

procedure TDesignerFmx1231.Mide;
begin
  var FMX := Jaula + '\fmx';
  var HER := Jaula + '\heredado';
  var VCL := Jaula + '\vcl';
  for var Una in [FMX, HER, VCL] do
    CreaCarpeta(Una);
  Arranca([], 300);
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Ali', 'dir', FMX]);
  var F := FMX + '\UMain.fmx';
  Check('fixture: el form nuevo es de 640x480', TalCual(F).Contains('ClientHeight = 480') and
    TalCual(F).Contains('ClientWidth = 640'), Copy(TalCual(F), 1, 300));
  var R := D(['command', 'insert', 'path', F, 'classname', 'TPanel', 'component', 'PnlAbajo', 'props', 'Align=Bottom']);
  var P := Props(F, 'PnlAbajo');
  Check('A1 insert TPanel Align=Bottom: Position.Y = 360, Size.Width = 640, sin Position.X (el IDE)', not Fallo(R) and
    (Num(P, 'Position.Y') = 360) and (Num(P, 'Size.Width') = 640) and (Num(P, 'Size.Height') = 120) and
    not P.Trae('Position.X'), Dice([P.Txt, Copy(R, 1, 400)]));
  var Nota := TJson.De(R)['note'].Txt;
  Check('A5 ...y su nota dice que lo coloca su Align, no que cae en 10,10 ni que no tiene sitio',
    Nota.Contains('Its Align (Bottom) places it') and not Nota.Contains('10,10') and
    not Es(Nota, SN_DESIGNER_INSERT_SIN_SITIO_NOTE), Nota);
  R := D(['command', 'insert', 'path', F, 'classname', 'TButton', 'component', 'BtnDer', 'parent', 'PnlAbajo', 'props',
    'Align=Right']);
  P := Props(F, 'BtnDer');
  Check('A2 ...un TButton Align=Right dentro: Position.X = 560, alineado en su padre', not Fallo(R) and
    (Num(P, 'Position.X') = 560) and (Num(P, 'Size.Width') = 80), Dice([P.Txt, Copy(R, 1, 400)]));
  R := D(['command', 'insert', 'path', F, 'classname', 'TLayout', 'component', 'LayCentro', 'props', 'Align=Client']);
  P := Props(F, 'LayCentro');
  Check('A3 ...un TLayout Align=Client: Size 640x360', not Fallo(R) and (Num(P, 'Size.Width') = 640) and
    (Num(P, 'Size.Height') = 360), Dice([P.Txt, Copy(R, 1, 400)]));
  var Esperado := Dic(['PnlAbajo', '0,360,640,120', 'BtnDer', '560,360,80,120', 'LayCentro', '0,0,640,360']);
  var Vistos: TArray<string> := nil;
  for var Cual in Esperado.Textos do
  begin
    R := D(['command', 'preview', 'path', F, 'component', Cual, 'out', FMX + '\' + Cual + '.png']);
    Vistos := Vistos + [Cual + ' ' + TJson.De(R)['componentRect'].Txt.Replace(' ', '')];
  end;
  Check('A4 (el oraculo) la preview, que alinea al pintar, los pone en esos mismos sitios',
    Iguales(Vistos, Cada(Esperado.Textos, function(C: string): string
begin
  Result := C + ' ' + Esperado[C].Txt;
end)), Junta(Vistos));
  // la VCL ya alineaba al cargar, y la nota decia 10,10 de un panel alineado
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'AliV', 'dir', VCL]);
  var V := VCL + '\UMain.dfm';
  R := D(['command', 'insert', 'path', V, 'classname', 'TPanel', 'component', 'PnlAbajoV', 'props', 'Align=alBottom']);
  P := Props(V, 'PnlAbajoV');
  Nota := TJson.De(R)['note'].Txt;
  Check('A6 VCL: un TPanel alBottom, alineado como siempre, y su nota ya no dice 10,10', not Fallo(R) and
    (P['Align'].Txt = 'alBottom') and (P['Top'].Txt <> '10') and
    Nota.Contains('Its Align (alBottom) places it') and not Nota.Contains('10,10'), Dice([P.Txt, Nota]));
  Guarda(HER + '\UBase.pas', BASE_PAS);
  Guarda(HER + '\UBase.fmx', BASE_FMX);
  Guarda(HER + '\UHija.pas', HIJA_PAS);
  var H := HER + '\UHija.fmx';
  Guarda(H, HIJA_FMX);
  R := D(['command', 'insert', 'path', H, 'classname', 'TButton', 'component', 'BtnGuardar', 'parent', 'PnlBotones']);
  P := Props(H, 'BtnGuardar');
  Check('T1 form heredado: el boton nuevo en el panel heredado, TabOrder = 1 (tras el heredado)', not Fallo(R) and
    (P['TabOrder'].Txt = '1'), Dice([P.Txt, Copy(R, 1, 400)]));
  // un boton escrito a mano DENTRO de un panel, sin su linea TabOrder: un set no se la pone (el form si mete a sus hijos al
  // leer, FMX.Forms TCommonCustomForm.DoAddObject; un control no, FMX.Controls:2310)
  var T := TalCual(F).Replace(#13#10, #10);
  var Ancla := '      Text = ''BtnDer'''#10'    end'#10;
  var I := T.IndexOf(Ancla) + Length(Ancla);
  Guarda(F, Copy(T, 1, I) + '''
        object BtnSinTab: TButton
          Position.X = 300.000000000000000000
          Position.Y = 5.000000000000000000
          Text = 'Sin'
        end

    ''' + T.Substring(I));
  R := D(['command', 'set', 'path', F, 'component', 'BtnSinTab', 'prop', 'Text', 'value', '''Otro''']);
  P := Props(F, 'BtnSinTab');
  Check('T2 control: uno escrito sin TabOrder sigue sin el tras un set (solo el soltado entra)', not Fallo(R) and
    (P['Text'].Txt = '''Otro''') and not P.Trae('TabOrder'), Dice([P.Txt, Copy(R, 1, 400)]));
  // I30 del cierre (1.28), el control: un set que no cambia nada mas del componente no trae alsoWritten
  Check('I30 control: un set que solo cambia lo pedido no trae alsoWritten ni alsoRemoved', not Fallo(R) and
    not R.Contains('alsoWritten') and not R.Contains('alsoRemoved'), Copy(R, 1, 400));
  // B2 de la 1.28: StyledSettings, como lo deja el IDE
  R := D(['command', 'insert', 'path', F, 'classname', 'TLabel', 'component', 'LblTitulo', 'parent', 'PnlAbajo']);
  R := D(['command', 'set', 'path', F, 'component', 'LblTitulo', 'props',
    'TextSettings.Font.Size=24;TextSettings.FontColor=claRed']);
  P := Props(F, 'LblTitulo');
  var Ss := P['StyledSettings'];
  Check('S1 set Font.Size y FontColor de un TLabel: StyledSettings SIN Size ni FontColor, como el IDE', not Fallo(R) and
    Ss.Txt.StartsWith('[') and not Ss.Trae('Size') and not Ss.Trae('FontColor') and
    (P['TextSettings.FontColor'].Txt = 'claRed'), Dice([P.Txt, Copy(R, 1, 500)]));
  // I30 del cierre (1.28): la respuesta dice lo que el escritor del IDE cambio ADEMAS de lo pedido (el StyledSettings que FMX
  // quita al poner un TextSettings); callaba y solo un get lo ensenaba (dirigido de Hermes de la 1.28, dos rondas). ROJA
  // contra e966dcc. set de varias...
  var J := TJson.De(R);
  Check('I30 set de varias: alsoWritten dice el StyledSettings que escribio el IDE, con su nota (DSGN-189)',
    Alguno(J['alsoWritten'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('StyledSettings = ');
end) and Es(J['alsoNote'].Txt, SN_DESIGNER_IDE_TAMBIEN_ESCRIBE_FMT), Copy(R, 1, 600));
  // ...y set de una (las dos puertas de set)
  D(['command', 'insert', 'path', F, 'classname', 'TLabel', 'component', 'LblDos', 'parent', 'PnlAbajo']);
  R := D(['command', 'set', 'path', F, 'component', 'LblDos', 'prop', 'TextSettings.FontColor', 'value', 'claBlue']);
  J := TJson.De(R);
  Check('I30 set de una: alsoWritten dice el StyledSettings que escribio el IDE, con su nota (DSGN-189)',
    Alguno(J['alsoWritten'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('StyledSettings = ');
end) and Es(J['alsoNote'].Txt, SN_DESIGNER_IDE_TAMBIEN_ESCRIBE_FMT), Copy(R, 1, 600));
  var Png := FMX + '\LblTitulo.png';
  R := D(['command', 'preview', 'path', F, 'component', 'LblTitulo', 'out', Png]);
  var Rojos := 0;
  if TFile.Exists(Png) then
  begin
    for var Color in Pixeles(Png) do
      if (GetRValue(Color) > 180) and (GetGValue(Color) < 80) and (GetBValue(Color) < 80) then
        Inc(Rojos);
  end;
  Check('S2 ...y la preview lo pinta ROJO (el estilo lo pintaba negro)', Rojos > 10, Dice([Rojos, Copy(R, 1, 300)]));
  Check('S3 control: el set de una cadena (T2, por la lectura de siempre) no anade StyledSettings',
    not Props(F, 'BtnSinTab').Trae('StyledSettings'), Props(F, 'BtnSinTab').Txt);
  // V69: la unidad que registra la presentacion estilada (hecho U de la tabla)
  var PAS := FMX + '\UMain.pas';
  R := D(['command', 'insert', 'path', F, 'classname', 'TStringGrid', 'component', 'GrdDatos', 'parent', 'LayCentro']);
  J := TJson.De(R);
  Check('P1 insert TStringGrid: FMX.Grid.Style al uses, como lo anade el IDE al soltarlo', not Fallo(R) and
    J['usesAdded'].Txt.Contains('FMX.Grid.Style') and TalCual(PAS).Contains('FMX.Grid.Style'),
    Dice([J['usesAdded'].Txt, Copy(R, 1, 300)]));
  R := D(['command', 'insert', 'path', F, 'classname', 'TSpinBox', 'component', 'SpnUno', 'parent', 'LayCentro']);
  var PasLeido := TalCual(PAS);
  Check('P2 control: insert TSpinBox anade FMX.SpinBox y NO FMX.SpinBox.Style (FMX.SpinBox ya la usa)', not Fallo(R) and
    PasLeido.Contains('FMX.SpinBox') and not PasLeido.Contains('FMX.SpinBox.Style'), Copy(R, 1, 300));
  Llama('delphi_edit', ['path', PAS, 'removeuses', 'FMX.Grid.Style', 'section', 'interface']);
  R := D(['command', 'check-binding', 'path', F]);
  var Falta := TJson.De(R)['presentationUnitsMissing'];
  Check('P3 check-binding sin FMX.Grid.Style: lo dice, con el grid y la unidad', (Length(Falta.Lista) = 1) and
    Falta.Debe('[0]').Trae('GrdDatos') and Falta.Debe('[0]').Trae('FMX.Grid.Style'), Copy(R, 1, 600));
  Llama('delphi_edit', ['path', PAS, 'adduses', 'FMX.Grid.Style', 'section', 'interface']);
  R := D(['command', 'check-binding', 'path', F]);
  Check('P4 control: con ella en el uses, la lista vacia', TJson.De(R)['presentationUnitsMissing'].Vacia,
    Copy(R, 1, 600));
end;

initialization
  Apunta('designer_fmx_1231', 'designer FMX como al soltarlo en el IDE 1.23.1 (V68, V69, V72)', TDesignerFmx1231);

end.
