unit Bat.DesignerOrden;

{ delphi_designer set before= / after= / index=: el ORDEN de un componente entre
  sus hermanos (3.11 de la 1.18.0; replica de Hermes), SOLO donde el IDE lo guarda:
  se le pregunta al juez (el renderizador carga la propuesta como el designer y
  TWriter la escribe) - nada de listas propias de que va delante de que (norma 6;
  revisor 4 de la noche, M5: la primera version imitaba al juez y se desviaba en
  un TToolBar, en una form heredada con [n]...).

    O1  VCL before=: Button2 delante de Button1 (el IDE lo guarda)
    O2  VCL index= (entre TODOS los hermanos)
    O3  lo que el IDE no guardaria se niega con SU orden (DSGN-136): un TLabel tras
        un TButton, un TTimer delante, un TLabel tras el TTimer; nada escrito
    O4  no hermanos y la raiz (DSGN-137), index fuera e index=0 (DSGN-138), ya en su
        sitio (DSGN-141), si mismo (DSGN-139), dos a la vez o con prop (DSGN-135)
    O5  el resultado lo lee el parser del IDE y un bloque con hijos se mueve entero
    O6  TToolBar: un control delante de un boton SE guarda (M2 del revisor 4)
    O7  form heredada: un nuevo delante del que lleva [0] no se sostiene (M1)
    O8  un hermano de una clase que ningun paquete carga: DSGN-140
    F1  FMX: un TTimer tras un TButton se guarda
    F2  FMX index=
    F3  FMX: un TActionList (no TFmxObject) delante de un TButton se niega
    O9-O14  los arreglos del revisor 5: un hermano con acento (A1), un fichero que
        ya no estaba en el orden del IDE (M3), la carpeta de la llamada trae el ancestro (M4), un
        ancestro en otra carpeta (A2, DSGN-143), un PADRE sin paquete (M2), un
        bloque con hijos (B4)
    O16 el form cambia mientras juzga el renderizador: DSGN-144 (A3)
    O17-O19 los arreglos del revisor 6: la referencia cuenta siempre y index es
        una posicion (A1); un ancestro sin leer niega aunque no falte nadie (A2)
    O20 el form se borra mientras juzga el renderizador: DSGN-144 (revisor 6, B2)
    O21 un ancestro del marco (TForm) no es lectura a medias: lo dice la clase cargada
    O22 ...tampoco TDataModule, aunque el modulo se cargue en la form oculta (revisor 7, M1)
    I1-I5 insert y set parent= colocan donde lo deja el IDE (el juez para dos
        llamadores mas): un TLabel nuevo delante de los TButton de su panel, un
        TButton el ultimo, un TLabel movido delante de los TButton; con un
        hermano que ningun paquete carga, el ultimo y DSGN-145; en un fichero
        que ya no estaba en el orden del IDE, detras del que el IDE escribe
        delante (su z-order, revisor del 17f4edd)
    O15 no queda ninguna carpeta __tmp- (B5); O15b cerrado el servidor, tampoco la casa de un juez vivo
        (P3 de la 1.32.0: las casas viven aparte, en mc.CASAS_DE_JUECES, y las llamadas se ven por su etapa)

  De tests\python\test_designer_orden.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TDesignerOrden = class(TPrueba)
  strict private
    Tmp: string;
    function BytesDe(const P: string): string;
    function Hijos(const P: string; const Padre: string): TArray<string>;
    function Orden(const P: string): TArray<string>;
    function J(const R: string): TJson;
    function FormConCaption(const Nombre: string; const Caption: string): string;
    function Dsg(const Path: string; const Args: array of const): string; overload;
    function Dsg(const Path: string; const Args: TJson): string; overload;
    function Etapas: TArray<string>;
    procedure MientrasJuzga(out ASale1: Boolean; out ASale2: string; const Path: string; const Args: array of const; const Accion: TProc);
    procedure EscribeAunqueLoLean(const Ruta: string; const Datos: string);
    function FormConUnidad(const Nombre: string; const DfmLeido: string; const Campos: string): string;
    function HijosDePanel(const Ruta: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerOrden.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerOrden.BytesDe(const P: string): string;
begin
  Result := Crudo(P);
end;

{ Los nombres de los hijos DIRECTOS de padre, en el orden del fichero. }
function TDesignerOrden.Hijos(const P: string; const Padre: string): TArray<string>;
begin
  var Res: TArray<string> := nil;
  var Dentro_ := False;
  var Prof := 0;
  for var Linea in Lineas(DeUtf8(BytesDe(P))) do
  begin
    var S := Linea.Trim;
    var M := TRegEx.Match(S, '\A' + '(object|inherited|inline) (\w+):');
    if not Dentro_ then
    begin
      if M.Success and (M.Groups[2].Value = Padre) then
        Dentro_ := True;
      Continue;
    end;
    if M.Success then
    begin
      Inc(Prof);
      if Prof = 1 then
        Res := Res + [M.Groups[2].Value];
    end
    else if S = 'end' then
    begin
      if Prof = 0 then
        Break;
      Dec(Prof);
    end;
  end;
  Result := Res;
end;

{ Los nombres de los hijos DIRECTOS de la raiz, en el orden del fichero. }
function TDesignerOrden.Orden(const P: string): TArray<string>;
begin
  Result := Todas(DeUtf8(BytesDe(P)), '(?m)^  object (\w+):');
end;

function TDesignerOrden.J(const R: string): TJson;
begin
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TDesignerOrden.FormConCaption(const Nombre: string; const Caption: string): string;
begin
  var Dir := Jaula + '\' + 'conliteral-' + Nombre;
  CreaCarpeta(Dir);
  var DfmLeido := Dir + '\' + Nombre + '.dfm';
  EscribeCrudo(DfmLeido, Format('object Form%s: TForm%s'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ' +
      '%s'#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Button1: TButton'#13#10'    Left = ' +
      '8'#13#10'    Top = 8'#13#10'    TabOrder = 0'#13#10'  end'#13#10'  object Button2: TButton'#13#10'    Left = ' +
      '8'#13#10'    Top = 40'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10, [Nombre, Nombre, Caption]));
  EscribeCrudo(Dir + '\' + Nombre + '.pas', Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  ' +
      'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TForm%s = class(TForm)'#13#10' ' +
      '   Button1: TButton;'#13#10'    Button2: TButton;'#13#10'  end;'#13#10#13#10'var'#13#10'  Form%s: ' +
      'TForm%s;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10,
    [Nombre, Nombre, Nombre, Nombre]));
  Result := DfmLeido;
end;

function TDesignerOrden.Dsg(const Path: string; const Args: array of const): string;
begin
  Result := Llama('delphi_designer', Une(['command', 'set', 'path', Path], Args), 240);
end;

function TDesignerOrden.Dsg(const Path: string; const Args: TJson): string;
begin
  Result := Llama('delphi_designer', Con(Dic(['command', 'set', 'path', Path]), Args), 240);
end;

{ Las carpetas __tmp- de las llamadas del juez: las de las casas de los jueces vivos no (P3 de la 1.32.0: viven lo que vive su juez, aparte, en mc.CASAS_DE_JUECES; con ellas, 'una carpeta del juez' se veia antes de que la llamada leyera el form). }
function TDesignerOrden.Etapas: TArray<string>;
begin
  Result := LosQue(Entradas(Tmp, CadenaDelFuente('Server/Lsp.Casa.pas', 'DESCARGA_PREFIJO') + '*'),
    function(const C: string): Boolean
begin
  Result := (ExtractFileName(ExtractFileDir(C)).ToLower <> CadenaDelFuente('Server/Lsp.FormRender.pas', 'CASAS_DE_JUECES_SUB').ToLower);
end);
end;

{ set con orden en un hilo; al aparecer la carpeta __tmp- del juez, accion(). Devuelve (vista, respuesta): sin ver la carpeta, la accion no se hace. }
procedure TDesignerOrden.MientrasJuzga(out ASale1: Boolean; out ASale2: string; const Path: string; const Args: array of const; const Accion: TProc);
begin
  var Pedido := Dic(Args);
  var Suya := '';
  var Hilo := EnHilo(procedure
begin
  Suya := Dsg(Path, Pedido);
end);
  Hilo.Start;
  var Vista := False;
  var Tope := Segundos + 120;
  while Hilo.Vivo and (Segundos < Tope) do
  begin
    if Etapas <> nil then
    begin
      Vista := True;
      Break;
    end;
    Sleep(5);
  end;
  if Vista then
    Accion();
  Hilo.Espera(300);
  ASale1 := Vista;
  ASale2 := Suya;
end;

procedure TDesignerOrden.EscribeAunqueLoLean(const Ruta: string; const Datos: string);
begin
  // el ayudante lee la carpeta del form mientras juzga y puede tenerlo abierto un instante (PermissionError, visto una vez el
  // 10-oct-2026): se reintenta; si la escritura llegase DESPUES de la del servidor, el check sale rojo
  for var X := 0 to 99 do
  begin
    try
      EscribeCrudo(Ruta, Datos);
      Exit;
    except
      Sleep(10);
    end;
  end;
  EscribeCrudo(Ruta, Datos);
end;

function TDesignerOrden.FormConUnidad(const Nombre: string; const DfmLeido: string; const Campos: string): string;
begin
  var Ruta := Jaula + '\' + Nombre + '.dfm';
  EscribeCrudo(Ruta, DfmLeido.Replace(#10, #13#10));
  var Pas := Format('unit %s;'#10#10'interface'#10#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, ' +
      'Vcl.ExtCtrls;'#10#10'type'#10'  TF%s = class(TForm)'#10'%s  end;'#10#10'var'#10'  F%s: ' +
      'TF%s;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [Nombre, Nombre, Campos, Nombre, Nombre]);
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', Pas.Replace(#10, #13#10));
  Result := Ruta;
end;

function TDesignerOrden.HijosDePanel(const Ruta: string): TArray<string>;
begin
  // los objetos de segundo nivel (4 espacios): los hijos de Panel1
  Result := Todas(DeUtf8(BytesDe(Ruta)), '(?m)^    object (\w+):');
end;

procedure TDesignerOrden.Mide;
begin
  var DFM := Jaula + '\UOrden.dfm';
  EscribeCrudo(DFM, 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Form1'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Label1: TLabel'#13#10'    Left = 8'#13#10'    Top ' +
      '= 8'#13#10'    Caption = ''L'''#13#10'  end'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top ' +
      '= 40'#13#10'    TabOrder = 0'#13#10'  end'#13#10'  object Panel1: TPanel'#13#10'    Left = 100'#13#10'    Top = ' +
      '40'#13#10'    TabOrder = 1'#13#10'    object Button3: TButton'#13#10'      Left = 4'#13#10'      Top = 4'#13#10' ' +
      '     TabOrder = 0'#13#10'    end'#13#10'  end'#13#10'  object Button2: TButton'#13#10'    Left = 8'#13#10'    ' +
      'Top = 80'#13#10'    TabOrder = 2'#13#10'  end'#13#10'  object Timer1: TTimer'#13#10'    Left = 200'#13#10'    ' +
      'Top = 8'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UOrden.pas', 'unit UOrden;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, ' +
      'Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;'#13#10#13#10'type'#13#10'  TForm1 = class(TForm)'#13#10'    ' +
      'Label1: TLabel;'#13#10'    Button1: TButton;'#13#10'    Panel1: TPanel;'#13#10'    Button3: TButton;'#13#10'    ' +
      'Button2: TButton;'#13#10'    Timer1: TTimer;'#13#10'  end;'#13#10#13#10'var'#13#10'  Form1: ' +
      'TForm1;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var FMX := Jaula + '\UOrdenF.fmx';
  EscribeCrudo(FMX, 'object Form1: TForm1'#13#10'  Caption = ''Form1'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth ' +
      '= 300'#13#10'  object Rect1: TRectangle'#13#10'    Position.X = 10.000000000000000000'#13#10'    Position.Y = ' +
      '10.000000000000000000'#13#10'  end'#13#10'  object Timer1: TTimer'#13#10'  end'#13#10'  object Button1: ' +
      'TButton'#13#10'    TabOrder = 0'#13#10'  end'#13#10'  object ActionList1: TActionList'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UOrdenF.pas', 'unit UOrdenF;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, ' +
      'FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls, FMX.Objects, FMX.ActnList;'#13#10#13#10'type'#13#10'  TForm1 = ' +
      'class(TForm)'#13#10'    Rect1: TRectangle;'#13#10'    Timer1: TTimer;'#13#10'    Button1: TButton;'#13#10'    ' +
      'ActionList1: TActionList;'#13#10'  end;'#13#10#13#10'var'#13#10'  Form1: ' +
      'TForm1;'#13#10#13#10'implementation'#13#10#13#10'{$R *.fmx}'#13#10#13#10'end.'#13#10);
  var Barra := Jaula + '\UBarra.dfm';
  EscribeCrudo(Barra, 'object FormB: TFormB'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''B'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object ToolBar1: TToolBar'#13#10'    Left = 0'#13#10'    ' +
      'Top = 0'#13#10'    Width = 300'#13#10'    Height = 29'#13#10'    Caption = ''ToolBar1'''#13#10'    TabOrder = ' +
      '0'#13#10'    object ToolButton1: TToolButton'#13#10'      Left = 0'#13#10'      Top = 0'#13#10'      Caption = ' +
      '''ToolButton1'''#13#10'    end'#13#10'    object ComboBox1: TComboBox'#13#10'      Left = 23'#13#10'      Top = ' +
      '0'#13#10'      Width = 145'#13#10'      Height = 23'#13#10'      TabOrder = 0'#13#10'    end'#13#10'    object ' +
      'ToolButton2: TToolButton'#13#10'      Left = 168'#13#10'      Top = 0'#13#10'      Caption = ' +
      '''ToolButton2'''#13#10'    end'#13#10'  end'#13#10'end'#13#10);
  // la pareja heredada: el ancestro con Button1, la hija con un nuevo [0] y otro detras
  EscribeCrudo(Jaula + '\UBaseO.dfm', 'object FormBaseO: TFormBaseO'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption ' +
      '= ''Base'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Button1: TButton'#13#10'    ' +
      'Left = 8'#13#10'    Top = 8'#13#10'    Caption = ''Button1'''#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UBaseO.pas', 'unit UBaseO;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormBaseO = class(TForm)'#13#10'    Button1: TButton;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var Hija := Jaula + '\UHijaO.dfm';
  EscribeCrudo(Hija, 'inherited FormHijaO: TFormHijaO'#13#10'  Caption = ''Hija'''#13#10'  object ButtonX: TButton ' +
      '[0]'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    Caption = ''ButtonX'''#13#10'    TabOrder = 1'#13#10'  ' +
      'end'#13#10'  object ButtonY: TButton'#13#10'    Left = 8'#13#10'    Top = 80'#13#10'    Caption = ' +
      '''ButtonY'''#13#10'    TabOrder = 2'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UHijaO.pas', 'unit UHijaO;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls, UBaseO;'#13#10#13#10'type'#13#10'  TFormHijaO = class(TFormBaseO)'#13#10'    ButtonX: ' +
      'TButton;'#13#10'    ButtonY: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10);
  var Raro := Jaula + '\URaro.dfm';
  EscribeCrudo(Raro, 'object FormR: TFormR'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = 200'#13#10'  ' +
      'ClientWidth = 300'#13#10'  object Raro1: TClaseQueNoExisteEnNingunPaquete'#13#10'    Left = 8'#13#10'    Top = ' +
      '8'#13#10'  end'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    TabOrder = ' +
      '0'#13#10'  end'#13#10'end'#13#10);
  // revisor 5: A1 (un hermano con acento: el protocolo del ayudante en ANSI lo perdia), M3 (un fichero que ya no estaba en el
  // orden del IDE), M4 (una heredada donde decide el ANCESTRO, que solo llega copiado a la carpeta de la llamada), A2 (el
  // ancestro en OTRA carpeta: el juez juzgaria un form a medias), M2 (un padre de una clase que ningun paquete carga)
  var BOM := 'ï»¿';
  var Acento := Jaula + '\UAcentoO.dfm';
  EscribeCrudo(Acento, BOM + AUtf8('object FormA: TFormA'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = ' +
      '200'#13#10'  ClientWidth = 300'#13#10'  object LblDirección: TLabel'#13#10'    Left = 8'#13#10'    Top = ' +
      '8'#13#10'  end'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    TabOrder = ' +
      '0'#13#10'  end'#13#10'end'#13#10));
  var Desorden := Jaula + '\UDesorden.dfm';
  EscribeCrudo(Desorden, 'object FormD: TFormD'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = 200'#13#10'  ' +
      'ClientWidth = 300'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    TabOrder = ' +
      '0'#13#10'  end'#13#10'  object Button2: TButton'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    TabOrder = ' +
      '1'#13#10'  end'#13#10'  object Label9: TLabel'#13#10'    Left = 8'#13#10'    Top = 80'#13#10'  end'#13#10'end'#13#10);
  // el que se borra mientras juzga el renderizador (O20)
  var Borra_ := Jaula + '\UBorra.dfm';
  EscribeCrudo(Borra_, 'object FormB: TFormB'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = 200'#13#10'  ' +
      'ClientWidth = 300'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    TabOrder = ' +
      '0'#13#10'  end'#13#10'  object Button2: TButton'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    TabOrder = ' +
      '1'#13#10'  end'#13#10'end'#13#10);
  var Hijap := Jaula + '\UHijaP.dfm';
  EscribeCrudo(Hijap, 'inherited FormHijaP: TFormHijaP'#13#10'  Caption = ''HijaP'''#13#10'  inherited Button1: ' +
      'TButton'#13#10'    Caption = ''X'''#13#10'  end'#13#10'  object ButtonN: TButton'#13#10'    Left = 8'#13#10'    ' +
      'Top = 80'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UHijaP.pas', 'unit UHijaP;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls, UBaseO;'#13#10#13#10'type'#13#10'  TFormHijaP = class(TFormBaseO)'#13#10'    ButtonN: ' +
      'TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var Comun := Jaula + '\comun';
  var APP := Jaula + '\app';
  CreaCarpeta(Comun);
  CreaCarpeta(APP);
  EscribeCrudo(Comun + '\UBaseQ.dfm', 'object FormBaseQ: TFormBaseQ'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    ' +
      'Top = 8'#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Comun + '\UBaseQ.pas', 'unit UBaseQ;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormBaseQ = class(TForm)'#13#10'    Button1: TButton;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var Hijaq := APP + '\UHijaQ.dfm';
  EscribeCrudo(Hijaq, 'inherited FormHijaQ: TFormHijaQ'#13#10'  Caption = ''HijaQ'''#13#10'  inherited Button1: ' +
      'TButton'#13#10'    Caption = ''X'''#13#10'  end'#13#10'  object ButtonN: TButton'#13#10'    Left = 8'#13#10'    ' +
      'Top = 80'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(APP + '\UHijaQ.pas', 'unit UHijaQ;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls, UBaseQ;'#13#10#13#10'type'#13#10'  TFormHijaQ = class(TFormBaseQ)'#13#10'    ButtonN: ' +
      'TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  // el ancestro en OTRA carpeta y el delta SIN ningun inherited: solo PARTIAL= lo dice (revisor 6, A2)
  var Hijar := APP + '\UHijaR.dfm';
  EscribeCrudo(Hijar, 'inherited FormHijaR: TFormHijaR'#13#10'  Caption = ''HijaR'''#13#10'  object ButtonA: TButton ' +
      '[1]'#13#10'    Left = 8'#13#10'    Top = 80'#13#10'    TabOrder = 1'#13#10'  end'#13#10'  object ButtonB: ' +
      'TButton'#13#10'    Left = 8'#13#10'    Top = 120'#13#10'    TabOrder = 2'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(APP + '\UHijaR.pas', 'unit UHijaR;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls, UBaseQ;'#13#10#13#10'type'#13#10'  TFormHijaR = class(TFormBaseQ)'#13#10'    ButtonA: ' +
      'TButton;'#13#10'    ButtonB: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10);
  // 'inherited' y su ancestro es del MARCO (TForm): no tiene fichero ni componentes - lo dice la cadena de la clase que crea
  // el ayudante, no una lista (O21)
  var Hijas := Jaula + '\UHijaS.dfm';
  EscribeCrudo(Hijas, 'inherited FormHijaS: TFormHijaS'#13#10'  Caption = ''HijaS'''#13#10'  object Button1: ' +
      'TButton'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    TabOrder = 0'#13#10'  end'#13#10'  object Button2: ' +
      'TButton'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UHijaS.pas', 'unit UHijaS;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormHijaS = class(TForm)'#13#10'    Button1: TButton;'#13#10'    ' +
      'Button2: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  // un MODULO de datos 'inherited' de TDataModule: el ayudante lo carga en la form oculta y TDataModule tambien es raiz del
  // marco (revisor 7, M1: con la cadena de la raiz sola se perdia)
  var Dmhija := Jaula + '\UDMHija.dfm';
  EscribeCrudo(Dmhija, 'inherited DMHija: TDMHija'#13#10'  object Timer1: TTimer'#13#10'    Left = 8'#13#10'    Top = ' +
      '8'#13#10'  end'#13#10'  object Timer2: TTimer'#13#10'    Left = 40'#13#10'    Top = 8'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UDMHija.pas', 'unit UDMHija;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, ' +
      'Vcl.ExtCtrls;'#13#10#13#10'type'#13#10'  TDMHija = class(TDataModule)'#13#10'    Timer1: TTimer;'#13#10'    ' +
      'Timer2: TTimer;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var Padreraro := Jaula + '\UPadreRaro.dfm';
  EscribeCrudo(Padreraro, 'object FormP: TFormP'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = 200'#13#10'  ' +
      'ClientWidth = 300'#13#10'  object Bar1: TBarraQueNoExisteEnNingunPaquete'#13#10'    Left = 0'#13#10'    Top = ' +
      '0'#13#10'    object Label1: TLabel'#13#10'      Left = 4'#13#10'      Top = 4'#13#10'    end'#13#10'    object ' +
      'Edit1: TEdit'#13#10'      Left = 40'#13#10'      Top = 4'#13#10'      TabOrder = 0'#13#10'    end'#13#10'  ' +
      'end'#13#10'end'#13#10);
  // O23 (1.18.1): un form cuyo Caption NOMBRA su propio fichero. El juez escribe la propuesta con el nombre del form en una
  // carpeta del temporal del servidor, y la puerta de literales tomaba esa carpeta de base: 'UNom.dfm' resolvia a la propia
  // propuesta, que la jaula no lee, y salia DSGN-115 falso (revisor de version de la 1.18.0, B2)
  var Unom := Jaula + '\UNom.dfm';
  EscribeCrudo(Unom, 'object FormN: TFormN'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''UNom.dfm'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    ' +
      'Top = 8'#13#10'    TabOrder = 0'#13#10'  end'#13#10'  object Button2: TButton'#13#10'    Left = 8'#13#10'    Top ' +
      '= 40'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UNom.pas', 'unit UNom;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, ' +
      'Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormN = class(TForm)'#13#10'    Button1: ' +
      'TButton;'#13#10'    Button2: TButton;'#13#10'  end;'#13#10#13#10'var'#13#10'  FormN: ' +
      'TFormN;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  // O23b (1.18.1) ...y ese salto es SOLO la propuesta. Desde V65 de la 1.24 el ayudante corre en un contenedor que no lee las
  // raices, y un Caption que nombra un fichero de FUERA, por su ruta entera o relativa a la carpeta del form, se ordena: decir
  // otra cosa segun si existe era un oraculo. DSGN-115 queda para lo que el contenedor SI lee, las carpetas del sistema (sin
  // este check, solo se media por preview; revisor de version de la 1.18.1) (cada uno en su PROPIA carpeta: el juez lee los
  // forms hermanos, copiados a su carpeta, y juzga sus literales - uno de fuera en JAIL negaba todos los demas checks, y los
  // dos juntos hacian que el absoluto tapase al relativo: la segunda ronda de revisores de la 1.18.1 lo midio)
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  EscribeDos(Fuera + '\x.txt', 'x');
  var Ufuera: TArray<string> := [FormConCaption('UFueraAbs', Format('''%s''', [Fuera + '\x.txt'])),
    FormConCaption('UFueraRel', '''..\..\fuera\x.txt''')];
  var Usistema := FormConCaption('USistema', Format('''%s''', [GetEnvironmentVariable('WINDIR') + '\win.ini']));
  // el juez es el renderizador
  Arranca([], 300);
  var R := Dsg(DFM, ['component', 'Button2', 'before', 'Button1']);
  var JLeido := J(R);
  Check('O1 VCL before=: Button2 delante de Button1 - el IDE lo guarda ahi (el TLabel sigue el primero)',
    Iguales(Orden(DFM), ['Label1', 'Button2', 'Button1', 'Panel1', 'Timer1']) and (JLeido['ordered'].Txt = 'Button2') and
    (JLeido['index'].Num = 2) and (JLeido['of'].Num = 5) and Es(JLeido['note'].Txt, SN_DESIGNER_ORDEN_NOTA),
    Dice([Junta(Orden(DFM)), Copy(R, 1, 300)]));
  R := Dsg(DFM, ['component', 'Button1', 'index', 4]);
  Check('O2 VCL index=4 (entre TODOS los hermanos): Button1 tras Panel1, delante del no visual',
    Iguales(Orden(DFM), ['Label1', 'Button2', 'Panel1', 'Button1', 'Timer1']) and (J(R)['index'].Num = 4),
    Dice([Junta(Orden(DFM)), Copy(R, 1, 300)]));
  var Antes := BytesDe(DFM);
  var R1 := Dsg(DFM, ['component', 'Label1', 'after', 'Button1']);
  var R2 := Dsg(DFM, ['component', 'Timer1', 'before', 'Button2']);
  var R3 := Dsg(DFM, ['component', 'Label1', 'after', 'Timer1']);
  Check('O3 lo que el IDE no guardaria se niega con SU orden (DSGN-136): un grafico tras una ventana, un no visual ' +
      'delante, un grafico tras el no visual; nada escrito', Todos([R1, R2, R3], function(const XLeido: string): Boolean
begin
  Result := Abre(XLeido, SR_DESIGNER_ORDEN_EL_IDE_FMT);
end) and R1.Contains('Label1, Button2, Panel1, Button1, Timer1') and (BytesDe(DFM) = Antes),
  Dice([Copy(R1, 1, 300), Copy(R2, 1, 200), Copy(R3, 1, 200)]));
  var Malos: TArray<string> := [Dsg(DFM, ['component', 'Button3', 'before', 'Button1']),
    Dsg(DFM, ['component', 'Button2', 'index', 9]), Dsg(DFM, ['component', 'Button2', 'index', 0]),
    Dsg(DFM, ['component', 'Button2', 'index', 2]), Dsg(DFM, ['component', 'Button2', 'before', 'Button2']),
    Dsg(DFM, ['component', 'Button2', 'before', 'Button1', 'after', 'Panel1']),
    Dsg(DFM, ['component', 'Button2', 'index', 2, 'prop', 'Caption', 'value', 'x']),
    Dsg(DFM, ['component', 'Button2', 'before', 'Form1'])];
  Check('O4 no hermanos (137, tambien la raiz), index fuera y index=0 (138), ya en su sitio (141, sin escribir), si ' +
      'mismo (139), dos a la vez y con prop (135); nada escrito', Abre(Malos[0], SR_DESIGNER_ORDEN_NO_HERMANO_FMT) and
    Abre(Malos[1], SR_DESIGNER_ORDEN_INDICE_FMT) and Abre(Malos[2], SR_DESIGNER_ORDEN_INDICE_FMT) and
    Abre(Malos[3], SN_DESIGNER_ORDEN_YA_ESTA_FMT) and Abre(Malos[4], SR_DESIGNER_ORDEN_SI_MISMO_FMT) and
    Abre(Malos[5], SR_DESIGNER_ORDEN_SOLO) and Abre(Malos[6], SR_DESIGNER_ORDEN_SOLO) and
    Abre(Malos[7], SR_DESIGNER_ORDEN_NO_HERMANO_FMT) and Malos[7].Contains('it is the form itself') and (BytesDe(DFM) = Antes),
    Junta(Cada(Malos, function(M: string): string
begin
  Result := Copy(M, 1, 120);
end)));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM], 200);
  var T := DeUtf8(BytesDe(DFM));
  var Dentro_ := (T.IndexOf('  object Panel1') < T.IndexOf('    object Button3')) and
    (T.IndexOf('    object Button3') < T.IndexOf('  object Button1'));
  // el lint CONTESTA (un lint que caia no traia DSGN-123 y pasaba)
  Check('O5 el form reordenado lo lee el parser del IDE (lint sin DSGN-123) y Button3 sigue dentro de Panel1',
    (Abre(R, SN_DESIGNER_LINT_OK_FMT) or Abre(R, SN_DESIGNER_LINT_BAD_FMT)) and not Es(R, SN_DSGN_PARSER_FMT) and Dentro_,
    Copy(R, 1, 300));
  // O6 revisor 4, M2: en un TToolBar el orden del fichero ES la posicion del boton y mezcla botones y controles con ventana -
  // una lista propia lo negaba; el juez lo deja
  R := Dsg(Barra, ['component', 'ComboBox1', 'before', 'ToolButton1']);
  Check('O6 TToolBar: un TComboBox delante de un TToolButton se guarda (el IDE lo respeta)', not Fallo(R) and
    (J(R)['ordered'].Txt = 'ComboBox1') and Iguales(Hijos(Barra, 'ToolBar1'), ['ComboBox1', 'ToolButton1', 'ToolButton2']),
    Dice([Junta(Hijos(Barra, 'ToolBar1')), Copy(R, 1, 400)]));
  // O7 revisor 4, M1: en una form heredada un nuevo delante de los del ancestro lleva [n], y TReader coloca por el [n], no por
  // el texto: el juez lo ve (copiados a su carpeta: el ancestro y el .pas de verdad)
  Antes := BytesDe(Hija);
  R := Dsg(Hija, ['component', 'ButtonY', 'before', 'ButtonX']);
  Check('O7 form heredada: ButtonY delante de ButtonX [0] no se sostiene (el IDE coloca por el [n]); nada escrito',
    Abre(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and (BytesDe(Hija) = Antes), Copy(R, 1, 400));
  // O8 una clase que ningun paquete tiene: donde la escribiria el IDE no se puede preguntar
  Antes := BytesDe(Raro);
  R := Dsg(Raro, ['component', 'Button1', 'before', 'Raro1']);
  Check('O8 un hermano de una clase que ningun paquete carga: DSGN-140, nada escrito',
    Abre(R, SR_DESIGNER_ORDEN_SIN_CLASE_FMT) and R.Contains('TClaseQueNoExisteEnNingunPaquete') and (BytesDe(Raro) = Antes),
    Copy(R, 1, 400));
  R := Dsg(Acento, ['component', 'Button1', 'before', 'LblDirección']);
  Check('O9 un hermano con acento (A1): el juez lo ve entero y niega poner el boton delante del TLabel',
    Abre(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and R.Contains('LblDirección, Button1'), Copy(R, 1, 400));
  R := Dsg(Desorden, ['component', 'Button2', 'before', 'Button1']);
  Check('O10 un fichero que ya no estaba en el orden del IDE (un TLabel al final): Button2 delante de Button1 se guarda ' +
      '- solo cuenta el hermano que salta (M3)', not Fallo(R) and Iguales(Orden(Desorden), ['Button2', 'Button1', 'Label9']),
    Dice([Junta(Orden(Desorden)), Copy(R, 1, 400)]));
  Antes := BytesDe(Desorden);
  R := Dsg(Desorden, ['component', 'Label9', 'after', 'Button2']);
  Check('O17 ...pero la REFERENCIA cuenta siempre: Label9 detras de Button2 el IDE lo guarda delante - DSGN-136, nada ' +
      'escrito (revisor 6, A1)', Abre(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and (BytesDe(Desorden) = Antes), Copy(R, 1, 400));
  R := Dsg(Desorden, ['component', 'Label9', 'index', 2]);
  Check('O18 ...e index es una POSICION: Label9 en la 2 el IDE lo deja en la 1 - DSGN-136 (revisor 6, A1)',
    Abre(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and (BytesDe(Desorden) = Antes), Copy(R, 1, 400));
  Antes := BytesDe(Hijap);
  R := Dsg(Hijap, ['component', 'ButtonN', 'before', 'Button1']);
  Check('O11 heredada: un nuevo delante de un heredado no se sostiene - lo dice el ANCESTRO, que llega copiado a la ' +
      'carpeta de la llamada (M4: sin el, el juez diria DSGN-143)', Abre(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and
    (BytesDe(Hijap) = Antes), Copy(R, 1, 400));
  Antes := BytesDe(Hijaq);
  R := Dsg(Hijaq, ['component', 'ButtonN', 'before', 'Button1']);
  // (desde el revisor 6 lo dice PARTIAL= y nombra el ANCESTRO; la regla de "un hermano escrito que falta" queda detras como
  // cinturon: sin un ancestro sin leer no hay forma de provocarla)
  Check('O12 heredada con el ancestro en OTRA carpeta: el juez juzgaria un form a medias - DSGN-143 nombrando el ' +
      'ancestro, nada escrito (A2)', Abre(R, SR_DESIGNER_ORDEN_INCOMPLETO_FMT) and R.Contains('TFormBaseQ') and
    (BytesDe(Hijaq) = Antes), Copy(R, 1, 400));
  Antes := BytesDe(Hijar);
  R := Dsg(Hijar, ['component', 'ButtonB', 'before', 'ButtonA']);
  Check('O19 ...tambien si el delta no trae ningun heredado: el ayudante dice sin que ancestro leyo (PARTIAL=) - ' +
      'DSGN-143 nombrandolo, nada escrito (revisor 6, A2)', Abre(R, SR_DESIGNER_ORDEN_INCOMPLETO_FMT) and
    R.Contains('TFormBaseQ') and (BytesDe(Hijar) = Antes), Copy(R, 1, 400));
  R := Dsg(Hijas, ['component', 'Button2', 'before', 'Button1']);
  Check('O21 ...pero un ancestro del MARCO (TForm) no es un form a medias: se ordena (la cadena de la clase cargada, no ' +
      'una lista)', (J(R)['ordered'].Txt = 'Button2') and Iguales(Orden(Hijas), ['Button2', 'Button1']), Copy(R, 1, 400));
  R := Dsg(Dmhija, ['component', 'Timer2', 'before', 'Timer1']);
  Check('O22 ...ni uno de TDataModule (un modulo de datos, cargado en la form oculta): se ordena (revisor 7, M1)',
    (J(R)['ordered'].Txt = 'Timer2') and Iguales(Orden(Dmhija), ['Timer2', 'Timer1']), Copy(R, 1, 400));
  R := Dsg(Unom, ['component', 'Button2', 'before', 'Button1']);
  Check('O23 un Caption que nombra el fichero del propio form no es un literal de fuera: se ordena (daba DSGN-115 por ' +
      'la propuesta del juez en el temporal; revisor de version de la 1.18.0, B2)', (J(R)['ordered'].Txt = 'Button2') and
    Iguales(Orden(Unom), ['Button2', 'Button1']), Copy(R, 1, 400));
  var Malas: TArray<string> := nil;
  for var F in Ufuera do
  begin
    R := Dsg(F, ['component', 'Button2', 'before', 'Button1']);
    if (J(R)['ordered'].Txt <> 'Button2') or not Iguales(Orden(F), ['Button2', 'Button1']) then
      Malas := Malas + [Junta([ExtractFileName(F), Copy(R, 1, 200)])];
  end;
  Check('O23b ...y uno que nombra un fichero de FUERA (por su ruta entera o relativa al form) tambien se ordena: el ' +
      'contenedor no lo lee, y negarlo por existir era un oraculo (V65)', Malas = nil, Junta(Malas));
  Antes := BytesDe(Usistema);
  R := Dsg(Usistema, ['component', 'Button2', 'before', 'Button1']);
  Check('O23c ...pero uno de lo que el contenedor SI lee, el sistema, es DSGN-115 por set before=, y el form no cambia',
    Abre(R, SR_DESIGNER_LITERAL_FUERA_FMT) and (BytesDe(Usistema) = Antes), Copy(R, 1, 300));
  Antes := BytesDe(Padreraro);
  R := Dsg(Padreraro, ['component', 'Label1', 'after', 'Edit1']);
  Check('O13 el PADRE de una clase que ningun paquete carga: DSGN-140 nombrando al padre (M2)',
    Abre(R, SR_DESIGNER_ORDEN_SIN_CLASE_FMT) and R.Contains('TBarraQueNoExisteEnNingunPaquete') and
    (BytesDe(Padreraro) = Antes), Copy(R, 1, 400));
  // '(unnamed X #n)' es la clave de un hijo SIN Name en las listas de DSGN-136/143, no un Name: before=/after= no pueden
  // senalarlo, y nadie lo decia (D5 de los revisores de cierre; DSGN-078 "no component" con la lista de nombres)
  Antes := BytesDe(DFM);
  R := Dsg(DFM, ['component', 'Button2', 'before', '(unnamed TTimer #1)']);
  // (revisor de baterias, 18-oct-2026) "nada escrito" se mide en los bytes, y los ids por su constante
  Check('O24 before= con la clave de un hijo sin nombre: DSGN-151 (no es un Name; index= o ponerle Name), nada escrito',
    Abre(R, SR_DESIGNER_ORDEN_REF_SIN_NOMBRE_FMT) and not Es(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and
    R.Contains('index=') and (BytesDe(DFM) = Antes), Copy(R, 1, 300));
  R := Dsg(DFM, ['component', 'Panel1', 'after', 'Button1']);
  T := DeUtf8(BytesDe(DFM));
  Check('O14 un bloque con hijos se mueve entero (Panel1 con Button3 dentro, tras Button1) (B4)', not Fallo(R) and
    Iguales(Orden(DFM), ['Label1', 'Button2', 'Button1', 'Panel1', 'Timer1']) and
    (T.IndexOf('  object Panel1') < T.IndexOf('    object Button3')) and
    (T.IndexOf('    object Button3') < T.IndexOf('  object Timer1')), Dice([Junta(Orden(DFM)), Copy(R, 1, 300)]));
  R := Dsg(FMX, ['component', 'Timer1', 'after', 'Button1']);
  Check('F1 FMX: un TTimer tras un TButton (los dos TFmxObject) se guarda; el TActionList sigue el ultimo',
    Iguales(Orden(FMX), ['Rect1', 'Button1', 'Timer1', 'ActionList1']) and (J(R)['ordered'].Txt = 'Timer1'),
    Dice([Junta(Orden(FMX)), Copy(R, 1, 300)]));
  R := Dsg(FMX, ['component', 'Rect1', 'index', 3]);
  Check('F2 FMX index=3: el rectangulo el tercero', Iguales(Orden(FMX), ['Button1', 'Timer1', 'Rect1', 'ActionList1']),
    Dice([Junta(Orden(FMX)), Copy(R, 1, 300)]));
  Antes := BytesDe(FMX);
  R := Dsg(FMX, ['component', 'ActionList1', 'before', 'Button1']);
  Check('F3 FMX: un TActionList (no TFmxObject) delante de un TButton se niega con el orden del IDE',
    Abre(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and (BytesDe(FMX) = Antes), Copy(R, 1, 300));
  // A3: el juez corre SIN el cerrojo; si el form cambia mientras juzga, no se escribe encima (DSGN-144). La propuesta vive en
  // una carpeta __tmp- del temporal del servidor mientras corre el renderizador: al verla, se toca
  Tmp := ExtractFileDir(Exe) + '\' + TEMPORALES;
  var Viejo := BytesDe(DFM);
  var Tocado := StringReplace(Viejo, 'Caption = ''L'''#13#10, 'Caption = ''LZ'''#13#10, []);
  var Vista: Boolean;
  MientrasJuzga(Vista, R, DFM, ['component', 'Button1', 'before', 'Button2'],
    procedure
begin
  EscribeAunqueLoLean(DFM, Tocado);
end);
  Check('O16 el form cambia mientras juzga el renderizador: DSGN-144 y el cambio ajeno sigue ahi (A3)', Vista and
    (Tocado <> Viejo) and Abre(R, SR_DESIGNER_ORDEN_CAMBIO_FMT) and (BytesDe(DFM) = Tocado), Dice([Vista, Copy(R, 1, 300)]));
  MientrasJuzga(Vista, R, Borra_, ['component', 'Button2', 'before', 'Button1'], procedure
begin
  Borra(Borra_);
end);
  Check('O20 ...y si lo BORRAN mientras juzga, DSGN-144 y no una excepcion cruda (revisor 6, B2)', Vista and
    Abre(R, SR_DESIGNER_ORDEN_CAMBIO_FMT) and not Existe(Borra_), Dice([Vista, Copy(R, 1, 300)]));
  // O24 (1.18.1) ...y si lo que cambia es la UNIDAD (un insert la lee para su campo), DSGN-144 la nombra a ella: nombraba
  // siempre el form (revisor de version de la 1.18.0, B3)
  var UnomPAS := Jaula + '\UNom.pas';
  var AntesDfm := BytesDe(Unom);
  var ViejoPas := BytesDe(UnomPAS);
  var TocadoPas := StringReplace(ViejoPas, 'end.'#13#10, '// cambiado mientras juzga'#13#10'end.'#13#10, []);
  MientrasJuzga(Vista, R, Unom, ['command', 'insert', 'classname', 'TButton'],
    procedure
begin
  EscribeAunqueLoLean(UnomPAS, TocadoPas);
end);
  Check('O24 ...y si cambia la UNIDAD mientras juzga un insert, DSGN-144 nombra UNom.pas (no el form) y no se escribe nada',
    Vista and (TocadoPas <> ViejoPas) and Abre(R, SR_DESIGNER_ORDEN_CAMBIO_FMT) and R.Contains('UNom.pas changed') and
    (BytesDe(Unom) = AntesDfm) and (BytesDe(UnomPAS) = TocadoPas), Dice([Vista, Copy(R, 1, 300)]));
  // I1-I4: insert y set parent= donde lo deja el IDE (3.11, dos llamadores mas)
  var Panel := '''
      object Panel1: TPanel
        Left = 8
        Top = 8
        Width = 200
        Height = 150
        TabOrder = 0
        object Button1: TButton
          Left = 8
          Top = 8
          TabOrder = 0
        end
        object Button2: TButton
          Left = 8
          Top = 40
          TabOrder = 1
        end

    ''';
  var INS := FormConUnidad('UIns', '''
    object FUIns: TFUIns
      Left = 0
      Top = 0
      Caption = 'I'
      ClientHeight = 200
      ClientWidth = 300

    ''' + Panel + '''
      end
      object Label9: TLabel
        Left = 220
        Top = 8
        Caption = 'mover'
      end
    end

    ''', '''
        Panel1: TPanel;
        Button1: TButton;
        Button2: TButton;
        Label9: TLabel;

    ''');
  R := Llama('delphi_designer', ['command', 'insert', 'path', INS, 'classname', 'TLabel', 'component', 'LabelNuevo', 'parent',
    'Panel1'], 240);
  Check('I1 insert de un TLabel en un panel con TButton: delante de ellos, donde lo escribe el IDE (era el ultimo)',
    Iguales(HijosDePanel(INS), ['LabelNuevo', 'Button1', 'Button2']) and not J(R).Trae('orderNote'),
    Dice([Junta(HijosDePanel(INS)), Copy(R, 1, 300)]));
  R := Llama('delphi_designer', ['command', 'insert', 'path', INS, 'classname', 'TButton', 'component', 'Button3', 'parent',
    'Panel1'], 240);
  Check('I2 ...y un TButton, el ultimo: el IDE tambien lo deja ahi (guarda)',
    Iguales(HijosDePanel(INS), ['LabelNuevo', 'Button1', 'Button2', 'Button3']) and not J(R).Trae('orderNote'),
    Dice([Junta(HijosDePanel(INS)), Copy(R, 1, 300)]));
  R := Dsg(INS, ['component', 'Label9', 'parent', 'Panel1']);
  Check('I3 set parent= de un TLabel a ese panel: delante de los TButton, tras el otro TLabel (era el ultimo)',
    Iguales(HijosDePanel(INS), ['LabelNuevo', 'Label9', 'Button1', 'Button2', 'Button3']) and
    (J(R)['moved'].Txt = 'Label9') and not J(R).Trae('orderNote'), Dice([Junta(HijosDePanel(INS)), Copy(R, 1, 300)]));
  // I5: un fichero que ya NO estaba en el orden del IDE (un TLabel detras de un TButton, como lo dejaba el insert de antes):
  // el nuevo TLabel va DETRAS del TLabel que el IDE escribe justo delante - delante del TButton lo ponia debajo del otro
  // TLabel, otro z-order (revisor del 17f4edd, M1)
  Desorden := FormConUnidad('UDesorden', '''
    object FUDesorden: TFUDesorden
      Left = 0
      Top = 0
      Caption = 'D'
      ClientHeight = 200
      ClientWidth = 300
      object Panel1: TPanel
        Left = 8
        Top = 8
        Width = 200
        Height = 150
        TabOrder = 0
        object Button1: TButton
          Left = 8
          Top = 8
          TabOrder = 0
        end
        object LabelA: TLabel
          Left = 8
          Top = 60
          Caption = 'A'
        end
      end
    end

    ''', '''
        Panel1: TPanel;
        Button1: TButton;
        LabelA: TLabel;

    ''');
  R := Llama('delphi_designer', ['command', 'insert', 'path', Desorden, 'classname', 'TLabel', 'component', 'LabelB', 'parent',
    'Panel1'], 240);
  Check('I5 en un fichero fuera del orden del IDE, el TLabel nuevo detras del TLabel que el IDE escribe delante (su z-order)',
    Iguales(HijosDePanel(Desorden), ['Button1', 'LabelA', 'LabelB']) and not J(R).Trae('orderNote'),
    Dice([Junta(HijosDePanel(Desorden)), Copy(R, 1, 300)]));
  Raro := FormConUnidad('URaro', '''
    object FURaro: TFURaro
      Left = 0
      Top = 0
      Caption = 'R'
      ClientHeight = 200
      ClientWidth = 300

    ''' + Panel + '''
        object Raro1: TClaseQueNingunPaqueteCarga
          Left = 8
          Top = 80
        end
      end
    end

    ''', '''
        Panel1: TPanel;
        Button1: TButton;
        Button2: TButton;

    ''');
  R := Llama('delphi_designer', ['command', 'insert', 'path', Raro, 'classname', 'TLabel', 'component', 'LabelRaro', 'parent',
    'Panel1'], 240);
  Check('I4 con un hermano que ningun paquete carga, el juez no contesta: el ultimo, y lo dice (DSGN-145, con SU ' +
      'motivo: DSGN-140)', Iguales(HijosDePanel(Raro), ['Button1', 'Button2', 'Raro1', 'LabelRaro']) and
    Abre(J(R)['orderNote'].Txt, SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT) and
    Es(J(R)['orderNote'].Txt, SR_DESIGNER_ORDEN_SIN_CLASE_FMT), Dice([Junta(HijosDePanel(Raro)), Copy(R, 1, 400)]));
  // I7: en una form heredada cuyo ancestro tiene su TLabel, el juez CONTESTA y el ancla que da puede ser un hijo del ancestro
  // que la form no escribe: DSGN-145 decia que el renderizador no habia cargado el form, y era falso (revisor de version de la
  // 1.18.0). Ahora se compara con los hijos que estan en el texto
  EscribeCrudo(Jaula + '\UBaseL.dfm', 'object FormBaseL: TFormBaseL'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption ' +
      '= ''BaseL'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Label1: TLabel'#13#10'    ' +
      'Left = 8'#13#10'    Top = 8'#13#10'    Caption = ''L1'''#13#10'  end'#13#10'  object Button1: TButton'#13#10'    ' +
      'Left = 8'#13#10'    Top = 40'#13#10'    Caption = ''B1'''#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UBaseL.pas', 'unit UBaseL;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormBaseL = class(TForm)'#13#10'    Label1: TLabel;'#13#10'    ' +
      'Button1: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var Hijal := Jaula + '\UHijaL.dfm';
  EscribeCrudo(Hijal, 'inherited FormHijaL: TFormHijaL'#13#10'  Caption = ''HijaL'''#13#10'  object ButtonX: ' +
      'TButton'#13#10'    Left = 8'#13#10'    Top = 80'#13#10'    Caption = ''BX'''#13#10'    TabOrder = 1'#13#10'  ' +
      'end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UHijaL.pas', 'unit UHijaL;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls, UBaseL;'#13#10#13#10'type'#13#10'  TFormHijaL = class(TFormBaseL)'#13#10'    ButtonX: ' +
      'TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  R := Llama('delphi_designer', ['command', 'insert', 'path', Hijal, 'classname', 'TLabel', 'component', 'LabelN', 'parent',
    'FormHijaL'], 240);
  Check('I7 insert en una form heredada con un TLabel en el ancestro: el juez contesta y no hay DSGN-145',
    Crudo(Hijal).Contains('LabelN') and not J(R).Trae('orderNote') and not Fallo(R), Copy(R, 1, 400));
  // I6: set parent= de un componente que lleva [n] (su sitio entre los hijos del ancestro del padre VIEJO): el [n] no viaja -
  // TReader lo aplicaria en el padre nuevo y lo ponia el PRIMERO -, y el juez lo deja donde lo guarda el IDE, el ultimo de dos
  // TWinControl (revisor de version de la 1.18.0, medido)
  var Hijan := Jaula + '\UHijaN.dfm';
  EscribeCrudo(Hijan, 'inherited FormHijaN: TFormHijaN'#13#10'  Caption = ''HijaN'''#13#10'  object ButtonX: TButton ' +
      '[0]'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    Caption = ''ButtonX'''#13#10'    TabOrder = 1'#13#10'  ' +
      'end'#13#10'  object PanelN: TPanel'#13#10'    Left = 100'#13#10'    Top = 8'#13#10'    Width = 150'#13#10'    ' +
      'Height = 150'#13#10'    TabOrder = 2'#13#10'    object EditN: TEdit'#13#10'      Left = 8'#13#10'      Top = ' +
      '8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UHijaN.pas', 'unit UHijaN;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'Vcl.StdCtrls, Vcl.ExtCtrls, UBaseO;'#13#10#13#10'type'#13#10'  TFormHijaN = class(TFormBaseO)'#13#10'    ' +
      'ButtonX: TButton;'#13#10'    PanelN: TPanel;'#13#10'    EditN: TEdit;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  R := Dsg(Hijan, ['component', 'ButtonX', 'parent', 'PanelN']);
  var TLeido := Crudo(Hijan);
  Check('I6 set parent= de un componente con [0]: el [n] no viaja y queda el ultimo de su padre nuevo',
    (J(R)['moved'].Txt = 'ButtonX') and not TLeido.Contains('[0]') and TLeido.Contains('object ButtonX: TButton'#13#10) and
    (TLeido.IndexOf('object EditN') < TLeido.IndexOf('object ButtonX')), Dice([Copy(R, 1, 300), TLeido]));
  // B5: la carpeta de cada llamada del juez se borra siempre (en el temporal del SERVIDOR)
  var Quedan := Etapas;
  Check('O15 no queda ninguna carpeta __tmp- del juez en el temporal del servidor (B5)', Quedan = nil, Junta(Quedan));
  // O15b: las casas de los jueces vivos se van con el servidor (P3 de la 1.32.0)
  Cierra(Srv);
  Quedan := Entradas(ExtractFileDir(Exe) + '\' + TEMPORALES, CadenaDelFuente('Server/Lsp.Casa.pas', 'DESCARGA_PREFIJO') + '*');
  Check('O15b cerrado el servidor, no queda ninguna carpeta __tmp- en su temporal, tampoco la casa de un juez vivo',
    Quedan = nil, Junta(Quedan));
end;

initialization
  Apunta('designer_orden', 'designer orden', TDesignerOrden);

end.
