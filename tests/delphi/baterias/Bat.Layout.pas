unit Bat.Layout;

{ E2E battery for v0.70.0-beta - delphi_designer command=layout.

  The gap this closes, in the operator's words: an agent building a VCL/FMX form
  has the numbers - it wrote them - but not the arithmetic that turns
  Left/Top/Width/Height plus Align into a screen. A form can bind perfectly,
  compile, load, and still be a stack of controls on top of each other, a button
  of size zero, or a panel hanging off the edge of the window. Nothing in the
  build says a word about it.

  What is pinned here:
    L1  a form that is fine is reported fine - no false positives, which is the
        whole difference between a tool an agent trusts and one it learns to
        ignore
    L2  two free controls sharing pixels (one hides the other)
    L3  a control with a side of zero
    L4  a control that falls outside its container, nested containers included
    L5  Align resolved the way the VCL does it: each aligned child eats its band
        off the remaining client rectangle
    L6  a second alClient gets nothing
    L7  non-visual components (TTimer, TPopupMenu: Left/Top only, no size) are
        not geometry and are not judged
    L8  a size the .dfm does not write is declared unknown, never guessed at -
        by the text arithmetic; with the renderer it is MEASURED (R8 of 1.27)
    R8  with the renderer every judgment comes from the boxes the VCL measured,
        not from the text: a TLabel with AutoSize wider than the Width it wrote
    L9  the doctrine holds: read jail, text designers only, binary refused
    A2  FMX and VCL are judged by ONE judge of the measured boxes (1.27): a warning's
        coordinates are relative to the parent it names, and the children of a
        container that places them itself are not judged outside it, in both

  De tests\python\test_layout.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  GOOD = '''
    object FormMain: TFormMain
      Caption = 'Bien'
      ClientHeight = 300
      ClientWidth = 500
      object PanelTop: TPanel
        Align = alTop
        Width = 500
        Height = 40
        object BtnBuscar: TButton
          Left = 8
          Top = 8
          Width = 75
          Height = 25
        end
        object BtnLimpiar: TButton
          Left = 90
          Top = 8
          Width = 75
          Height = 25
        end
      end
      object StatusBar1: TStatusBar
        Align = alBottom
        Width = 500
        Height = 19
      end
      object Grid: TStringGrid
        Align = alClient
        Width = 500
        Height = 241
      end
      object Timer1: TTimer
        Left = 240
        Top = 120
      end
    end

    ''';
  OVER = '''
    object F: TF
      ClientHeight = 200
      ClientWidth = 400
      object BtnA: TButton
        Left = 10
        Top = 10
        Width = 100
        Height = 25
      end
      object BtnB: TButton
        Left = 60
        Top = 20
        Width = 100
        Height = 25
      end
    end

    ''';
  ZERO = '''
    object F: TF
      ClientHeight = 200
      ClientWidth = 400
      object Edt: TEdit
        Left = 10
        Top = 10
        Width = 0
        Height = 21
      end
    end

    ''';
  LA_OUT = '''
    object F: TF
      ClientHeight = 200
      ClientWidth = 400
      object Panel1: TPanel
        Align = alTop
        Width = 400
        Height = 50
        object BtnFuera: TButton
          Left = 360
          Top = 10
          Width = 120
          Height = 25
        end
        object BtnAlto: TButton
          Left = 10
          Top = 40
          Width = 75
          Height = 25
        end
      end
    end

    ''';
  NOROOM = '''
    object F: TF
      ClientHeight = 100
      ClientWidth = 400
      object P1: TPanel
        Align = alTop
        Width = 400
        Height = 60
      end
      object P2: TPanel
        Align = alTop
        Width = 400
        Height = 60
      end
      object P3: TPanel
        Align = alTop
        Width = 400
        Height = 60
      end
    end

    ''';
  TWOCLIENT = '''
    object F: TF
      ClientHeight = 200
      ClientWidth = 400
      object M1: TMemo
        Align = alClient
        Width = 400
        Height = 200
      end
      object M2: TMemo
        Align = alClient
        Width = 400
        Height = 200
      end
    end

    ''';
  NOSIZE = '''
    object F: TF
      ClientHeight = 200
      ClientWidth = 400
      object Lbl: TLabel
        Left = 10
        Top = 10
        Width = 50
      end
    end

    ''';
  ITEMW = '''
    object F: TF
      ClientHeight = 200
      ClientWidth = 400
      object LV: TListView
        Left = 10
        Top = 10
        Height = 100
        Columns = <
          item
            Width = 999
          end>
      end
    end

    ''';
  NOFORM = '''
    object F: TF
      Caption = 'x'
      object B: TButton
        Left = 1
        Top = 1
        Width = 10
        Height = 10
      end
    end

    ''';
  LA_ETIQUETA = '''
    object FL: TFL
      ClientWidth = 400
      ClientHeight = 200
      object Label1: TLabel
        Left = 8
        Top = 12
        Width = 30
        Height = 15
        Caption = 'Nombre completo del cliente'
      end
      object Edit1: TEdit
        Left = 60
        Top = 8
        Width = 121
        Height = 23
        TabOrder = 0
      end
    end

    ''';

type
  TLayout = class(TPrueba)
  strict private
    BaseT: string;
    Dfms: TJSONObject;
    Texto_: Boolean;
    Srv_: TCliente;
    SrvT: TCliente;
    function Call(const Args: array of const): string;
    function Layout(const Name: string; const Body: string; ElTexto: Boolean = False; const Sub: string = ''): TJson;
    function AllText(const O: TJson; const Keys: TArray<string>): string;
    function EditFmx(const Nombre: string; X: Integer; Y: Integer; W: Integer): string;
    function RectFmx(const Nombre: string; X: Integer; Y: Integer; W: Integer; H: Integer): string;
    function Tramo_(const Avisos: TJson; const Empieza: string): string;
    function Dibujado(const Avisos: TJson; const Empieza: string): string;
    function L8(const Nombre: string): TJson;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLayout.SitioDelExe: string;
begin
  Result := '';
end;

function TLayout.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLayout.Call(const Args: array of const): string;
begin
  // toda la bateria habla con delphi_designer
  Result := Srv_.Call('delphi_designer', Args);
end;

function TLayout.Layout(const Name: string; const Body: string; ElTexto: Boolean = False; const Sub: string = ''): TJson;
begin
  // sub: una carpeta propia, sin los forms rotos de L9 al lado (el renderizador juzga los hermanos)
  var Dir := IfThen(ElTexto, BaseT, Base) + '\' + Sub;
  CreaCarpeta(Dir);
  var P := Dir + '\' + Name + '.dfm';
  Escribe(P, Body);
  var R: string;
  if ElTexto then
    R := SrvT.Call('delphi_designer', ['command', 'layout', 'path', P])
  else
    R := Call(['command', 'layout', 'path', P]);
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De(EnJson(Obj(['RAW', R]))));
  end;
