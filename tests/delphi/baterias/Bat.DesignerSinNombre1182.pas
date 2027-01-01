unit Bat.DesignerSinNombre1182;

{ B3 rev6 del punto 7 de la 1.18.2: el juez del orden (designer set index= /
  before= / after=) con componentes SIN nombre ('object TTimer'). Comparaba
  solo los hijos CON nombre: un hermano sin nombre no contaba, y un orden que el
  IDE no guarda respecto a el se escribia diciendo "Placed where the IDE's own
  writer keeps it". Un padre sin nombre se buscaba por su CLASE y salia DSGN-143
  "loaded the form without TPanel", que no es lo que pasa.

    N1 un padre sin nombre: DSGN-150 (lo dice) y nada escrito (ROJO en produccion:
       DSGN-143 "without TPanel")
    N2 Button2 detras de un TTimer SIN nombre (index= el ultimo): el IDE escribe
       los controles antes; se niega con SU orden (DSGN-136), nada escrito (ROJO en
       produccion: se escribia)
    N3 control: Button2 delante de Button1 con el TTimer sin nombre al lado: se
       escribe (el IDE lo guarda)

  Y los sin nombre emparejados por clase (D3 y D4 del revisor de cierre, MEDIDOS):
    N4 el ANCESTRO tiene un TTimer sin nombre y la hija el suyo y Timer1: set
       Timer1 index=1 se escribe (el IDE lo guarda; ROJO en produccion: DSGN-136
       citando un '(unnamed TTimer #2)' que no esta en el fichero)
    N5 un TTimer sin nombre metido a mano en un TPanel (el IDE lo escribe en la
       raiz): Button2 delante de Button1 en ese panel se escribe (ROJO en
       produccion: DSGN-143 con la causa falsa)

  De tests\python\test_designer_sin_nombre_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDesignerSinNombre1182 = class(TPrueba)
  strict private
    function Orden(const Path: string): TArray<string>;
    function Dsg(const Path: string; const Args: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerSinNombre1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerSinNombre1182.Orden(const Path: string): TArray<string>;
begin
  Result := Cada(LosQue(Lineas(TextoUtf8(Path)), function(const L: string): Boolean
begin
  Result := L.StartsWith('  object ');
end), function(L: string): string
begin
  Result := L.Trim;
end);
end;

function TDesignerSinNombre1182.Dsg(const Path: string; const Args: array of const): string;
begin
  Result := Llama('delphi_designer', Une(['command', 'set', 'path', Path], Args), 240);
end;

procedure TDesignerSinNombre1182.Mide;
begin
  var PAS := 'unit U%s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, Vcl.Controls, Vcl.Forms, ' +
      'Vcl.StdCtrls, Vcl.ExtCtrls;'#13#10#13#10'type'#13#10'  TForm1 = class(TForm)'#13#10'    Button1: ' +
      'TButton;'#13#10'    Button2: TButton;'#13#10'  end;'#13#10#13#10'var'#13#10'  Form1: ' +
      'TForm1;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  var HDR := 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Form1'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10;
  var Bot1 := '  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    TabOrder = 0'#13#10'  end'#13#10;
  var Bot2 := '  object Button2: TButton'#13#10'    Left = 8'#13#10'    Top = 80'#13#10'    TabOrder = 1'#13#10'  end'#13#10;
  var Timer := '  object TTimer'#13#10'    Left = 200'#13#10'    Top = 8'#13#10'  end'#13#10;
  var Padre := Jaula + '\UPadre.dfm';
  var TPadre := HDR + '  object TPanel'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    TabOrder = 0'#13#10'    object ' +
      'Button1: TButton'#13#10'      Left = 8'#13#10'      Top = 8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'    ' +
      'object Button2: TButton'#13#10'      Left = 8'#13#10'      Top = 40'#13#10'      TabOrder = 1'#13#10'    ' +
      'end'#13#10'  end'#13#10'end'#13#10;
  EscribeCrudo(Padre, TPadre);
  EscribeCrudo(Jaula + '\UPadre.pas', Format(PAS, ['Padre']));
  var PAST := 'unit U%s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, Vcl.Controls, Vcl.Forms, ' +
      'Vcl.StdCtrls, Vcl.ExtCtrls%s;'#13#10#13#10'type'#13#10'  TForm%s = class(%s)'#13#10'%s  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Jaula + '\UBaseT.dfm', 'object FormBaseT: TFormBaseT'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption ' +
      '= ''B'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object TTimer'#13#10'    Left = ' +
      '8'#13#10'    Top = 8'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UBaseT.pas', Format(PAST, ['BaseT', '', 'BaseT', 'TForm', '']));
  var Hijat := Jaula + '\UHijaT.dfm';
  EscribeCrudo(Hijat, 'inherited FormHijaT: TFormHijaT'#13#10'  Caption = ''H'''#13#10'  object TTimer'#13#10'    Left ' +
      '= 100'#13#10'    Top = 8'#13#10'  end'#13#10'  object Timer1: TTimer'#13#10'    Left = 150'#13#10'    Top = ' +
      '8'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UHijaT.pas', Format(PAST, ['HijaT', ', UBaseT', 'HijaT', 'TFormBaseT', '    Timer1: TTimer;'#13#10]));
  var Anid := Jaula + '\UAnid.dfm';
  EscribeCrudo(Anid, HDR + '  object Panel1: TPanel'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    TabOrder = ' +
      '0'#13#10'    object TTimer'#13#10'      Left = 100'#13#10'      Top = 8'#13#10'    end'#13#10'    object ' +
      'Button1: TButton'#13#10'      Left = 8'#13#10'      Top = 8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'    ' +
      'object Button2: TButton'#13#10'      Left = 8'#13#10'      Top = 40'#13#10'      TabOrder = 1'#13#10'    ' +
      'end'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\UAnid.pas', Format(PAST,
    ['Anid', '', '1', 'TForm', '    Panel1: TPanel;'#13#10'    Button1: TButton;'#13#10'    Button2: TButton;'#13#10]));
  var Herm := Jaula + '\UHerm.dfm';
  var THerm := HDR + Bot1 + Bot2 + Timer + 'end'#13#10;
  EscribeCrudo(Herm, THerm);
  EscribeCrudo(Jaula + '\UHerm.pas', Format(PAS, ['Herm']));
  Arranca([], 300);
  var R := Dsg(Padre, ['component', 'Button2', 'before', 'Button1']);
  Check('N1 un padre SIN nombre: DSGN-150 y nada escrito (no "without TPanel")', Rechazado(R) and
    Es(R, SR_DESIGNER_ORDEN_PADRE_SIN_NOMBRE_FMT) and (Crudo(Padre) = TPadre), Copy(R, 1, 300));
  R := Dsg(Herm, ['component', 'Button2', 'index', 3]);
  Check('N2 Button2 detras de un TTimer SIN nombre: el IDE no lo guarda (DSGN-136, su orden), nada escrito', Rechazado(R) and
    Es(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and R.Contains('TTimer') and (Crudo(Herm) = THerm),
    Dice([Copy(R, 1, 300), Junta(Orden(Herm))]));
  EscribeCrudo(Herm, THerm);
  // N3-N5: exito es no fallar; not mc.rechazado dejaba pasar un INTERNAL (revisor de baterias de la 1.27)
  R := Dsg(Herm, ['component', 'Button2', 'before', 'Button1']);
  Check('N3 control: Button2 delante de Button1 con el TTimer sin nombre al lado: se escribe', not Fallo(R) and
    Iguales(Orden(Herm), ['object Button2: TButton', 'object Button1: TButton', 'object TTimer']),
    Dice([Copy(R, 1, 300), Junta(Orden(Herm))]));
  R := Dsg(Hijat, ['component', 'Timer1', 'index', 1]);
  Check('N4 el ancestro con un TTimer sin nombre: Timer1 el primero de la hija se escribe (sin #2 fantasma)', not Fallo(R) and
    not R.Contains('#2') and Iguales(Orden(Hijat), ['object Timer1: TTimer', 'object TTimer']),
    Dice([Copy(R, 1, 300), Junta(Orden(Hijat))]));
  R := Dsg(Anid, ['component', 'Button2', 'before', 'Button1']);
  var T := TextoUtf8(Anid);
  Check('N5 un TTimer sin nombre anidado a mano en el panel: Button2 delante de Button1 se escribe', not Fallo(R) and
    (T.IndexOf('object Button2') < T.IndexOf('object Button1')), Copy(R, 1, 300));
end;

initialization
  Apunta('designer_sin_nombre_1182', 'designer: el orden con componentes sin nombre 1182 (B3 rev6)', TDesignerSinNombre1182);

end.
