unit Bat.Revisores132;

{ 1.32.0: lo que encontraron los revisores de la candidata en las ediciones del disenador y de styles, medido.

  R1 (B1) set del Height de un alTop PROPIO de una form heredada: el vecino alClient heredado se realinea y su
     bloque inherited recibe solo lo que cambia, no todo lo del ancestro (Align, Lines.Strings, TabOrder) - K13 lo
     escribia entero con lo plano del juez (ROJO contra la candidata de antes)
  R2 (B3) set del Width de un TButtonGroup: el OnClick de su item se queda (el juez no lo aplica y su escritor
     escribia el item sin el) (ROJO)
  R3 (B8) set items: uno heredado con nil en una referencia que no tiene (nada que quitar) y otro que si cambia: no
     se escribe un bloque inherited vacio del primero (ROJO)
  R3b ...y uno heredado puesto al valor que ya hereda de su ancestro: no cambia nada y no se le escribe bloque (el
     IDE no lo escribe, y ese valor dejaba de llegarle del ancestro; salio al medir R3) (ROJO)
  R4 (B2) set items: el segundo item se carga con lo que dejo el primero (un boton anclado a la derecha de un panel
     que el primero estiro acaba donde lo dejan los dos, no 100 de mas) (ROJO)
  R5 (C2) un Caption de varias lineas que empieza por (: la negativa de cualquier valor de varias lineas (ROJO)
  R6 (B10) props con una lista que lleva un ; entre comillas: no se parte (ROJO)
  R7 (B6) set de una coleccion entera: sus items no salen como lo que el IDE escribio ademas (ROJO)
  R8 (C5) styles insert: las propiedades de la parte nueva en el orden de su escritor, no al reves (ROJO)

  De tests\python\test_revisores_132.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_USES = '  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls';
  CABECERA = '''
      Left = 0
      Top = 0
      Caption = '%s'
      ClientHeight = 400
      ClientWidth = 500
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      TextHeight = 15

    ''';

type
  TRevisores132 = class(TPrueba)
  strict private
    P: string;
    procedure Guarda(const Nombre: string; const ElTexto: string);
    procedure Unidad(const Nombre: string; const Clase: string; const Ancestro: string; const Cuerpo: string; const Usos: string = LA_USES; const Impl: string = '');
    function D(const Kw: array of const): string;
    function LasLineas(const F: string): TArray<string>;
    function Bloque(const F: string; const CabeceraLeido: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRevisores132.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

procedure TRevisores132.Guarda(const Nombre: string; const ElTexto: string);
begin
  EscribeCrudo(P + '\' + Nombre, #$EF#$BB#$BF + AUtf8(Crlf(ElTexto)));
end;

procedure TRevisores132.Unidad(const Nombre: string; const Clase: string; const Ancestro: string; const Cuerpo: string; const Usos: string = LA_USES; const Impl: string = '');
begin
  Guarda(Nombre + '.pas', Format('unit %s;'#10#10'interface'#10#10'uses'#10'%s;'#10#10'type'#10'  %s = class(%s)'#10'%s ' +
      ' end;'#10#10'var'#10'  %s: %s;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'%send.'#10,
    [Nombre, Usos, Clase, Ancestro, Cuerpo, Clase.Substring(1), Clase, Impl]));
end;

function TRevisores132.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Une(['command', 'set'], Kw), 300);
end;

function TRevisores132.LasLineas(const F: string): TArray<string>;
begin
  Result := Cada(Lineas(TalCual(F)), function(LLeido: string): string
begin
  Result := LLeido.Trim;
end);
end;

{ Las lineas propias del bloque que abre cabecera (sin las de sus hijos). }
function TRevisores132.Bloque(const F: string; const CabeceraLeido: string): TArray<string>;
begin
  var L := LasLineas(F);
  if not MatchStr(CabeceraLeido, L) then
    Exit(nil);
  var I := IndexStr(CabeceraLeido, L) + 1;
  var Prof := 0;
  var Res: TArray<string> := nil;
  while I < Length(L) do
  begin
    var LLeido := L[I];
    // un hijo o un item de una coleccion abren un nivel; su end (o end> del ultimo item) lo cierra
    if (LLeido.StartsWith('object ') or LLeido.StartsWith('inherited ') or LLeido.StartsWith('inline ')) or
      (LLeido = 'item') then
      Inc(Prof)
    else if MatchStr(LLeido, ['end', 'end>']) then
    begin
      if Prof = 0 then
        Break;
      Dec(Prof);
    end
    else if Prof = 0 then
      Res := Res + [LLeido];
    Inc(I);
  end;
  Result := Res;
end;

procedure TRevisores132.Mide;
begin
  P := Jaula + '\Forms';
  CreaCarpeta(P);
  Arranca([], 300);
  // R1, R3: una base con un alTop, un alClient con lista y un boton; la hija le pone color al memo y un alTop propio
  Unidad('UBase', 'TFBase', 'TForm', '''
        Panel1: TPanel;
        Memo1: TMemo;
        Button1: TButton;

    ''');
  Guarda('UBase.dfm', 'object FBase: TFBase'#10 + Format(CABECERA, ['Base']) + '''
      object Panel1: TPanel
        Left = 0
        Top = 0
        Width = 500
        Height = 50
        Align = alTop
        TabOrder = 0
      end
      object Memo1: TMemo
        Left = 0
        Top = 50
        Width = 500
        Height = 350
        Align = alClient
        Lines.Strings = (
          'uno'
          'dos')
        TabOrder = 1
      end
      object Button1: TButton
        Left = 400
        Top = 360
        Width = 75
        Height = 25
        Caption = 'Uno'
        TabOrder = 2
      end
    end

    ''');
  Unidad('UHijo', 'TFHijo', 'TFBase', '    Panel2: TPanel;'#10, LA_USES + ', UBase');
  Guarda('UHijo.dfm', '''
    inherited FHijo: TFHijo
      Caption = 'Hijo'
      TextHeight = 15
      inherited Memo1: TMemo
        Top = 90
        Height = 310
        Color = clYellow
      end
      object Panel2: TPanel
        Left = 0
        Top = 50
        Width = 500
        Height = 40
        Align = alTop
        TabOrder = 3
      end
    end

    ''');
  var Hijo := P + '\UHijo.dfm';
  // R2: un TButtonGroup con un item que tiene su OnClick
  Unidad('UGrupo', 'TFGrupo', 'TForm', '    ButtonGroup1: TButtonGroup;'#10'    procedure BotonA(Sender: TObject);'#10, LA_USES + ', Vcl.ButtonGroup', '''
    procedure TFGrupo.BotonA(Sender: TObject);
    begin
    end;


    ''');
  Guarda('UGrupo.dfm', 'object FGrupo: TFGrupo'#10 + Format(CABECERA, ['Grupo']) + '''
      object ButtonGroup1: TButtonGroup
        Left = 8
        Top = 8
        Width = 120
        Height = 200
        Items = <
          item
            Caption = 'A'
            OnClick = BotonA
          end>
        TabOrder = 0
      end
    end

    ''');
  var Grupo := P + '\UGrupo.dfm';
  // R4-R7: paneles anclados, un memo y una barra de estado
  Unidad('UVar', 'TFVar', 'TForm', '''
        PanelA: TPanel;
        PanelB: TPanel;
        Button9: TButton;
        Memo2: TMemo;
        StatusBar1: TStatusBar;

    ''', LA_USES + ', Vcl.ComCtrls');
  Guarda('UVar.dfm', 'object FVar: TFVar'#10 + Format(CABECERA, ['Var']) + '''
      object PanelA: TPanel
        Left = 8
        Top = 8
        Width = 300
        Height = 120
        Caption = 'A'
        TabOrder = 0
        object PanelB: TPanel
          Left = 10
          Top = 10
          Width = 280
          Height = 80
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 0
          object Button9: TButton
            Left = 200
            Top = 10
            Width = 75
            Height = 25
            Anchors = [akTop, akRight]
            Caption = 'B'
            TabOrder = 0
          end
        end
      end
      object Memo2: TMemo
        Left = 8
        Top = 150
        Width = 150
        Height = 80
        TabOrder = 1
      end
      object StatusBar1: TStatusBar
        Left = 0
        Top = 381
        Width = 500
        Height = 19
        Panels = <>
      end
    end

    ''');
  var VAR_ := P + '\UVar.dfm';
  var ST := Jaula + '\Styles';
  CreaCarpeta(ST);
  var Estilo := ST + '\R.style';
  Escribe(Estilo, Crlf('''
    object TStyleContainer
      object TLayout
        StyleName = 'b'
        object TRectangle
          StyleName = 'f'
        end
      end
    end

    '''));
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  // R1
  var R := D(['path', Hijo, 'component', 'Panel2', 'prop', 'Height', 'value', '60']);
  var M := Bloque(Hijo, 'inherited Memo1: TMemo');
  Check('R1 (B1) el vecino heredado realineado recibe solo lo que cambia, no lo del ancestro (ROJO)', not Fallo(R) and
    MatchStr('Top = 110', M) and MatchStr('Height = 290', M) and MatchStr('Color = clYellow', M) and
    (not Alguno(M, function(const X: string): Boolean
    begin
      Result := X.StartsWith('Align') or X.StartsWith('Lines.Strings') or X.StartsWith('TabOrder') or X.StartsWith('''uno''');
    end)), Dice([Copy(R, 1, 300), Junta(M)]));
  // R2
  R := D(['path', Grupo, 'component', 'ButtonGroup1', 'prop', 'Width', 'value', '140']);
  var T := TalCual(Grupo);
  Check('R2 (B3) el OnClick del item de la coleccion se queda (ROJO)', not Fallo(R) and T.Contains('OnClick = BotonA') and
    T.Contains('Width = 140'), Dice([Copy(R, 1, 300), T]));
  // R3
  R := D(['path', Hijo, 'items', Lista([Obj(['component', 'Button1', 'prop', 'PopupMenu', 'value', 'nil']),
    Obj(['component', 'Panel2', 'prop', 'Height', 'value', '70'])])]);
  T := TalCual(Hijo);
  Check('R3 (B8) un item heredado sin nada que quitar no deja un inherited vacio (ROJO)', not Fallo(R) and
    not T.Contains('inherited Button1') and T.Contains('Height = 70'), Dice([Copy(R, 1, 300), Cola(T, 700)]));
  R := D(['path', Hijo, 'items', Lista([Obj(['component', 'Button1', 'prop', 'Caption', 'value', '''Uno''']),
    Obj(['component', 'Panel2', 'prop', 'Height', 'value', '75'])])]);
  T := TalCual(Hijo);
  Check('R3b un heredado puesto al valor de su ancestro no recibe bloque (ROJO)', not Fallo(R) and
    not T.Contains('inherited Button1') and T.Contains('Height = 75'), Dice([Copy(R, 1, 300), Cola(T, 700)]));
  // R4
  R := D(['path', VAR_, 'items', Lista([Obj(['component', 'PanelA', 'prop', 'Width', 'value', '400']),
    Obj(['component', 'PanelB', 'prop', 'Width', 'value', '300'])])]);
  var B9 := Bloque(VAR_, 'object Button9: TButton');
  Check('R4 (B2) el segundo item se carga con lo que dejo el primero: Button9 en 220 (200 +100 -80) (ROJO)', not Fallo(R) and
    MatchStr('Left = 220', B9), Dice([Copy(R, 1, 400), Junta(B9)]));
  // R5
  var Antes := Crudo(VAR_);
  R := D(['path', VAR_, 'component', 'PanelA', 'prop', 'Caption', 'value', '(a'#10'b)']);
  Check('R5 (C2) un Caption de varias lineas que empieza por ( se niega y nada se escribe (ROJO)',
    Abre(R, SR_DESIGNER_SET_VALOR_LINEA) and (Crudo(VAR_) = Antes), Copy(R, 1, 300));
  // R6
  R := D(['path', VAR_, 'component', 'Memo2', 'props', 'Lines.Strings=(''a;b'' ''c'');Width=200']);
  var M2 := Bloque(VAR_, 'object Memo2: TMemo');
  Check('R6 (B10) props con una lista que lleva ; entre comillas: no se parte (ROJO)', not Fallo(R) and
    MatchStr('''a;b''', M2) and MatchStr('Width = 200', M2), Dice([Copy(R, 1, 300), Junta(M2)]));
  // R7
  R := D(['path', VAR_, 'component', 'StatusBar1', 'prop', 'Panels', 'value', '''
    <
      item
        Width = 50
      end>
    ''']);
  Check('R7 (B6) set de una coleccion entera: sus items no son "lo que el IDE escribio ademas" (ROJO)', not Fallo(R) and
    not R.Contains('Panels[') and MatchStr('Panels = <', LasLineas(VAR_)) and MatchStr('Width = 50', LasLineas(VAR_)),
    Copy(R, 1, 400));
  // R8
  R := Llama('delphi_styles', ['command', 'insert', 'path', Estilo, 'style', 'b', 'child', 'f', 'classname', 'TRectangle',
    'name', 'r', 'props', 'Align=Top;Fill.Color=xFF112233'], 300);
  var L := LasLineas(Estilo);
  var Ia := IndiceDe(L, function(const LLeido: string): Boolean
begin
  Result := LLeido.StartsWith('Align = ');
end);
  var Ifl := IndiceDe(L, function(const LLeido: string): Boolean
begin
  Result := LLeido.StartsWith('Fill.Color = ');
end);
  Check('R8 (C5) styles insert: las propiedades en el orden de su escritor (Align antes que Fill), no al reves (ROJO)',
    not Fallo(R) and (0 <= Ia) and (Ia < Ifl), Dice([Copy(R, 1, 300), Junta(L)]));
end;

initialization
  Apunta('revisores_132', '1.32.0: lo que encontraron los revisores de la candidata, medido', TRevisores132);

end.
