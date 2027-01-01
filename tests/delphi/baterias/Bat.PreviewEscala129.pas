unit Bat.PreviewEscala129;

{ 1.29 (C2): delphi_designer preview scale= - el form como lo ensena una aplicacion en un monitor a esa escala de
  Windows, sin depender de la escala de la maquina del servidor (los renderizadores son ajenos al DPI). Lo que hace
  cada marco es SU juez (medido el 7-nov-2026 en la sonda MideEscala129): la VCL, ScaleForPPI (lo que hace un form al
  pasar a un monitor de otro DPI; nada si dice Scaled = False), ANTES de mostrarlo, como una aplicacion que escala sus
  forms (David: "el orden importa"); FMX, la escala forzada de la ventana y el bitmap a esa escala.
  componentRect y frame quedan en unidades del fichero: el renderizador dice cuantos pixeles por unidad (SCALE=).
  Eso arregla tambien un form guardado a 120 PPI y pintado con un .vsf, que la VCL lleva a 96 al cargarlo y cuya
  respuesta decia "1 pixel = 1 unidad" (medido en produccion: OKBtn 300,8,75,25 en vez de 375,10,94,31).

    E1 VCL a 96, scale=150: la imagen entera a 600x300 (400x200 x 1,5). ROJO contra 166bea8b (no habia scale)
    E2 ...scale=125: 500x250; sin scale, 400x200, como siempre
    E3 scale=150 component=Anclado (anclado abajo a la derecha): componentRect en unidades del fichero
       (300,150,75,25) y el frame a 1,5 pixeles por unidad (el anclaje no lo mueve; medido aparte que escalar
       antes o despues de mostrar da lo mismo aqui: este check no vigila ese orden)
    E4 scale=150 nonvisual=true component=Timer1: la caja de un no visual (su icono y su nombre), en unidades del
       fichero
    E5 un form guardado a 120 PPI: sin estilo, como siempre, en sus unidades (OKBtn 375,10,94,31)
    E6 ...con un .vsf: componentRect y frame en SUS unidades, no 300,8,75,25. ROJO contra 166bea8b
    E7 ...scale=150: OKBtn a 1,2 pixeles por unidad (144/120), componentRect en sus unidades
    E8 Scaled = False y scale=150: a su tamano (400x200), como lo ensenaria la aplicacion, y RENDER-031 lo dice
    E9 un frame VCL de raiz, scale=150: componentRect en unidades del fichero y la imagen a 1,5
    E10 FMX scale=150: 600x300 y componentRect 16,16,80,22; scale=200: 800x400; el icono de un no visual, en
        unidades del fichero
    E11 la respuesta: scale y scaleNote (DSGN-191), con lo de los dibujos nativos solo en la VCL
    E12 scale fuera de 100..500: DSGN-190 sin lanzar nada (uno negativo lo niega antes el esquema, SYS-016); scale
        con layout: DSGN-047
    E13 (A16 de cierre-final-1-29-1, la B de David) insert en un .dfm a 120 PPI: el tamano y los margenes de su
        constructor escalados al del FICHERO, como los deja el disenador al soltarlo (SetParent -> ScaleForPPI) y
        como guardo el IDE los de ese form (94x31, Margins 4), en 10,10. ROJO contra 2c790b84 (75x25, sin Margins).
        E13b control: a 96, 75x25 y sin Margins, como siempre. E13c control: set de otra propiedad en un control
        que ya estaba no lo vuelve a escalar. E13d: lo que el agente da en el insert (props Width=200) esta en
        unidades del fichero y gana tal cual - escalado, salia 250 (revision propia del diff, 11-nov) -; lo demas,
        escalado

  De tests\python\test_preview_escala_129.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts, FormRender.Textos;

{$TEXTBLOCK LF}

const
  USOS_VCL = 'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls';
  FORM96 = '''
    object FormE: TFormE
      Left = 0
      Top = 0
      Caption = 'FormE'
      ClientHeight = 200
      ClientWidth = 400
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
    %s  TextHeight = 15
      object Boton: TButton
        Left = 16
        Top = 16
        Width = 75
        Height = 25
        Caption = 'OK'
        TabOrder = 0
      end
      object Anclado: TButton
        Left = 300
        Top = 150
        Width = 75
        Height = 25
        Anchors = [akRight, akBottom]
        Caption = 'Anclado'
        TabOrder = 1
      end
      object Marca: TCheckBox
        Left = 16
        Top = 60
        Width = 120
        Height = 17
        Caption = 'Marca'
        TabOrder = 2
      end
      object Timer1: TTimer
        Left = 200
        Top = 100
      end
    end

    ''';

type
  TPreviewEscala129 = class(TPrueba)
  strict private
    function Guarda(const Nombre: string; const ElTexto: string): string;
    procedure Pas(const Unidad: string; const Clase: string; const Padre: string; const Campos: TArray<string>; const Usos: string);
    function Preview(const Kw: array of const): string;
    function J(const T: string): TJson;
    function Marco(const R: string): TArray<Integer>;
    function TextoDelMarco(const F: TArray<Integer>): string;
    function Empieza(const F: TArray<Integer>; Desde: Integer; const Quiere: array of Integer): Boolean;
    function EnRazon(const F: TArray<Integer>; Cual: Double): Boolean;
    function Cerca(A: Double; B: Double; Tol: Double = 0.03): Boolean;
    function IconoDentro(const Rect: TJson; X: Integer; Y: Integer; Lado: Integer = 28): Boolean;
    function Bloque(const Ruta: string; const Nombre: string): TJson;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPreviewEscala129.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TPreviewEscala129.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  EscribeDos(Ruta, ElTexto);
  Result := Ruta;
end;

procedure TPreviewEscala129.Pas(const Unidad: string; const Clase: string; const Padre: string; const Campos: TArray<string>; const Usos: string);
begin
  Guarda(Unidad + '.pas', Format('unit %s;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  %s = ' +
      'class(%s)'#10'%s  end;'#10#10'var'#10'  X: %s;'#10#10'implementation'#10#10'{$R *.%s}'#10#10'end.'#10,
    [Unidad, Usos, Clase, Padre, string.Join('', Cada(Campos, function(C: string): string
begin
  Result := Format('    %s;'#10, [C]);
end)), Clase, IfThen(Usos.Contains('FMX'), 'fmx', 'dfm')]));
end;

function TPreviewEscala129.Preview(const Kw: array of const): string;
begin
  var A := Obj(['command', 'preview']);
  Anade(A, Kw);
  Result := Llama('delphi_designer', A, 180);
end;

function TPreviewEscala129.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

{ (imgW, imgH, srcW, srcH, ox, oy) del frame de la respuesta, o None }
function TPreviewEscala129.Marco(const R: string): TArray<Integer>;
begin
  Result := nil;
  var M := TRegEx.Match(J(R)['frame'].Txt, '^(\d+)x(\d+)@(\d+)x(\d+)\+(-?\d+)\+(-?\d+)$');
  if M.Success then
    for var I := 1 to 6 do
      Result := Result + [StrToInt(M.Groups[I].Value)];
end;

function TPreviewEscala129.TextoDelMarco(const F: TArray<Integer>): string;
begin
  Result := '';
  for var N in F do
    Result := Result + ' ' + N.ToString;
end;

function TPreviewEscala129.Empieza(const F: TArray<Integer>; Desde: Integer; const Quiere: array of Integer): Boolean;
begin
  Result := Length(F) >= Desde + Length(Quiere);
  for var I := 0 to High(Quiere) do
    Result := Result and (F[Desde + I] = Quiere[I]);
end;

{ pixeles de la imagen por unidad del fichero, en ancho y en alto }
function TPreviewEscala129.EnRazon(const F: TArray<Integer>; Cual: Double): Boolean;
begin
  Result := (F <> nil) and (F[2] <> 0) and (F[3] <> 0) and Cerca(F[0] / F[2], Cual) and Cerca(F[1] / F[3], Cual);
end;

function TPreviewEscala129.Cerca(A: Double; B: Double; Tol: Double = 0.03): Boolean;
begin
  Result := Abs(A - B) <= Tol;
end;

{ La caja de un no visual (componentRect) empieza en su Top y contiene su icono, en x,y, y algo debajo: su nombre, medido en el canvas que lo pinta (R1 de la revision del preview, 7-dic-2026: era el icono y un alto a mano, 28x40 en la VCL y 28x42 en FMX). }
function TPreviewEscala129.IconoDentro(const Rect: TJson; X: Integer; Y: Integer; Lado: Integer = 28): Boolean;
begin
  var V := Rect.Txt.Split([',']);
  if Length(V) <> 4 then
    Exit(False);
  var Rx := StrToInt(V[0]);
  Result := (StrToInt(V[1]) = Y) and (Rx <= X) and (Rx + StrToInt(V[2]) >= X + Lado) and (StrToInt(V[3]) > Lado);
end;

function TPreviewEscala129.Bloque(const Ruta: string; const Nombre: string): TJson;
begin
  var M := TRegEx.Match(Texto(Ruta), Format('\n  object %s: \w+\r?\n(.*?)\n  end', [Nombre]), [roSingleLine]);
  var Pares := TJSONObject.Create;
  if M.Success then
    for var P in TRegEx.Matches(M.Groups[1].Value, '^\s+([\w.]+) = (.*?)\r?$', [roMultiLine]) do
      Pares.AddPair(P.Groups[1].Value, P.Groups[2].Value);
  Result := TJson.De(EnJson(Pares));
end;

procedure TPreviewEscala129.Mide;
begin
  // un form a 96 como lo escribe el IDE de hoy (ClientWidth/ClientHeight), con un anclado abajo a la derecha y un no visual
  var F96 := Guarda('UFormE.dfm', Format(FORM96, ['']));
  Pas('UFormE', 'TFormE', 'TForm', ['Boton: TButton', 'Anclado: TButton', 'Marca: TCheckBox', 'Timer1: TTimer'], USOS_VCL);
  var Fnoesc := Guarda('UNoEsc.dfm', Format(FORM96, ['  Scaled = False'#10]).Replace('FormE: TFormE', 'NoEsc: TNoEsc'));
  Pas('UNoEsc', 'TNoEsc', 'TForm', ['Boton: TButton', 'Anclado: TButton', 'Marca: TCheckBox', 'Timer1: TTimer'], USOS_VCL);
  // un form guardado a 120 PPI, con la forma de uno real escrito por el IDE (Width/Height, PixelsPerInch, TextHeight)
  var F120 := Guarda('UDlg120.dfm', '''
    object Dlg120: TDlg120
      Left = 216
      Top = 443
      Width = 503
      Height = 210
      Caption = 'Enter Password'
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = 14
      Font.Name = 'MS Sans Serif'
      Font.Pitch = fpVariable
      Font.Style = []
      Position = poScreenCenter
      PixelsPerInch = 120
      TextHeight = 13
      object Label1: TLabel
        Left = 30
        Top = 20
        Width = 49
        Height = 13
        Caption = '&Password:'
      end
      object OKBtn: TButton
        Left = 375
        Top = 10
        Width = 94
        Height = 31
        Caption = 'OK'
        Default = True
        TabOrder = 0
      end
      object Edit1: TEdit
        Left = 30
        Top = 40
        Width = 321
        Height = 21
        TabOrder = 1
        Text = 'Edit1'
      end
    end

    ''');
  Pas('UDlg120', 'TDlg120', 'TForm', ['Label1: TLabel', 'OKBtn: TButton', 'Edit1: TEdit'], USOS_VCL);
  var Fmarco := Guarda('UMarcoE.dfm', '''
    object MarcoE: TMarcoE
      Left = 0
      Top = 0
      Width = 400
      Height = 200
      TabOrder = 0
      object Boton: TButton
        Left = 200
        Top = 100
        Width = 75
        Height = 25
        Caption = 'OK'
        TabOrder = 0
      end
    end

    ''');
  Pas('UMarcoE', 'TMarcoE', 'TFrame', ['Boton: TButton'], USOS_VCL);
  var Ffmx := Guarda('UFmxE.fmx', '''
    object FmxE: TFmxE
      Left = 0
      Top = 0
      Caption = 'FmxE'
      ClientHeight = 200
      ClientWidth = 400
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object Boton: TButton
        Position.X = 16.000000000000000000
        Position.Y = 16.000000000000000000
        Size.Width = 80.000000000000000000
        Size.Height = 22.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 0
        Text = 'OK'
      end
      object Timer1: TTimer
        Left = 200
        Top = 100
      end
    end

    ''');
  Pas('UFmxE', 'TFmxE', 'TForm', ['Boton: TButton', 'Timer1: TTimer'],
    'System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls');
  Arranca([], 180);
  // E1, E2
  var R := Preview(['path', F96, 'scale', 150]);
  var F := Marco(R);
  Check('E1 VCL a 96, scale=150: la imagen entera a 600x300. ROJO contra 166bea8b', (F <> nil) and
    Empieza(F, 0, [600, 300, 400, 200]), Copy(R, 1, 400));
  R := Preview(['path', F96, 'scale', 125]);
  F := Marco(R);
  Check('E2 scale=125: 500x250', (F <> nil) and Empieza(F, 0, [500, 250, 400, 200]), Copy(R, 1, 300));
  R := Preview(['path', F96]);
  F := Marco(R);
  Check('E2 sin scale: 400x200, como siempre, y ni scale ni scaleNote', (F <> nil) and
    Empieza(F, 0, [400, 200, 400, 200]) and not J(R).Trae('scale') and
    not J(R).Trae('scaleNote'), Copy(R, 1, 300));
  // E3
  R := Preview(['path', F96, 'scale', 150, 'component', 'Anclado']);
  F := Marco(R);
  Check('E3 scale=150 component=Anclado: componentRect en unidades del fichero (300,150,75,25)',
    J(R)['componentRect'].Txt = '300,150,75,25', Copy(R, 1, 400));
  Check('E3 ...y el frame: 1,5 pixeles por unidad desde 300,150 (el anclaje no lo mueve)', (F <> nil) and
    Empieza(F, 4, [300, 150]) and EnRazon(F, 1.5), TextoDelMarco(F));
  // E4
  R := Preview(['path', F96, 'scale', 150, 'nonvisual', True, 'component', 'Timer1']);
  F := Marco(R);
  Check('E4 scale=150 nonvisual=true component=Timer1: su caja en unidades del fichero (el icono en 200,100,28,28 y el ' +
      'nombre debajo)', IconoDentro(J(R)['componentRect'], 200, 100) and EnRazon(F, 1.5), Dice([J(R)['componentRect'].Txt, TextoDelMarco(F), Copy(R, 1, 300)]));
  // E5, E6, E7
  R := Preview(['path', F120, 'component', 'OKBtn']);
  F := Marco(R);
  Check('E5 guardado a 120, sin estilo: en sus unidades (375,10,94,31), 1 pixel por unidad',
    (J(R)['componentRect'].Txt = '375,10,94,31') and (F <> nil) and (F[0] = F[2]) and (F[1] = F[3]),
    Copy(R, 1, 400));
  var Vsf := Ordena(Ficheros(RaizDelIde(Srv) + '\Redist\styles\vcl', '*.vsf'));
  if Vsf <> nil then
  begin
    var Estilo := Jaula + '\Estilo.vsf';
    CopiaFichero(Vsf[0], Estilo);
    R := Preview(['path', F120, 'component', 'OKBtn', 'style', Estilo]);
    F := Marco(R);
    Check('E6 ...con un .vsf (la VCL lo lleva a 96): componentRect en SUS unidades. ROJO contra 166bea8b',
      J(R)['componentRect'].Txt = '375,10,94,31', Copy(R, 1, 400));
    Check('E6 ...y el frame lo convierte: 0,8 pixeles por unidad (96/120) desde 375,10', (F <> nil) and
      Empieza(F, 4, [375, 10]) and EnRazon(F, 0.8), TextoDelMarco(F));
  end
  else
    Writeln('NOTA E6: no hay ningun .vsf en Redist\styles\vcl de este RAD Studio: no se mide');
  R := Preview(['path', F120, 'component', 'OKBtn', 'scale', 150]);
  F := Marco(R);
  Check('E7 guardado a 120, scale=150: OKBtn a 1,2 pixeles por unidad (144/120), componentRect en sus unidades',
    (J(R)['componentRect'].Txt = '375,10,94,31') and EnRazon(F, 1.2), Dice([J(R)['componentRect'].Txt, TextoDelMarco(F), Copy(R, 1, 300)]));
  // E8
  R := Preview(['path', Fnoesc, 'scale', 150]);
  F := Marco(R);
  Check('E8 Scaled = False, scale=150: a su tamano (400x200), como la aplicacion', (F <> nil) and
    Empieza(F, 0, [400, 200, 400, 200]), Copy(R, 1, 400));
  Check('E8 ...y RENDER-031 lo dice', Es(R, SN_RENDER_SIN_ESCALAR_FMT), J(R)['warnings'].Txt);
  // E9
  R := Preview(['path', Fmarco, 'scale', 150, 'component', 'Boton']);
  F := Marco(R);
  Check('E9 un frame de raiz, scale=150: componentRect en unidades del fichero (200,100,75,25), la imagen a 1,5',
    (J(R)['root']['kind'].Txt = 'frame') and (J(R)['componentRect'].Txt = '200,100,75,25') and EnRazon(F, 1.5), Dice([J(R)['componentRect'].Txt, TextoDelMarco(F), Copy(R, 1, 300)]));
  // E10
  R := Preview(['path', Ffmx, 'scale', 150, 'component', 'Boton']);
  F := Marco(R);
  Check('E10 FMX scale=150 component=Boton: componentRect 16,16,80,22 y la imagen a 1,5',
    (J(R)['componentRect'].Txt = '16,16,80,22') and EnRazon(F, 1.5), Dice([J(R)['componentRect'].Txt, TextoDelMarco(F), Copy(R, 1, 300)]));
  R := Preview(['path', Ffmx, 'scale', 200]);
  F := Marco(R);
  Check('E10 FMX scale=200: 800x400', (F <> nil) and
    Empieza(F, 0, [800, 400, 400, 200]), Copy(R, 1, 300));
  R := Preview(['path', Ffmx, 'scale', 150, 'nonvisual', True, 'component', 'Timer1']);
  F := Marco(R);
  Check('E10 FMX scale=150 nonvisual=true component=Timer1: su caja en unidades del fichero (el icono en 200,100,28,28 ' +
      'y el nombre debajo)', IconoDentro(J(R)['componentRect'], 200, 100) and EnRazon(F, 1.5), Dice([J(R)['componentRect'].Txt, TextoDelMarco(F), Copy(R, 1, 300)]));
  // E11
  var NotaFmx := J(R)['scaleNote'].Txt;
  R := Preview(['path', F96, 'scale', 150]);
  var NotaVcl := J(R)['scaleNote'].Txt;
  Check('E11 scale y scaleNote (DSGN-191) en la respuesta', (J(R)['scale'].Num = 150) and
    Abre(NotaVcl, SN_DESIGNER_ESCALA_FMT) and Abre(NotaFmx, SN_DESIGNER_ESCALA_FMT),
    Dice([J(R)['scale'].Txt, Copy(NotaVcl, 1, 120)]));
  Check('E11 ...lo de los dibujos nativos, solo en la VCL', NotaVcl.Contains('native parts') and
    not NotaFmx.Contains('native parts'), Dice([Cola(NotaVcl, 200), Cola(NotaFmx, 120)]));
  // E12
  Check('E12 scale fuera de 100..500: DSGN-190', Abre(Preview(['path', F96, 'scale', 99]), SR_DESIGNER_ESCALA_FUERA_FMT) and
    Abre(Preview(['path', F96, 'scale', 501]), SR_DESIGNER_ESCALA_FUERA_FMT));
  R := Preview(['path', F96, 'scale', -150]);
  Check('E12 ...y uno negativo ni llega: lo niega el esquema (un entero, minimo 0)', Abre(R, SR_SYS_PARAM_VALUE_FMT) and
    R.Contains('scale'), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'layout', 'path', F96, 'scale', 150]);
  Check('E12 ...y scale con layout: DSGN-047', Abre(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
  // E13 (al final: escribe en los forms)
  R := Llama('delphi_designer', ['command', 'insert', 'path', F120, 'classname', 'TButton'], 180);
  var B := Bloque(F120, 'Button1');
  Check('E13 insert en un .dfm a 120 PPI: 94x31 y Margins 4 (los del constructor, escalados como al soltarlo), en ' +
      '10,10. ROJO contra 2c790b84', (B['Width'].Txt = '94') and (B['Height'].Txt = '31') and (B['Left'].Txt = '10') and
    (B['Top'].Txt = '10') and Todos(['Left', 'Top', 'Right', 'Bottom'], function(const L: string): Boolean
begin
  Result := (B['Margins.' + L].Txt = '4');
end), Dice([B.Txt, Copy(R, 1, 300)]));
  R := Llama('delphi_designer', ['command', 'insert', 'path', F96, 'classname', 'TButton'], 180);
  B := Bloque(F96, 'Button1');
  Check('E13b control: a 96, 75x25 y sin Margins, como siempre', (B['Width'].Txt = '75') and (B['Height'].Txt = '25') and
    not Alguno(B.Textos, function(const K: string): Boolean
begin
  Result := K.StartsWith('Margins');
end), Dice([B.Txt, Copy(R, 1, 300)]));
  R := Llama('delphi_designer', ['command', 'set', 'path', F120, 'component', 'OKBtn', 'prop', 'Caption', 'value', '''Vale'''],
    180);
  B := Bloque(F120, 'OKBtn');
  Check('E13c control: set de otra propiedad en uno que ya estaba no lo vuelve a escalar (94x31, sin Margins)',
    (B['Caption'].Txt = '''Vale''') and (B['Width'].Txt = '94') and (B['Height'].Txt = '31') and
    not Alguno(B.Textos, function(const K: string): Boolean
begin
  Result := K.StartsWith('Margins');
end), Dice([B.Txt, Copy(R, 1, 300)]));
  R := Llama('delphi_designer', ['command', 'insert', 'path', F120, 'classname', 'TButton', 'props', 'Width=200'], 180);
  B := Bloque(F120, 'Button2');
  Check('E13d insert con props Width=200 a 120 PPI: el Width del agente tal cual (200, no 250); alto y margenes ' +
      'escalados (31, 4)', (B['Width'].Txt = '200') and (B['Height'].Txt = '31') and (B['Margins.Left'].Txt = '4'),
    Dice([B.Txt, Copy(R, 1, 300)]));
end;

initialization
  Apunta('preview_escala_129', 'preview a otra escala (1.29, C2)', TPreviewEscala129);

end.
