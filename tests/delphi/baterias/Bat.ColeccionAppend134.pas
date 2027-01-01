unit Bat.ColeccionAppend134;

{ 1.34 (C1, informe de campo de un agente, 10-dic-2026): delphi_designer set toma una coleccion ENTERA; para
  anadir 2 iconos a un TImageList FMX con 25 el agente tenia que mandar ~4300 lineas de hex (o rodearlo con
  delphi_edit anclando en el ultimo item). Ahora set con append=true toma solo los items NUEVOS: el servidor
  compone la coleccion entera (los de antes tal como estan, detras los nuevos) y la pasa por el mismo set - el
  convertidor y el escritor del IDE la dejan como la guarda el IDE -, y la respuesta no repite los de antes.

  Los items de antes se comparan con el formato del IDE: cada fixture se pasa primero por set ENTERO, que la
  deja como la escribe el IDE, y la foto se toma despues.

    A1 VCL, Panels de un TStatusBar: append de uno; los de antes byte a byte y la respuesta sin ellos (DSGN-248)
    A2 ...append de dos en una llamada
    A3 ...append a una coleccion vacia (la propiedad no estaba escrita)
    B1 FMX, TImageList: append en Source y en Destination en UNA escritura (items, "append": true), con un PNG;
       los de antes (su hex) intactos y fuera de la respuesta
    C1 value que no es una lista de items: DSGN-245; append con props, en Name o con items suelto: DSGN-247 /
       el de items; append en una propiedad que no es una coleccion: DSGN-249 (en Hint escribia la lista como su
       texto: lo vio esta bateria). Nada escrito
    C2 la coleccion de un componente heredado que no la escribe en el hijo: DSGN-246 (sustituiria las del ancestro)
    D1 los dos forms pasan el lint (el parser del IDE)

  De tests\python\test_coleccion_append_134.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TColeccionAppend134 = class(TPrueba)
  strict private
    function Guarda(const Nombre: string; const ElTexto: string): string;
    function Png1x1(const Rgba: string): string;
    function Bloque(const ElTexto: string; const Prop: string; Sangria_: Integer): TArray<string>;
    function DeAntesIntactos(const Antes: TArray<string>; const Despues: TArray<string>): Boolean;
    function Fuente(const Nombre: string; const Hexa: string): string;
    function Destino(const Nombre: string): string;
    function Trozo(const T: string; const D: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TColeccionAppend134.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TColeccionAppend134.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var P := Jaula + '\' + Nombre;
  EscribeDos(P, ElTexto);
  Result := P;
end;

{ En hexadecimal, como lo escribe un form. }
function AHexa(const ACrudo: string): string;
begin
  Result := '';
  for var C in ACrudo do
    Result := Result + IntToHex(Ord(C), 2);
end;

{ Un trozo de uno que no esta en el otro. }
function SoloDe(const AUno, AOtro: string): string;
begin
  for var I := 1 to Length(AUno) - 24 do
    if not AOtro.Contains(Copy(AUno, I, 24)) then
      Exit(Copy(AUno, I, 24));
  raise EBateria.Create('los dos PNG son iguales');
end;

{ Un PNG de 1x1, compuesto aqui: ningun fichero de fuera. Rgba, sus cuatro bytes en crudo. }
function TColeccionAppend134.Png1x1(const Rgba: string): string;
begin
  Result := #$0089'PNG'#13#10#26#10 + Trozo('IHDR', Empaqueta('>IIBBBBB', [1, 1, 8, 6, 0, 0, 0])) +
    Trozo('IDAT', Comprime(#0 + Rgba)) + Trozo('IEND', '');
end;

{ Las lineas de la coleccion prop escrita con esa sangria: de 'prop = <' a su 'end>'. }
function TColeccionAppend134.Bloque(const ElTexto: string; const Prop: string; Sangria_: Integer): TArray<string>;
begin
  var LasLineas := ElTexto.Split([#13#10]);
  var Ini := IndexStr(StringOfChar(' ', Sangria_) + Prop + ' = <', LasLineas);
  var Fin := Ini + IndexStr(StringOfChar(' ', Sangria_ + 2) + 'end>', Copy(LasLineas, Ini, MaxInt));
  Result := Tajada(LasLineas, Ini, Fin + 1);
end;

{ Los items de antes, byte a byte: todas sus lineas menos el 'end>' que cerraba la coleccion. }
function TColeccionAppend134.DeAntesIntactos(const Antes: TArray<string>; const Despues: TArray<string>): Boolean;
begin
  Result := (Length(Despues) > Length(Antes)) and Iguales(Copy(Despues, 0, Length(Antes) - 1), Copy(Antes, 0, Length(Antes) - 1)) and
    (Antes[High(Antes)].Trim = 'end>') and (Despues[Length(Antes) - 1].Trim = 'end');
end;

function TColeccionAppend134.Fuente(const Nombre: string; const Hexa: string): string;
begin
  Result := Format('< item MultiResBitmap = < item Width = 1 Height = 1 PNG = {%s} end > Name = ''%s'' end >', [Hexa, Nombre]);
end;

function TColeccionAppend134.Destino(const Nombre: string): string;
begin
  Result := Format('< item Layers = < item Name = ''%s'' SourceRect.Right = 1.000000000000000000 SourceRect.Bottom = ' +
      '1.000000000000000000 end > end >', [Nombre]);
end;

function TColeccionAppend134.Trozo(const T: string; const D: string): string;
begin
  Result := Empaqueta('>I', [Length(D)]) + T + D + Empaqueta('>I', [Crc32(T + D) and 4294967295]);
end;

procedure TColeccionAppend134.Mide;
begin
  var BarraPAS := Guarda('UBarra.pas', '''
    unit UBarra;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls;

    type
      TFormBarra = class(TForm)
        StatusBar1: TStatusBar;
        StatusBar2: TStatusBar;
      end;

    var
      FormBarra: TFormBarra;

    implementation

    {$R *.dfm}

    end.

    ''');
  var Barra := Guarda('UBarra.dfm', '''
    object FormBarra: TFormBarra
      Left = 0
      Top = 0
      Caption = 'FormBarra'
      ClientHeight = 200
      ClientWidth = 300
      object StatusBar1: TStatusBar
        Left = 0
        Top = 162
        Width = 300
        Height = 19
      end
      object StatusBar2: TStatusBar
        Left = 0
        Top = 181
        Width = 300
        Height = 19
      end
    end

    ''');
  var IconosPAS := Guarda('UIconos.pas', '''
    unit UIconos;

    interface

    uses
      System.SysUtils, System.Types, System.UITypes, System.Classes,
      FMX.Types, FMX.Controls, FMX.Forms, FMX.ImgList;

    type
      TFormIconos = class(TForm)
        ImageList1: TImageList;
      end;

    var
      FormIconos: TFormIconos;

    implementation

    {$R *.fmx}

    end.

    ''');
  var Iconos := Guarda('UIconos.fmx', '''
    object FormIconos: TFormIconos
      Left = 0
      Top = 0
      Caption = 'FormIconos'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object ImageList1: TImageList
        Left = 40
        Top = 40
      end
    end

    ''');
  var Rojo := AHexa(Png1x1(#$00FF#0#0#$00FF));
  var Verde := AHexa(Png1x1(#0#$00FF#0#$00FF));
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var Rt := EsperaTabla(Srv, Fw);
    Exige(TablaLista(Rt), Dice([Fw, Copy(Rt, 1, 300)]));
  end;
  // los fixtures, por el escritor del IDE: set ENTERO
  var R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels', 'value',
    '< item Text = ''Uno'' Width = 80 end item Text = ''Dos'' Width = 80 end >']);
  Exige(not Fallo(R), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'set', 'path', Iconos, 'items',
    Lista([Obj(['component', 'ImageList1', 'prop', 'Source', 'value', Fuente('uno', Rojo)]),
    Obj(['component', 'ImageList1', 'prop', 'Destination', 'value', Destino('uno')])])]);
  Exige(not Fallo(R), Copy(R, 1, 400));
  // A: VCL, los Panels de un TStatusBar
  var Antes := Bloque(TalCual(Barra), 'Panels', 4);
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels', 'value',
    '< item Text = ''Tres'' Width = 50 end >', 'append', True]);
  var Despues := Bloque(TalCual(Barra), 'Panels', 4);
  Check('A1 append de un panel: los de antes byte a byte y el nuevo detras', not Fallo(R) and
    DeAntesIntactos(Antes, Despues) and string.Join(#10, Copy(Despues, Length(Antes), MaxInt)).Contains('Text = ''Tres'''),
    Dice([Copy(R, 1, 400), Junta(Antes), Junta(Despues)]));
  Check('A1 la respuesta dice lo anadido y no repite los de antes (DSGN-248)', Es(R, SN_DESIGNER_APPEND_FMT) and
    R.Contains('''Tres''') and not R.Contains('''Uno''') and not R.Contains('''Dos'''), Copy(R, 1, 600));
  Antes := Despues;
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels', 'value',
    '< item Text = ''Cuatro'' end item Text = ''Cinco'' end >', 'append', True]);
  Despues := Bloque(TalCual(Barra), 'Panels', 4);
  var Nuevos := string.Join(#10, Copy(Despues, Length(Antes), MaxInt));
  Check('A2 append de dos en una llamada, en su orden', not Fallo(R) and DeAntesIntactos(Antes, Despues) and
    (0 <= Nuevos.IndexOf('''Cuatro''')) and (Nuevos.IndexOf('''Cuatro''') < Nuevos.IndexOf('''Cinco''')),
    Dice([Copy(R, 1, 300), Junta(Despues)]));
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar2', 'prop', 'Panels', 'value',
    '< item Text = ''Solo'' end >', 'append', True]);
  var Segunda := TalCual(Barra).Split(['object StatusBar2'])[1];
  Check('A3 append a una coleccion vacia (la propiedad no estaba escrita): la coleccion son los nuevos', not Fallo(R) and
    Segunda.Contains('Panels = <') and Segunda.Contains('Text = ''Solo'''), Dice([Copy(R, 1, 300), Copy(Segunda, 1, 400)]));
  // B: FMX, un TImageList: Source y Destination en una escritura
  var FuAntes := Bloque(TalCual(Iconos), 'Source', 4);
  var DeAntes := Bloque(TalCual(Iconos), 'Destination', 4);
  var T0 := Segundos;
  R := Llama('delphi_designer', ['command', 'set', 'path', Iconos, 'items',
    Lista([Obj(['component', 'ImageList1', 'prop', 'Source', 'value', Fuente('dos', Verde), 'append', True]),
    Obj(['component', 'ImageList1', 'prop', 'Destination', 'value', Destino('dos'), 'append', True])])]);
  var Ms := Trunc((Segundos - T0) * 1000);
  var Fu := Bloque(TalCual(Iconos), 'Source', 4);
  var De := Bloque(TalCual(Iconos), 'Destination', 4);
  Check(Format('B1 TImageList: Source y Destination con su nuevo item, los de antes intactos (%d ms)', [Ms]), not Fallo(R) and
    DeAntesIntactos(FuAntes, Fu) and DeAntesIntactos(DeAntes, De) and
    string.Join(#10, Copy(Fu, Length(FuAntes), MaxInt)).Contains('Name = ''dos''') and
    string.Join(#10, Copy(De, Length(DeAntes), MaxInt)).Contains('Name = ''dos'''),
    Dice([Copy(R, 1, 400), Junta(Copy(Fu, Length(Fu) - 12, 12)), Junta(Copy(De, Length(De) - 8, 8))]));
  // (los dos PNG empiezan igual: la firma y el IHDR de un 1x1; se busca un trozo que solo tiene el de antes)
  var SoloRojo := SoloDe(Rojo, Verde);
  // (con su ancla positiva: un fallo o un timeout tampoco lo repetian; B9 del revisor de baterias de la 1.34)
  var SoloVerde := SoloDe(Verde, Rojo);
  Check('B1 la respuesta trae lo anadido y no repite el hex de los de antes', not Fallo(R) and R.Contains(SoloVerde) and
    not R.Contains(SoloRojo), Copy(R, 1, 300));
  // C: lo que no es, sin escribir nada
  var Foto: TArray<string> := [Crudo(Barra), Crudo(Iconos)];
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels', 'value',
    '''Seis''', 'append', True]);
  Check('C1 value que no es una lista de items: DSGN-245', Rechazado(R) and Es(R, SR_DESIGNER_APPEND_NO_ITEMS_FMT),
    Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'props', 'Height=20', 'append',
    True]);
  Check('C1 append con props: DSGN-247', Rechazado(R) and Es(R, SR_DESIGNER_APPEND_SOLO), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Name', 'value', 'Otra',
    'append', True]);
  Check('C1 append en Name: DSGN-247', Rechazado(R) and Es(R, SR_DESIGNER_APPEND_SOLO), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'append', True, 'items',
    Lista([Obj(['component', 'StatusBar1', 'prop', 'Panels', 'value', '< item Text = ''Siete'' end >'])])]);
  Check('C1 append suelto con items: el de items (cada entrada lleva el suyo)', Rechazado(R) and
    Es(R, SR_DESIGNER_SET_ITEMS_Y_SUELTO), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Hint', 'value',
    '< item Text = ''Ocho'' end >', 'append', True]);
  Check('C1 append en una propiedad que no es una coleccion (Hint): DSGN-249; la lista se escribia como su texto',
    Rechazado(R) and Es(R, SR_DESIGNER_APPEND_NO_COLECCION_FMT), Copy(R, 1, 300));
  Check('C1 nada escrito', Iguales([Crudo(Barra), Crudo(Iconos)], Foto), '');
  // C2: un componente heredado que no escribe su coleccion aqui: anadir sustituiria los del ancestro
  Guarda('UHija.pas', '''
    unit UHija;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls, UBarra;

    type
      TFormHija = class(TFormBarra)
      end;

    var
      FormHija: TFormHija;

    implementation

    {$R *.dfm}

    end.

    ''');
  var Hija := Guarda('UHija.dfm', '''
    inherited FormHija: TFormHija
      Caption = 'FormHija'
      inherited StatusBar1: TStatusBar
      end
    end

    ''');
  var AntesHija := Crudo(Hija);
  R := Llama('delphi_designer', ['command', 'set', 'path', Hija, 'component', 'StatusBar1', 'prop', 'Panels', 'value',
    '< item Text = ''Nueve'' end >', 'append', True]);
  Check('C2 la coleccion heredada sin escribir en el hijo: DSGN-246 y nada escrito (sustituiria los del ancestro)',
    Rechazado(R) and Es(R, SR_DESIGNER_APPEND_HEREDADA_FMT) and (Crudo(Hija) = AntesHija), Copy(R, 1, 400));
  // D: el parser del IDE los lee
  for var P in [Barra, Iconos] do
  begin
    R := Llama('delphi_designer', ['command', 'lint', 'path', P]);
    Check(Format('D1 %s pasa el lint', [ExtractFileName(P)]), Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 400));
  end;
end;

initialization
  Apunta('coleccion_append_134', 'set append: anadir items a una coleccion sin mandarla entera (C1 de la 1.34)',
    TColeccionAppend134);

end.
