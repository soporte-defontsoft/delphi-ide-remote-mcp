unit Bat.PreviewC9129;

{ C9 de la lista de cierre 1.29: print (WM_PRINT, el de un servicio) contra window (la ventana pintada de verdad,
  el juez: lo que ensena el disenador del IDE), pixel a pixel, en los 355 .dfm de los Samples con el renderizador a
  pelo (9-nov-2026). 257 iguales, 89 distintos y 9 que no se pintaban en ninguno de los dos. De ahi, dos fallos:

    - un form con FormStyle = fsMDIChild no se pintaba NUNCA, ni por el servidor (DSGN-061 "Cannot hide an MDI Child
      Form", echandole la culpa a un paquete). Esconde hacia AForm.Visible := False con la imagen ya hecha, y la VCL
      niega esconder un hijo MDI sin padre (TCustomForm.VisibleChanging, sin mirar csDesigning: Vcl.Forms 6266). La
      ventana se esconde ahora a mano, como Muestra la ensena.
    - print, en el SERVICIO (sesion 0), no pintaba el texto de ayuda (TextHint) de un edit o un combo vacio: alli
      Windows calla el texto entero de esos controles y DibujaTextoCallado pintaba solo Text (medido el 9-nov por el
      servicio de produccion: el edit y el combo vacios, en blanco). Ahora, vacio, su pista en gris. Eso NO se ve
      desde aqui (una bateria es sesion interactiva, donde Windows pinta el texto y la pista del edit el mismo y
      DibujaTextoCallado no entra): se mide en el servicio tras desplegar. Aqui, el juez (window) y lo que ya
      funcionaba. TMemo no publica TextHint (DSGN-114) y Windows no pone pista a un edit de varias lineas.

    M1 print: el hijo MDI se pinta (su panel azul). ROJO contra 7e01b8d4
    M2 window: lo mismo. ROJO contra 7e01b8d4
    M3 por el servidor: preview y layout del hijo MDI, sin DSGN-061. ROJO contra 7e01b8d4
    H1 window (el juez): el edit vacio con TextHint lleva tinta, gris; el combo vacio, tambien
    H2 print en una sesion interactiva: el edit vacio con su pista, la que pinta Windows (DibujaTextoCallado no la
       pinta encima: con la ventana visible no entra)
    H4 lo que ya funcionaba: el edit con texto, tinta OSCURA en los dos (el texto, no la pista)

  De tests\python\test_preview_c9_129.py. }

interface

implementation

uses
  System.SysUtils, System.Types, System.Math, Winapi.Windows, Bat.Maquina, System.JSON, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TPreviewC9129 = class(TPrueba)
  strict private
    Controles: TArray<string>;
    F: string;
    Render: string;
    procedure Guarda(const Nombre: string; const ElTexto: string);
    function Pinta(const Dfm: string; const Fidelidad: string; out ASalida: string): string;
    procedure Tinta(const Png: string; N: Integer; out ACuenta, AGris: Integer; Derecha: Integer = 4);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPreviewC9129.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TPreviewC9129.Guarda(const Nombre: string; const ElTexto: string);
begin
  Escribe(F + '\' + Nombre, ElTexto.Replace(#10, #13#10), Ansi);
end;

{ La imagen de ese form; '' si no la hay, y entonces en ASalida lo que dijo. }
function TPreviewC9129.Pinta(const Dfm: string; const Fidelidad: string; out ASalida: string): string;
begin
  Result := F + '\' + Format('%s_%s.png', [Dfm, Fidelidad]);
  var U := Ejecuta([Render, '--path', F + '\' + Dfm + '.dfm', '--out', Result, '--root', 'form', '--fidelity', Fidelidad,
    '--style', 'none', '--timeout', '20000'], F);
  ASalida := Cola(DeUtf8(U.Texto), 300);
  if not Existe(Result) then
    Result := '';
end;

{ Los pixeles con tinta (lejos del blanco del control) dentro del control N, sin su borde ni el boton de un combo; y su gris medio
  (0 negro .. 255 blanco). }
procedure TPreviewC9129.Tinta(const Png: string; N: Integer; out ACuenta, AGris: Integer; Derecha: Integer = 4);
begin
  ACuenta := 0;
  var Suma := 0;
  var Puntos: TArray<TPoint> := nil;
  for var Y := 10 + 40 * N + 4 to 10 + 40 * N + 23 - 4 - 1 do
    for var X := 10 + 4 to 10 + 160 - Derecha - 1 do
      Puntos := Puntos + [Point(X, Y)];
  for var C in Pixeles(Png, Puntos) do
    if MinIntValue([GetRValue(C), GetGValue(C), GetBValue(C)]) < 200 then
    begin
      Inc(ACuenta);
      Inc(Suma, (GetRValue(C) + GetGValue(C) + GetBValue(C)) div 3);
    end;
  AGris := (if ACuenta > 0 then Suma div ACuenta else 255);
end;

procedure TPreviewC9129.Mide;
begin
  Render := ExtractFileDir(Exe) + '\DelphiFormRenderVcl.exe';
  F := Base + '\form';
  CreaCarpeta(F);
  Guarda('UMdi.pas', '''
    unit UMdi;

    interface

    uses
      Vcl.Forms, Vcl.ExtCtrls, Vcl.Controls, System.Classes;

    type
      TUMdi = class(TForm)
        Azul: TPanel;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  Guarda('UMdi.dfm', '''
    object UMdi: TUMdi
      Left = 0
      Top = 0
      ClientHeight = 100
      ClientWidth = 200
      Color = clWhite
      FormStyle = fsMDIChild
      Visible = True
      object Azul: TPanel
        Left = 60
        Top = 20
        Width = 80
        Height = 50
        Color = clBlue
        ParentBackground = False
        TabOrder = 0
      end
    end

    ''');
  // cuatro controles en fila, 160 de ancho y 23 de alto, a 10 de la izquierda y cada 40 hacia abajo
  Controles := [Junta(['EVacio', 'TEdit', '    TextHint = ''Pista de prueba'''#10]),
    Junta(['ELleno', 'TEdit', '    Text = ''Texto real'''#10'    TextHint = ''Pista de prueba'''#10]),
    Junta(['CVacio', 'TComboBox', '    TextHint = ''Pista de prueba'''#10])];
  var Dfm := '''
    object UHint: TUHint
      Left = 0
      Top = 0
      ClientHeight = 180
      ClientWidth = 200
      Color = clBtnFace

    ''';
  // el nombre, la clase y lo suyo de cada control
  var Los: TArray<TArray<string>> := [
    ['EVacio', 'TEdit', '    TextHint = ''Pista de prueba'''#10],
    ['ELleno', 'TEdit', '    Text = ''Texto real'''#10'    TextHint = ''Pista de prueba'''#10],
    ['CVacio', 'TComboBox', '    TextHint = ''Pista de prueba'''#10]];
  for var N := 0 to High(Los) do
    Dfm := Dfm + Format('  object %s: %s'#10'    Left = 10'#10'    Top = %d'#10'    Width = 160'#10'    Height = 23'#10'%s' +
      '    TabOrder = %d'#10'  end'#10, [Los[N][0], Los[N][1], 10 + 40 * N, Los[N][2], N]);
  Guarda('UHint.dfm', Dfm + 'end'#10);
  Guarda('UHint.pas', Format('unit UHint;'#10#10'interface'#10#10'uses'#10'  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, ' +
      'System.Classes;'#10#10'type'#10'  TUHint = class(TForm)'#10'%s  end;'#10#10'implementation'#10#10'{$R ' +
      '*.dfm}'#10#10'end.'#10, ['    EVacio: TEdit;'#10'    ELleno: TEdit;'#10'    CVacio: TComboBox;'#10]));
  var Dijo: string;
  for var Fid in ['print', 'window'] do
  begin
    var Png := Pinta('UMdi', Fid, Dijo);
    Check(IfThen(Fid = 'print', 'M1 print: el hijo MDI se pinta, su panel azul. ROJO contra 7e01b8d4',
      'M2 window: lo mismo. ROJO contra 7e01b8d4'), (Png <> '') and (Pixeles(Png, [Point(100, 45)])[0] = $FF0000), Dijo);
  end;
  Arranca(['DELPHI_MCP_ROOTS=' + F], 180);
  var R := Llama('delphi_designer', ['command', 'preview', 'path', F + '\UMdi.dfm', 'out', F + '\srv.png', 'inline', False],
    180);
  var R2 := Llama('delphi_designer', ['command', 'layout', 'path', F + '\UMdi.dfm'], 180);
  var Cajas := TJson.De(R2).TextosDe(['boxes', 'name']);
  Check('M3 por el servidor: preview y layout del hijo MDI, sin DSGN-061. ROJO contra 7e01b8d4', Existe(F + '\srv.png') and
    not Es(R + R2, SR_DESIGNER_RENDER_FALLO_FMT) and MatchStr('Azul', Cajas), Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  var DijoP, DijoW: string;
  var Hp := Pinta('UHint', 'print', DijoP);
  var Hw := Pinta('UHint', 'window', DijoW);
  if (Hp = '') or (Hw = '') then
    Check('H0 el form de las pistas se pinta en los dos', False, Dice([DijoP, DijoW]))
  else
  begin
    var W0, G0, W2, G2, P0, GP0, W1, G1, P1, GP1: Integer;
    Tinta(Hw, 0, W0, G0);
    Tinta(Hp, 0, P0, GP0);
    Tinta(Hw, 2, W2, G2, 24);
    Check('H1 window (el juez): el edit vacio con TextHint lleva tinta, gris; el combo vacio, tambien',
      (W0 > 30) and (G0 > 60) and (W2 > 30), Dice([W0, G0, W2, G2]));
    Check('H2 print interactivo: el edit vacio con su pista, la de Windows', (P0 > 30) and (GP0 > 60), Dice([P0, GP0, W0, G0]));
    Tinta(Hw, 1, W1, G1);
    Tinta(Hp, 1, P1, GP1);
    Check('H4 lo que ya funcionaba: el edit con texto, tinta OSCURA en los dos (el texto, no la pista)',
      (W1 > 30) and (P1 > 30) and (G1 < GP0) and (GP1 < GP0), Dice([P1, GP1, W1, G1, P0, GP0]));
  end;
end;

initialization
  Apunta('preview_c9_129', 'C9: print contra window, el hijo MDI y el texto de ayuda (1.29)', TPreviewC9129);

end.