end;

function TLayout.AllText(const O: TJson; const Keys: TArray<string>): string;
begin
  Result := EnJson(ListaDe(Cada(Keys, function(K: string): string
begin
  Result := O[K].Txt;
end)));
end;

function TLayout.EditFmx(const Nombre: string; X: Integer; Y: Integer; W: Integer): string;
begin
  Result := Format('      object %s: TEdit'#10'        TabOrder = 0'#10'        Position.X = %d.000000000000000000'#10' ' +
      '       Position.Y = %d.000000000000000000'#10'        Size.Width = %d.000000000000000000'#10'        Size.Height ' +
      '= 22.000000000000000000'#10'        Size.PlatformDefault = False'#10'      end'#10, [Nombre, X, Y, W]);
end;

function TLayout.RectFmx(const Nombre: string; X: Integer; Y: Integer; W: Integer; H: Integer): string;
begin
  Result := Format('    object %s: TRectangle'#10'      Position.X = %d.000000000000000000'#10'      Position.Y = ' +
      '%d.000000000000000000'#10'      Size.Width = %d.000000000000000000'#10'      Size.Height = ' +
      '%d.000000000000000000'#10'      Size.PlatformDefault = False'#10'    end'#10, [Nombre, X, Y, W, H]);
end;

function TLayout.Tramo_(const Avisos: TJson; const Empieza: string): string;
begin
  // el (x1,y1)-(x2,y2) del aviso que empieza por 'empieza'; None si no esta
  for var T in Avisos.Lista do
  begin
    if T.Txt.StartsWith(Empieza) then
    begin
      var MLeido := TRegEx.Match(T.Txt, 'from \((-?\d+),(-?\d+)\) to \((-?\d+),(-?\d+)\)');
      if MLeido.Success then
        Exit(string.Join(',', [MLeido.Groups[1].Value, MLeido.Groups[2].Value, MLeido.Groups[3].Value, MLeido.Groups[4].Value]))
      else
        Exit('');
    end;
  end;
  Result := '';
end;

function TLayout.Dibujado(const Avisos: TJson; const Empieza: string): string;
begin
  // el (x1,y1)-(x2,y2) que el aviso dice dibujado; None si no lo dice
  for var T in Avisos.Lista do
  begin
    if T.Txt.StartsWith(Empieza) then
    begin
      var MLeido := TRegEx.Match(T.Txt, 'only \((-?\d+),(-?\d+)\)-\((-?\d+),(-?\d+)\) of it is drawn');
      if MLeido.Success then
        Exit(string.Join(',', [MLeido.Groups[1].Value, MLeido.Groups[2].Value, MLeido.Groups[3].Value, MLeido.Groups[4].Value]))
      else
        Exit('');
    end;
  end;
  Result := '';
end;

function TLayout.L8(const Nombre: string): TJson;
begin
  Result := Layout(Nombre, Dfms.GetValue<string>(Nombre), Texto_, 'ronda8');
end;

procedure TLayout.Mide;
begin
  // un binario lo convierte el ayudante de 32 bits (V71)
  Srv_ := Arranca(['DELPHI_MCP_ROOTS=' + Base], 60);
  // el modo TEXTO, el que queda cuando el renderizador no contesta (la aritmetica de Walk): un servidor SIN renderizadores al
  // lado. Su doctrina se media en la misma carpeta que el otro y solo porque alli un form truncado (Trunc) hacia fallar al
  // renderizador: pasaba por casualidad
  BaseT := OtraCarpeta('layout-texto');
  SrvT := Arranca(['DELPHI_MCP_ROOTS=' + BaseT], 60, '', CopiaExe(BaseT, []));
  // L1/L5/L7 - a real, correct form: a top bar, a status bar, a grid filling the rest, buttons inside the bar, and a TTimer
  // that is not on screen at all.
  var O := Layout('Bien', GOOD);
  Check('L1 un form correcto sale limpio', O['clean'].Si, O.Txt);
  // (revisor de baterias de la 1.27) la caja del Grid, no clientWidth/clientHeight: esos los copia del .dfm y pasaban sin
  // resolver nada. El alClient empieza donde acaba la banda de arriba, acaba donde empieza la de abajo y ocupa el ancho entero
  var Bx := PorClave(O['boxes'].Lista, 'name');
  var G := Bx['Grid'];
  var Top := Bx['PanelTop'];
  var Bot := Bx['StatusBar1'];
  Check('L5 Align resuelto: el alClient recibe el hueco que queda', G.Algo and Top.Algo and Bot.Algo and
    (G['y'].Num = Top['y'].Num(0) + Top['h'].Num) and (G['y'].Num(0) + G['h'].Num(0) = Bot['y'].Num) and (G['x'].Num = 0) and
    (G['w'].Num = 500), O.Txt);
  Check('L7 un TTimer no tiene geometria que juzgar',
    not AllText(O, ['zeroSize', 'outsideParent', 'overlapping', 'clipped', 'sizeNotWritten']).Contains('Timer1'), O.Txt);
  // L2 - two free controls sharing pixels
  O := Layout('Over', OVER);
  Check('L2 dos controles solapados: uno tapa al otro', O['clean'].No and (Length(O['overlapping'].Lista) = 1) and
    O.Txt.Contains('BtnA') and O.Txt.Contains('BtnB'), O.Txt);
  // ...and two that merely touch do NOT overlap
  var Touch := OVER.Replace('Left = 60', 'Left = 110');
  O := Layout('Touch', Touch);
  Check('L2 dos controles pegados NO se solapan (sin falso positivo)', O['clean'].Si, O.Txt);
  // L3 - a side of zero
  O := Layout('Zero', ZERO);
  Check('L3 un control con un lado a cero', O['clean'].No and (Length(O['zeroSize'].Lista) = 1), O.Txt);
  // L4 - outside the container, and the container is a nested panel
  O := Layout('Out', LA_OUT);
  // (revisor de baterias, 18-oct-2026) el nombre DENTRO de outsideParent: en el JSON entero salian siempre (boxes trae todos
  // los controles), y con los dos botones fuera a la vez cada mitad pasaba por la otra
  var Fuera := O['outsideParent'].Txt;
  Check('L4 se sale por la derecha del panel que lo contiene', O['clean'].No and Fuera.Contains('BtnFuera') and
    Fuera.Contains('Panel1'), O.Txt);
  Check('L4 y tambien por abajo', Fuera.Contains('BtnAlto'), O.Txt);
  // en la VCL un contenedor recorta lo que se sale: esa parte no se ve (su texto lo dice; el de FMX no, V74i)
  Check('L4c en la VCL el aviso dice que esa parte no se ve',
    Alguno(O['outsideParent'].Textos, function(const T: string): Boolean
begin
  Result := T.StartsWith('BtnFuera') and T.Contains('not visible');
end), O.Txt);
  // L4b - negative coordinates count as outside too
  var NEG := LA_OUT.Replace('Left = 360', 'Left = -20').Replace('Left = 10', 'Left = 10');
  O := Layout('Neg', NEG);
  Check('L4 una coordenada negativa tambien se sale', O['clean'].No and O['outsideParent'].Txt.Contains('BtnFuera'), O.Txt);
  // L5 - aligned children eating the whole parent
  O := Layout('NoRoom', NOROOM);
  Check('L5 los alineados consumen el form y al siguiente no le queda sitio', O['clean'].No and
    (Length(O['clipped'].Lista) >= 1), O.Txt);
  // L6 - a second alClient
  O := Layout('TwoClient', TWOCLIENT);
  // (revisor de baterias, 18-oct-2026) la premisa ya no era la del servidor: un alClient toma TODO el hueco y dos se solapan
  // al 100% (lo mide tambien Bug3, con otro form); "M2 en el JSON" pasaba con cualquier respuesta
  Check('L6 dos alClient: el segundo tapa al primero al 100%', O['clean'].No and O['overlapping'].Txt.Contains('M2') and
    O['overlapping'].Txt.Contains('100%'), O.Txt);
  // L8 - a size the .dfm never wrote
  O := Layout('NoSize', NOSIZE, True);
  Check('L8 fixture: sin renderizador al lado, las cajas son las del texto', O['boxesFrom'].Txt = 'text', O.Txt);
  Check('L8 sin renderizador, un tamano no escrito se declara desconocido, no se inventa',
    (Length(O['sizeNotWritten'].Lista) = 1) and O['zeroSize'].Vacia, O.Txt);
  O := Layout('NoSize', NOSIZE);
  Bx := PorClave(O['boxes'].Lista, 'name');
  Check('L8 con el renderizador, ese tamano se MIDE: la caja con su alto y nada desconocido (R8)',
    (O['boxesFrom'].Txt = 'renderer') and (Bx['Lbl']['h'].Num(0) > 0) and O['sizeNotWritten'].Vacia and O['zeroSize'].Vacia,
    O.Txt);
  // L10 - el Width de un ITEM de coleccion no es el del objeto (2.2 de la 1.18.0: el lector propio de layout, PropRaw, lo
  // tomaba por suyo; ahora lee TStyleDoc.ValorDe, el nivel propio del objeto)
  O := Layout('ItemW', ITEMW, True);
  Check('L10 el Width de una columna no es el del control: su anchura sigue sin escribir, no se sale del form',
    AllText(O, ['sizeNotWritten']).Contains('LV') and not AllText(O, ['outsideParent', 'clipped']).Contains('LV'), O.Txt);
  O := Layout('ItemW', ITEMW);
  Bx := PorClave(O['boxes'].Lista, 'name');
  Check('L10 con el renderizador, la anchura es la que mide la VCL y no la de la columna (999): no se sale del form ni ' +
      'queda desconocida (R8)', (O['boxesFrom'].Txt = 'renderer') and (0 < Bx['LV']['w'].Num(0)) and
    (Bx['LV']['w'].Num(0) < 400) and not AllText(O, ['outsideParent', 'clipped', 'sizeNotWritten']).Contains('LV'), O.Txt);
  // a form that does not say how big it is
  O := Layout('NoForm', NOFORM, True);
  Check('un form sin tamano se dice, no se adivina', O['clean'].No and (Length(O['clipped'].Lista) = 1), O.Txt);
  O := Layout('NoForm', NOFORM);
  Check('un form sin tamano, con el renderizador: su area cliente es la que la VCL le da, medida y no estimada (R8)',
    (O['boxesFrom'].Txt = 'renderer') and (O['clientWidth'].Num(0) > 0) and (O['clientHeight'].Num(0) > 0) and
    not O.Trae('clientEstimated') and O['clean'].Si, O.Txt);
  // L9 - doctrine
  var R := Call(['command', 'layout', 'path', 'C:\Windows\win.ini']);
  Check('L9 fuera de la carcel: RECHAZADO', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 160));
  var P := Base + '\Bin.dfm';
  EscribeCrudo(P, 'ÿ'#10#0'FORMBIN'#0'TPF0'#8'TFormBin'#0);
  R := Call(['command', 'layout', 'path', P]);
  Check('L9 designer binario: RECHAZADO', Abre(R, SR_DSGN_BINARIO_DANADO_FMT), Copy(R, 1, 160));
  // ...y AL LADO deja sin renderizador a los forms de su carpeta QUE TOMAN una clase de ella: el ayudante puede cargar
  // cualquiera como frame o ancestro, y lo que no se puede juzgar no se le da (falla cerrado). DSGN-116 lo nombra: decia "the
  // form" y mandaba a mirar con tree o lint el pedido, que estaba bien (C1-11 de la 1.29). Los hermanos van a demanda (D4 de
  // la 1.35): a uno que no toma nada de su carpeta ni se le dan ni se le juzgan, y el roto de al lado ya no le quita el
  // renderizador
  O := Layout('JuntoAlRoto', '''
    object F: TF
      ClientWidth = 100
      ClientHeight = 100
    end

    ''');
  Check('L9b un .dfm danado al lado de uno que no toma nada de su carpeta: se mide con el renderizador (D4 de la 1.35; ' +
      'ROJO contra 41e0f2fd: sin renderizador, DSGN-116)', O['boxesFrom'].Txt = 'renderer', O.Txt);
  O := Layout('HeredaJuntoAlRoto', '''
    inherited H: TH
      ClientWidth = 100
      ClientHeight = 100
    end

    ''');
  var Nota := O['boxesNote'];
  Check('L9c ...y uno que HEREDA (toma una clase de su carpeta): sin renderizador, y DSGN-116 nombra ESE fichero, no el ' +
      'pedido (ROJO contra 4ebf7a51)', (O['boxesFrom'].Txt = 'text') and
    Es(Nota.Txt, SR_DESIGNER_LITERAL_NO_VERIFICABLE_FMT) and Nota.Trae('Bin.dfm') and not Nota.Trae('HeredaJuntoAlRoto'),
    O.Txt);
  P := Base + '\algo.pas';
  EscribeDos(P, '''
    unit algo;
    interface
    implementation
    end.

    ''');
  R := Call(['command', 'layout', 'path', P]);
  Check('L9 un .pas no es un designer', Rechazado(R) and Es(R, SR_DESIGNER_NOT_FORM), Copy(R, 1, 160));
  // ruta de relleno ABSOLUTA y dentro: la relativa la niega la puerta (GUARD-021)
  R := Call(['command', 'volar', 'path', Base + '\x.dfm']);
  Check('layout aparece en el error de comando', Es(R, SR_DESIGNER_CMD_FMT) and R.Contains('layout'), Copy(R, 1, 200));
  // ============================================================ Round-8 report (agent layout9): VCL semantics correct forms
  // need. ============================================================
  Dfms := TJSONObject.Create;
  Anade(Dfms, ['Scroll', '''
    object F: TF
      ClientWidth = 200
      ClientHeight = 100
      object ScrollBox1: TScrollBox
        Align = alClient
        Width = 200
        Height = 100
        object Memo1: TMemo
          Left = 8
          Top = 8
          Width = 300
          Height = 300
        end
      end
    end

    ''']);
  Anade(Dfms, ['Hidden', '''
    object F: TF
      ClientWidth = 200
      ClientHeight = 100
      object pnl1: TPanel
        Align = alClient
        Width = 200
        Height = 100
      end
      object pnl2: TPanel
        Align = alClient
        Width = 200
        Height = 100
        Visible = False
      end
    end

    ''']);
  Anade(Dfms, ['Swap', '''
    object F: TF
      ClientWidth = 300
      ClientHeight = 100
      object edtTexto: TEdit
        Left = 16
        Top = 16
        Width = 200
        Height = 23
      end
      object cbLista: TComboBox
        Left = 16
        Top = 16
        Width = 200
        Height = 23
        Visible = False
      end
    end

    ''']);
  Anade(Dfms, ['Deco', '''
    object F: TF
      ClientWidth = 460
      ClientHeight = 200
      object Bevel1: TBevel
        Left = 16
        Top = 16
        Width = 428
        Height = 145
      end
      object edtNombre: TEdit
        Left = 176
        Top = 61
        Width = 240
        Height = 23
      end
    end

    ''']);
  Anade(Dfms, ['Defaults', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 300
      object StatusBar1: TStatusBar
        Left = 0
        Top = 0
        Width = 400
        Height = 19
      end
      object ToolBar1: TToolBar
        Left = 0
        Top = 0
        Width = 400
        Height = 29
      end
      object Memo1: TMemo
        Align = alClient
        Width = 400
        Height = 300
      end
    end

    ''']);
  Anade(Dfms, ['Grid', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 200
      object GridPanel1: TGridPanel
        Align = alClient
        Width = 400
        Height = 200
        object btnUno: TButton
          Align = alClient
          Width = 200
          Height = 100
        end
        object btnDos: TButton
          Align = alClient
          Width = 200
          Height = 100
        end
      end
    end

    ''']);
  Anade(Dfms, ['Cover', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 200
      object btnOculto: TButton
        Left = 16
        Top = 16
        Width = 75
        Height = 25
      end
      object MemoTapa: TMemo
        Align = alClient
        Width = 400
        Height = 200
      end
    end

    ''']);
  Anade(Dfms, ['TwoClient', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 200
      object M1: TMemo
        Align = alClient
        Width = 400
        Height = 200
      end
      object M2: TMemo
        Align = alClient
        Width = 400
        Height = 200
      end
    end

    ''']);
  Anade(Dfms, ['ClientFirst', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 300
      object Grid: TStringGrid
        Align = alClient
        Width = 400
        Height = 300
      end
      object PanelBottom: TPanel
        Align = alBottom
        Width = 400
        Height = 40
      end
    end

    ''']);
  Anade(Dfms, ['Tab', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 300
      object pc: TPageControl
        Align = alClient
        Width = 400
        Height = 300
        object ts1: TTabSheet
          Caption = 'Uno'
          object edtCero: TEdit
            Left = 8
            Top = 8
            Width = 0
            Height = 23
          end
          object edtA: TEdit
            Left = 8
            Top = 40
            Width = 100
            Height = 23
          end
          object edtB: TEdit
            Left = 50
            Top = 45
            Width = 100
            Height = 23
          end
        end
      end
    end

    ''']);
  Anade(Dfms, ['Boxes', '''
    object F: TF
      ClientWidth = 500
      ClientHeight = 300
      object Barra: TPanel
        Align = alTop
        Width = 500
        Height = 40
        object Btn: TButton
          Left = 8
          Top = 8
          Width = 75
          Height = 25
        end
      end
      object Grid: TStringGrid
        Align = alClient
        Width = 500
        Height = 260
      end
    end

    ''']);
  Anade(Dfms, ['Overflow', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 300
      object pnlL: TPanel
        Align = alLeft
        Width = 250
        Height = 300
      end
      object pnlR: TPanel
        Align = alRight
        Width = 250
        Height = 300
        object hijo: TButton
          Left = 10
          Top = 10
          Width = 50
          Height = 25
        end
      end
    end

    ''']);
  Anade(Dfms, ['Trunc', '''
    object F: TF
      ClientWidth = 100
      ClientHeight = 100
      object P: TPanel
        Width = 100
        Height = 100

    ''']);
  Anade(Dfms, ['OldForm', '''
    object F: TF
      Width = 544
      Height = 375
      object btnAbajo: TButton
        Left = 16
        Top = 345
        Width = 75
        Height = 25
      end
    end

    ''']);
  Anade(Dfms, ['HiddenNest', '''
    object F: TF
      ClientWidth = 300
      ClientHeight = 200
      object pnlOculto: TPanel
        Left = 20
        Top = 30
        Width = 200
        Height = 100
        Visible = False
        object btnDentro: TButton
          Left = 8
          Top = 8
          Width = 0
          Height = 25
        end
      end
    end

    ''']);
  Anade(Dfms, ['HiddenDeep', '''
    object F: TF
      ClientWidth = 300
      ClientHeight = 200
      object pnlOculto: TPanel
        Left = 10
        Top = 10
        Width = 250
        Height = 150
        Visible = False
        object pnlDentro: TPanel
          Left = 10
          Top = 10
          Width = 200
          Height = 100
          object btnNieto: TButton
            Left = 8
            Top = 8
            Width = 0
            Height = 25
          end
        end
      end
    end

    ''']);
  // Cada caso en los DOS modos, y cada check mira de cual salio (C1-11 de la 1.29): corrian en BASE junto al Bin.dfm danado de
  // L9, que deja sin renderizador a toda la carpeta (L9b), y salian TODOS del texto sin que ningun check mirase boxesFrom: el
  // juez de las cajas medidas (JuzgaCajas) no los veia. Ahora en su carpeta
  for var EnTexto in [True, False] do
  begin
    Texto_ := EnTexto;
    var M := Format(' [%s]', [IfThen(Texto_, 'texto', 'renderizador')]);
    var DE := IfThen(Texto_, 'text', 'renderer');
    O := L8('Scroll');
    Check('S1 un TScrollBox con contenido mayor NO es error' + M, (O['boxesFrom'].Txt = DE) and O['clean'].Si, O.Txt);
    O := L8('Hidden');
    Check('S2 un panel Visible=False no cuenta (ni como segundo alClient)' + M, (O['boxesFrom'].Txt = DE) and O['clean'].Si,
      O.Txt);
    // C1-11 (David, 8-nov-2026): la VCL lista tambien los ocultos, con visible false, como FMX; cada caja lleva visible, y los
    // jueces no cambian (S2 sigue limpio). ROJO contra 4ebf7a51: no salian, ni el campo
    Bx := PorClave(O['boxes'].Lista, 'name');
    Check('C1-11a el oculto en boxes con visible false, el otro con true. ROJO contra 4ebf7a51' + M,
      Bx['pnl2']['visible'].No and Bx['pnl1']['visible'].Si and Todos(O['boxes'].Textos, function(const B: string): Boolean
begin
  Result := B.Contains('visible');
end) and (not Texto_ or ((Bx['pnl2']['w'].Num = 200) and (Bx['pnl2']['h'].Num = 100))), O.Txt);
    O := L8('Swap');
    Check('S2 dos controles en el mismo hueco, uno oculto: sin solape' + M, (O['boxesFrom'].Txt = DE) and O['clean'].Si, O.Txt);
    O := L8('HiddenNest');
    Bx := PorClave(O['boxes'].Lista, 'name');
    Check('C1-11c lo de dentro de un oculto tambien sale, con su Visible, en coords del form, sin juzgar (ancho 0)' + M,
      (O['boxesFrom'].Txt = DE) and O['clean'].Si and not (O['zeroSize'].Algo) and Bx['pnlOculto']['visible'].No and
      Bx['btnDentro']['visible'].Si and (Bx['btnDentro']['parent'].Txt = 'pnlOculto') and (Bx['btnDentro']['x'].Num = 28) and
      (Bx['btnDentro']['y'].Num = 38), O.Txt);
    // ...a cualquier profundidad: un NIETO del oculto con un lado a cero tampoco se juzga. Con el renderizador se miraba solo
    // el padre, y el texto no juzgaba nada de dentro: los dos modos decian cosas distintas. ROJO contra 28ddda3f
    // [renderizador]
    O := L8('HiddenDeep');
    Bx := PorClave(O['boxes'].Lista, 'name');
    Check('C1-11e lo de dentro de un oculto, a cualquier profundidad, no se juzga (un nieto de ancho 0)' + M,
      (O['boxesFrom'].Txt = DE) and O['clean'].Si and not (O['zeroSize'].Algo) and Bx.Trae('btnNieto'), O.Txt);
    O := L8('Deco');
    Check('S4 un TBevel de marco no "tapa" a los controles de dentro' + M, (O['boxesFrom'].Txt = DE) and O['clean'].Si, O.Txt);
    O := L8('Defaults');
    Check('S6 StatusBar/ToolBar por defecto van a su banda, no se solapan' + M, (O['boxesFrom'].Txt = DE) and O['clean'].Si,
      O.Txt);
    O := L8('Grid');
    Check('S3 los hijos alClient de un TGridPanel no se marcan como solape' + M, (O['boxesFrom'].Txt = DE) and O['clean'].Si,
      O.Txt);
    O := L8('Cover');
    Check('FN2 un alClient que tapa a un alNone SI se detecta' + M, (O['boxesFrom'].Txt = DE) and O['clean'].No and
      (Length(O['overlapping'].Lista) = 1), O.Txt);
    O := L8('TwoClient');
    Check('Bug3 dos alClient visibles se tapan al 100%' + M, (O['boxesFrom'].Txt = DE) and O['clean'].No and
      (Length(O['overlapping'].Lista) = 1) and O.Txt.Contains('100%'), O.Txt);
    O := L8('ClientFirst');
    Check('alClient declarado ANTES de un alBottom no se solapa con el' + M, (O['boxesFrom'].Txt = DE) and O['clean'].Si,
      O.Txt);
    O := L8('Tab');
    Check('FN1 el contenido de un TTabSheet SI se revisa' + M, (O['boxesFrom'].Txt = DE) and O['clean'].No and
      (Length(O['zeroSize'].Lista) = 1) and (Length(O['overlapping'].Lista) = 1), O.Txt);
    O := L8('Boxes');
    Bx := PorClave(O['boxes'].Lista, 'name');
    Check('MURO boxes: el rectangulo resuelto de cada control, en coords del form' + M, (O['boxesFrom'].Txt = DE) and
      O['clean'].Si and (Length(Bx.Textos) = 3) and (Bx['Grid']['y'].Num = 40) and (Bx['Grid']['h'].Num = 260) and
      (Bx['Btn']['x'].Num = 8) and (Bx['Btn']['y'].Num = 8) and (Bx['Btn']['parent'].Txt = 'Barra'), O.Txt);
    O := L8('Overflow');
    // lo que no cabe: el texto lo dice banda sin sitio; la VCL coloca la banda derecha entera y tapa a la izquierda (medido el
    // 8-nov-2026: comparten de 150 a 250). Uno y otro avisan una vez, sin tamanos negativos
    var Avisos: TJson;
    if Texto_ then
      Avisos := O['clipped']
    else
      Avisos := O['overlapping'];
    Check('Bug1 un desbordamiento no cascadea tamanos negativos' + M, (O['boxesFrom'].Txt = DE) and O['clean'].No and
      (Length(Avisos.Lista) = 1) and not (O['clipped'].Txt + O['overlapping'].Txt).Contains('-'), O.Txt);
  end;
  O := Layout('Trunc', Dfms.GetValue<string>('Trunc'));
  Check('Bug4 un .dfm truncado se avisa', O.Trae('truncatedNote'), O.Txt);
  var PFmx := Base + '\F.fmx';
  Escribe(PFmx, '''
    object F: TF
      ClientHeight = 200
      ClientWidth = 300
      object Barra: TLayout
        Align = Top
        Size.Height = 40.000000000000000000
        Size.PlatformDefault = False
      end
      object Cuerpo: TRectangle
        Align = Client
        Size.PlatformDefault = False
      end
      object Fuera: TRectangle
        Position.X = 250.000000000000000000
        Position.Y = 150.000000000000000000
        Size.Width = 100.000000000000000000
        Size.Height = 100.000000000000000000
        Size.PlatformDefault = False
      end
      object Nulo: TRectangle
        Position.X = 10.000000000000000000
        Position.Y = 10.000000000000000000
        Size.Width = 0.000000000000000000
        Size.Height = 50.000000000000000000
        Size.PlatformDefault = False
      end
    end

    ''');
  R := Call(['command', 'layout', 'path', PFmx]);
  var J: TJson;
  if R.StartsWith('{') then
    J := TJson.Cargado(R)
  else
    J := TJson.De('{}');
  Bx := PorClave(J['boxes'].Lista, 'name');
  Check('V74 un .fmx se mide con lo que resuelve FMX: Align Top y Client donde quedan', (Bx['Barra']['h'].Num = 40) and
    (Bx['Barra']['w'].Num = 300) and (Bx['Cuerpo']['y'].Num = 40) and (Bx['Cuerpo']['h'].Num = 160), Copy(R, 1, 700));
  Check('V74b lo que se sale y lo de lado cero, dichos; clean false; un solape solo no lo quitaria',
    J['outsideParent'].Txt.Contains('Fuera') and J['zeroSize'].Txt.Contains('Nulo') and J['clean'].No, Copy(R, 1, 700));
  // lo que guardan en un contenido que no se guarda: un TTabControl, un TVertScrollBox, un TExpander
  CreaCarpeta(Base + '\dentro');
  var PDentro := Base + '\dentro\D.fmx';
  Escribe(PDentro, '''
    object F: TF
      ClientHeight = 480
      ClientWidth = 640
      object Tab: TTabControl
        Position.X = 10.000000000000000000
        Position.Y = 10.000000000000000000
        Size.Width = 300.000000000000000000
        Size.Height = 200.000000000000000000
        Size.PlatformDefault = False
        TabIndex = 0
        TabOrder = 0
        object Item1: TTabItem
          Text = 'A'

    ''' + EditFmx('ECero', 5, 5, 0) + EditFmx('EBien', 5, 40, 100) + EditFmx('EFuera', 500, 40, 100) + '''
        end
        object Item2: TTabItem
          Text = 'B'

    ''' + EditFmx('EOtra', 5, 5, 100) + '''
        end
      end
      object Scroll: TVertScrollBox
        Position.X = 10.000000000000000000
        Position.Y = 230.000000000000000000
        Size.Width = 200.000000000000000000
        Size.Height = 100.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 1

    ''' + EditFmx('ELejos', 5, 500, 100) + '  end'#10'end'#10, Ansi);
  R := Call(['command', 'layout', 'path', PDentro]);
  if R.StartsWith('{') then
    J := TJson.Cargado(R)
  else
    J := TJson.De('{}');
  Bx := PorClave(J['boxes'].Lista, 'name');
  Check('V74c FMX baja a lo que guardan un TTabControl y un TVertScrollBox: sus hijos salen, con su padre con nombre',
    (Bx['ECero']['parent'].Txt = 'Item1') and (Bx['EOtra']['parent'].Txt = 'Item2') and
    (Bx['ELejos']['parent'].Txt = 'Scroll'), Copy(R, 1, 900));
  Check('V74d lo de lado cero y lo que se sale de su pagina, dichos, con la pagina y no con la pestana; clean false',
    J['zeroSize'].Txt.Contains('ECero') and J['outsideParent'].Txt.Contains('EFuera') and J['clean'].No, Copy(R, 1, 900));
  Check('V74e lo que cabe en su pagina y lo que se alcanza con el scroll no se dicen',
    not TraeAlguna(J['outsideParent'].Txt, ['EBien', 'EOtra', 'ELejos']), Copy(R, 1, 900));
  // las opciones de un menu: TMenuItem es un TControl, pero cuelga de un TMainMenu, que no lo es, y FMX no lo pinta en el
  // form. Salian como cajas de 50x50 en la esquina, encima de lo que hubiera (completo de la 1.41 con Mistral 5 Nano)
  var PMenu := ExtractFileDir(PDentro) + '\M.fmx';
  Escribe(PMenu, '''
    object F: TF
      ClientHeight = 480
      ClientWidth = 640
      object Menu: TMainMenu
        Left = 10
        Top = 60
        object Archivo: TMenuItem
          Text = 'Archivo'
          object Salir: TMenuItem
            Text = 'Salir'
          end
        end
      end
      object Barra: TToolBar
        Size.Width = 640.000000000000000000
        Size.Height = 40.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 0

    ''' + EditFmx('EnLaBarra', 5, 5, 100) + '''
      end
      object BarraDeMenu: TMenuBar
        Position.Y = 60.000000000000000000
        Size.Width = 640.000000000000000000
        Size.Height = 40.000000000000000000
        Size.PlatformDefault = False
        object Ver: TMenuItem
          Text = 'Ver'
          object Zoom: TMenuItem
            Text = 'Zoom'
          end
          object Tema: TMenuItem
            Text = 'Tema'
          end
        end
      end
    end

    ''', Ansi);
  R := Call(['command', 'layout', 'path', PMenu]);
  J := TJson.De(R);
  Check('V74z las opciones de un TMainMenu no son controles del form, ni se colocan las de un menu sin abrir: ni caja ni ' +
    'solape (ROJO en la 1.40.0)', Iguales(J['boxes'].TextosDe(['name']), ['Barra', 'EnLaBarra', 'BarraDeMenu', 'Ver']) and J['overlapping'].Vacia and J['clean'].Si, Copy(R, 1, 900));
  for var N in ['Archivo', 'Zoom'] do
  begin
    R := Call(['command', 'preview', 'path', PMenu, 'component', N, 'maxwidth', 100]);
    Check(Format('V74z preview component=%s: no hay nada suyo dibujado, y no el trozo de form de debajo (ROJO en la 1.40.0)', [N]),
      Es(R, SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT), Copy(R, 1, 400));
  end;
  // A2 (revisor del paisaje de la 1.27): el juez de FMX y el de la VCL eran dos copias que ya divergian. FMX daba las
  // coordenadas de un aviso ABSOLUTAS, del form, con el mismo texto que en la VCL las da relativas al padre que nombra ('and
  // "Caja" is only 100 x 100'), y no eximia de 'fuera del padre' a un contenedor que coloca a sus hijos (un TFlowLayout), como
  // la VCL (un TFlowPanel). Ahora es UN juez. Rojo contra c582da0: Sale "from (130,70) to (180,90)", el solape "(70,120) to
  // (90,150)" y Ancho fuera
  CreaCarpeta(Base + '\relativo');
  var PRel := Base + '\relativo\R.fmx';
  Escribe(PRel, '''
    object F: TF
      ClientHeight = 300
      ClientWidth = 400
      object Caja: TLayout
        Position.X = 50.000000000000000000
        Position.Y = 60.000000000000000000
        Size.Width = 100.000000000000000000
        Size.Height = 100.000000000000000000
        Size.PlatformDefault = False

    ''' + RectFmx('Sale', 80, 10, 50, 20) + RectFmx('Uno', 0, 50, 40, 40) + RectFmx('Otro', 20, 60, 40, 40) + '''
      end
      object Flujo: TFlowLayout
        Position.X = 200.000000000000000000
        Position.Y = 60.000000000000000000
        Size.Width = 100.000000000000000000
        Size.Height = 100.000000000000000000
        Size.PlatformDefault = False

    ''' + RectFmx('Ancho', 0, 0, 150, 20) + '  end'#10'end'#10, Ansi);
  R := Call(['command', 'layout', 'path', PRel]);
  if R.StartsWith('{') then
    J := TJson.Cargado(R)
  else
    J := TJson.De('{}');
  Bx := PorClave(J['boxes'].Lista, 'name');
  // (las cajas, en coordenadas del form: Sale en x=50+80; el aviso, en las de Caja)
  Check('V74f FMX: lo que se sale de su padre, con coordenadas RELATIVAS al padre que nombra, como en la VCL',
    (Bx['Sale']['x'].Num = 130) and (Tramo_(J['outsideParent'], 'Sale:') = '80,10,130,30') and
    string.Join(' ', J['outsideParent'].Textos).Contains('"Caja" is only 100 x 100'),
    Dice([Bx['Sale'].Txt, (if J.Algo then J['outsideParent'].Txt else Copy(R, 1, 300))]));
  Check('V74g FMX: dos que se solapan, con el tramo compartido relativo a su padre',
    (Tramo_(J['overlapping'], 'Uno ') = '20,60,40,90'),
    (if J.Algo then J['overlapping'].Txt else Copy(R, 1, 300)));
  Check('V74h FMX: lo de un contenedor que coloca a sus hijos (TFlowLayout) no se juzga fuera del padre, como en la VCL',
    (Bx['Ancho']['parent'].Txt = 'Flujo') and not J['outsideParent'].Txt.Contains('Ancho'),
    Dice([Bx['Ancho'].Txt, (if J.Algo then J['outsideParent'].Txt else Copy(R, 1, 300))]));
  // FMX no recorta a los hijos salvo ClipChildren, y el renderizador dibuja lo que se sale: el aviso no puede decir que esa
  // parte no se ve (dirigido de Hermes de la 1.27: el preview lo mostraba entero y el aviso decia "not visible")
  var Sale := LosQue(J['outsideParent'].Textos, function(const T: string): Boolean
begin
  Result := T.StartsWith('Sale:');
end);
  Check('V74i FMX: lo que se sale no se da por invisible: FMX lo dibuja salvo ClipChildren', (Sale <> nil) and
    not Sale[0].Contains('not visible') and Sale[0].Contains('ClipChildren'),
    BoolToStr((Sale <> nil) or ((if J.Algo then J['outsideParent'].Txt else Copy(R, 1, 300)) <> ''), True));
  // B11 de la 1.28: lo que se VE de lo que se sale lo dice FMX con los controles vivos (UpdateRect, lo que repinta de cada
  // control: su caja cortada por cada antecesor que recorta a sus hijos, y AbsoluteClipRect, por el form), no una regla del
  // texto. Un TLayout con ClipChildren corta a Cortado a medias y deja fuera a Fuera; Borde se sale del form. ROJA contra la
  // 1.27.1: los tres "FMX draws that part over what is around it"
  CreaCarpeta(Base + '\recorte');
  var PRec := Base + '\recorte\C.fmx';
  Escribe(PRec, '''
    object F: TF
      ClientHeight = 300
      ClientWidth = 400
      object Corta: TLayout
        ClipChildren = True
        Position.X = 50.000000000000000000
        Position.Y = 60.000000000000000000
        Size.Width = 100.000000000000000000
        Size.Height = 100.000000000000000000
        Size.PlatformDefault = False

    ''' + RectFmx('Cortado', 80, 10, 50, 20) + RectFmx('Fuera', 150, 10, 30, 20) + '  end'#10 + StringReplace(RectFmx('Borde', 380, 10, 50, 20), '    ', '  ', []).Replace(#10'    ', #10'  ') + 'end'#10, Ansi);
  R := Call(['command', 'layout', 'path', PRec]);
  if R.StartsWith('{') then
    J := TJson.Cargado(R)
  else
    J := TJson.De('{}');
  var Av := J['outsideParent'];
  Check('V74j FMX con ClipChildren: de Cortado solo se dibuja (80,10)-(100,30) de "Corta", y no dice que se dibuje por encima',
    (Dibujado(Av, 'Cortado:') = '80,10,100,30') and
    not Alguno(Av.Textos, function(const T: string): Boolean
begin
  Result := T.StartsWith('Cortado:') and T.Contains('over what is around it');
end), IfThen(Av.Algo, Av.Txt, Copy(R, 1, 400)));
  Check('V74k FMX con ClipChildren: de Fuera no se dibuja nada', Alguno(Av.Textos, function(const T: string): Boolean
begin
  Result := T.StartsWith('Fuera:') and T.Contains('none of it is drawn');
end), IfThen(Av.Algo, Av.Txt, Copy(R, 1, 400)));
  Check('V74l FMX: lo que se sale del FORM lo corta el form: de Borde solo (380,10)-(400,30)',
    (Dibujado(Av, 'Borde:') = '380,10,400,30'),
    IfThen(Av.Algo, Av.Txt, Copy(R, 1, 400)));
  // (en su carpeta: el renderizador juzga los hermanos del form, y aqui los hay truncados a proposito)
  CreaCarpeta(Base + '\paginas');
  O := Layout('paginas\Paginas', '''
    object FPag: TFPag
      ClientWidth = 400
      ClientHeight = 300
      object PageControl1: TPageControl
        Align = alClient
        Width = 400
        Height = 300
        object TabSheet1: TTabSheet
          Caption = 'A'
          object B: TButton
            Left = 8
            Top = 8
            Width = 75
            Height = 25
            TabOrder = 0
          end
        end
      end
    end

    ''');
  Bx := PorClave(O['boxes'].Lista, 'name');
  Check('V24 con el renderizador, la caja de una pagina es la de verdad: sin la banda de pestanas',
    (O['boxesFrom'].Txt = 'renderer') and (0 < Bx.Debe('TabSheet1').Debe('h').Num) and
    (Bx.Debe('TabSheet1').Debe('h').Num < 300) and (Bx.Debe('TabSheet1').Debe('y').Num > 0), O.Txt);
  O := Layout('OldForm', Dfms.GetValue<string>('OldForm'), True);
  Check('FN3 un form sin ClientWidth se estima y lo declara', O['clientEstimated'].Si and O.Trae('estimatedNote'), O.Txt);
  // (con el renderizador, en su carpeta: en esta lo tumba Trunc)
  CreaCarpeta(Base + '\viejo');
  O := Layout('viejo\OldForm', Dfms.GetValue<string>('OldForm'));
  Check('FN3 con el renderizador, el area cliente de un form que solo escribe Width/Height se mide: menor que la ' +
      'ventana y sin estimar (R8)', (O['boxesFrom'].Txt = 'renderer') and (0 < O['clientWidth'].Num(0)) and
    (O['clientWidth'].Num(0) < 544) and (0 < O['clientHeight'].Num(0)) and (O['clientHeight'].Num(0) < 375) and
    not O.Trae('clientEstimated') and not O.Trae('estimatedNote'), O.Txt);
  // R8 (revisor del paisaje de la 1.27): con las cajas medidas, lo juzgado seguia saliendo del texto. Un TLabel (AutoSize, el
  // de su clase) con un Width viejo: el texto lo da por 30 de ancho y no toca al TEdit; la VCL lo ensancha hasta su Caption y
  // lo pisa. Medido contra el build anterior: la caja medida de 155 y clean=True
  CreaCarpeta(Base + '\etiqueta');
  O := Layout('etiqueta\Etiqueta', LA_ETIQUETA);
  Check('R8 con el renderizador se juzga lo que mide la VCL: la etiqueta que su Caption ensancha pisa al TEdit',
    (O['boxesFrom'].Txt = 'renderer') and O['clean'].No and AllText(O, ['overlapping']).Contains('Label1') and
    AllText(O, ['overlapping']).Contains('Edit1'), O.Txt);
  O := Layout('Etiqueta', LA_ETIQUETA, True);
  Check('R8 ...y el texto, que no la mide, no lo ve: lo que anade medir', (O['boxesFrom'].Txt = 'text') and O['clean'].Si,
    O.Txt);
  O := Layout('PC', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 300
      object PageControl1: TPageControl
        Align = alClient
        Width = 400
        Height = 300
        object TabSheet1: TTabSheet
        end
        object TabSheet2: TTabSheet
        end
        object TabSheet3: TTabSheet
        end
      end
    end

    ''');
  Check('R10 un TPageControl con varias TTabSheet NO es solape', O['clean'].Si, O.Txt);
  O := Layout('Flow', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 200
      object FlowPanel1: TFlowPanel
        Align = alClient
        Width = 400
        Height = 200
        object B1: TButton
          Left = 1
          Top = 1
          Width = 100
          Height = 40
        end
        object B2: TButton
          Left = 1
          Top = 1
          Width = 100
          Height = 40
        end
      end
    end

    ''');
  Check('R10 los hijos de un TFlowPanel no se juzgan por Left/Top', O['clean'].Si, O.Txt);
  O := Layout('Rel', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 200
      object RelativePanel1: TRelativePanel
        Align = alClient
        Width = 400
        Height = 200
        object E1: TEdit
          Left = 0
          Top = 0
          Width = 100
          Height = 23
        end
        object E2: TEdit
          Left = 0
          Top = 0
          Width = 100
          Height = 23
        end
      end
    end

    ''');
  Check('R10 los hijos de un TRelativePanel tampoco', O['clean'].Si, O.Txt);
  O := Layout('Custom', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 200
      object P1: TPanel
        Align = alCustom
        Left = 0
        Top = 0
        Width = 100
        Height = 100
      end
      object P2: TPanel
        Align = alCustom
        Left = 0
        Top = 0
        Width = 100
        Height = 100
      end
    end

    ''');
  Check('R10 alCustom no se juzga por coordenadas de diseno', O['clean'].Si, O.Txt);
  O := Layout('Margins', '''
    object F: TF
      ClientWidth = 400
      ClientHeight = 300
      object PanelTop: TPanel
        AlignWithMargins = True
        Align = alTop
        Width = 400
        Height = 50
      end
      object PanelClient: TPanel
        Align = alClient
        Width = 400
        Height = 244
      end
    end

    ''');
  Bx := PorClave(O['boxes'].Lista, 'name');
  Check('R10 AlignWithMargins desplaza el rectangulo (boxes exactos)', (Bx.Debe('PanelTop').Debe('x').Num = 3) and
    (Bx.Debe('PanelTop').Debe('y').Num = 3) and (Bx.Debe('PanelTop').Debe('w').Num = 394) and
    (Bx.Debe('PanelClient').Debe('y').Num = 56) and (Bx.Debe('PanelClient').Debe('h').Num = 244), O.Txt);
  // V24b (dirigido de Hermes de la 1.24, punto 4): un frame inline y lo que lleva dentro no estan en el texto del form; con el
  // renderizador entran en boxes (medido a pelo: BOX=Marco1 y BOX=Marco1.EdMarco salian del ayudante y el servidor los
  // tiraba), listados y sin juzgar
  CreaCarpeta(Base + '\marco');
  Escribe(Base + '\marco\UMarco.pas', '''
    unit UMarco;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls;

    type
      TFrameUMarco = class(TFrame)
        EdMarco: TEdit;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  Escribe(Base + '\marco\UMarco.dfm', '''
    object FrameUMarco: TFrameUMarco
      Left = 0
      Top = 0
      Width = 320
      Height = 240
      TabOrder = 0
      object EdMarco: TEdit
        Left = 10
        Top = 10
        Width = 121
        Height = 23
        TabOrder = 0
        Text = 'EdMarco'
      end
    end

    ''');
  Escribe(Base + '\marco\UConMarco.pas', '''
    unit UConMarco;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, UMarco;

    type
      TFConMarco = class(TForm)
        Marco1: TFrameUMarco;
        B: TButton;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  O := Layout('marco\UConMarco', '''
    object FConMarco: TFConMarco
      ClientWidth = 400
      ClientHeight = 300
      object B: TButton
        Left = 8
        Top = 260
        Width = 75
        Height = 25
        TabOrder = 0
      end
      inline Marco1: TFrameUMarco
        Left = 24
        Top = 30
        TabOrder = 1
      end
    end

    ''');
  Bx := PorClave(O['boxes'].Lista, 'name');
  // (y lo de dentro, con la linea de su fichero, el del frame, y ese fichero: salia line=0 sin decir donde; Hermes, dirigido
  // de la 1.26)
  Check('V24b con el renderizador, un frame inline y lo de dentro salen en boxes (el texto no los lista), con su padre ' +
      'y su linea', (O['boxesFrom'].Txt = 'renderer') and (Bx['Marco1']['x'].Num = 24) and (Bx['Marco1']['h'].Num = 240) and
    (Bx['Marco1.EdMarco']['parent'].Txt = 'Marco1') and (Bx['Marco1.EdMarco']['x'].Num = 34) and
    (Bx['Marco1.EdMarco']['line'].Num = 7) and Bx['Marco1.EdMarco']['file'].Txt.EndsWith('UMarco.dfm') and
    not Bx['Marco1'].Trae('file') and (Bx['B']['align'].Txt = 'alNone'), O.Txt);
  Cierra(Srv_);
  Cierra(SrvT);
  // con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
end;

initialization
  Apunta('layout', 'layout battery', TLayout);

end.
