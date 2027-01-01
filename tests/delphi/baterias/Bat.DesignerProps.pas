unit Bat.DesignerProps;

{ delphi_designer con VARIAS propiedades de una vez: props (3.10 de la 1.18.0;
  replica de Hermes: copiar un form era un insert y un set por propiedad). Cada
  una se juzga como set juzga una, todas en memoria y UNA escritura - todo o
  nada -, y el resultado pasa por el parser del IDE (9.B).

    Q1  set props: dos propiedades de Button1 en una llamada, las dos escritas
    Q2  ...todo o nada: con una que no existe, ninguna (DSGN-129 nombra la entrada)
    Q3  un ';' dentro de un valor entre comillas no parte la entrada
    Q4  insert con props: el bloque nace con ellas (Text, Position.X como el IDE)
    Q5  ...todo o nada: con una mala no se escribe ni el form ni la unidad
    Q6  la sintaxis: Name va solo (DSGN-130), una propiedad dos veces (DSGN-131),
        props con prop/value (DSGN-132), una entrada sin '=' (DSGN-128)
    Q7  revisor 2 de la noche, M-A: una comilla que no EMPIEZA el valor es una
        letra (Don't save): no se traga la entrada de detras; uno que se abre y
        no se cierra, DSGN-134 y nada escrito
    Q8  B-3: solo nil sobre referencias que no estan no reescribe el form
        (DSGN-112, como set de una); insert con un nil lo dice en su entrada
    Q9  V73 (1.23.1): en props, X= explicito es el valor VACIO y lo juzga su tipo:
        Text= es la cadena vacia (como Text=''), Opacity= lo niega su tipo (no
        DSGN-090 "value is missing"); y DSGN-090 de un set sin valor dice que la
        cadena vacia va como ''

  De tests\python\test_designer_props.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDesignerProps = class(TPrueba)
  strict private
    FMX: string;
    function BytesDe(const P: string): string;
    function J(const R: string): TJson;
    function Dsg(const Args: array of const): string;
  public
    procedure Mide; override;
  end;

function TDesignerProps.BytesDe(const P: string): string;
begin
  Result := Crudo(P);
end;

function TDesignerProps.J(const R: string): TJson;
begin
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TDesignerProps.Dsg(const Args: array of const): string;
begin
  Result := Llama('delphi_designer', Une(['path', FMX], Args), 240);
end;

procedure TDesignerProps.Mide;
begin
  FMX := Jaula + '\UProps.fmx';
  var PAS := Jaula + '\UProps.pas';
  EscribeCrudo(FMX, 'object Form1: TForm1'#13#10'  Caption = ''Form1'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth ' +
      '= 300'#13#10'  object Button1: TButton'#13#10'    Position.X = 10.000000000000000000'#13#10'    Position.Y = ' +
      '10.000000000000000000'#13#10'    TabOrder = 0'#13#10'    Text = ''Button1'''#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(PAS, 'unit UProps;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, FMX.Types, ' +
      'FMX.Controls, FMX.Forms, FMX.StdCtrls;'#13#10#13#10'type'#13#10'  TForm1 = class(TForm)'#13#10'    Button1: ' +
      'TButton;'#13#10'  end;'#13#10#13#10'var'#13#10'  Form1: TForm1;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.fmx}'#13#10#13#10'end.'#13#10);
  Arranca([], 300);
  var R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=Uno;Opacity=0.5']);
  var F := BytesDe(FMX);
  Check('Q1 set props: dos propiedades en una llamada, las dos escritas', not Fallo(R) and F.Contains('Text = ''Uno''') and
    F.Contains('Opacity = 0.5') and R.Contains('"props"'), Copy(R, 1, 400));
  var Antes := BytesDe(FMX);
  R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=Dos;Inventada=3']);
  Check('Q2 ...todo o nada: con una propiedad que no existe no se escribe ninguna (DSGN-129, entrada 2)',
    Abre(R, SR_DESIGNER_PROPS_ENTRADA_FMT) and R.Contains('entry 2') and (BytesDe(FMX) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=''a;b'';Opacity=0.7']);
  F := BytesDe(FMX);
  // un Single como el IDE
  Check('Q3 un '';'' dentro de un valor entre comillas no parte la entrada', not Fallo(R) and F.Contains('Text = ''a;b''') and
    F.Contains('Opacity = 0.6999'), Copy(R, 1, 400));
  var PasAntes := BytesDe(PAS);
  R := Dsg(['command', 'insert', 'classname', 'TLabel', 'component', 'Etiqueta1', 'props', 'Text=Hola;Position.X=40']);
  F := BytesDe(FMX);
  Check('Q4 insert con props: el bloque nace con ellas (Position.X con sus 18 decimales, como el IDE)', not Fallo(R) and
    F.Contains('object Etiqueta1: TLabel') and F.Contains('Text = ''Hola''') and
    F.Contains('Position.X = 40.000000000000000000') and BytesDe(PAS).Contains('Etiqueta1: TLabel;'), Copy(R, 1, 500));
  Antes := BytesDe(FMX);
  PasAntes := BytesDe(PAS);
  R := Dsg(['command', 'insert', 'classname', 'TLabel', 'component', 'Etiqueta2', 'props', 'Text=Mal;Inventada=1']);
  Check('Q5 ...todo o nada: con una propiedad mala no se escribe ni el form ni la unidad',
    Abre(R, SR_DESIGNER_PROPS_ENTRADA_FMT) and (BytesDe(FMX) = Antes) and (BytesDe(PAS) = PasAntes), Copy(R, 1, 400));
  Antes := BytesDe(FMX);
  var Malos: TArray<string> := [Dsg(['command', 'set', 'component', 'Button1', 'props', 'Name=Otro']),
    Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=a;Text=b']),
    Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=a', 'prop', 'Opacity', 'value', '1']),
    Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text'])];
  Check('Q6 la sintaxis: Name solo (130), dos veces (131), con prop/value (132), sin = (128); nada escrito',
    Abre(Malos[0], SR_DESIGNER_PROPS_NAME_FMT) and Abre(Malos[1], SR_DESIGNER_PROPS_DOBLE_FMT) and
    Abre(Malos[2], SR_DESIGNER_PROPS_SOLO) and Abre(Malos[3], SR_DESIGNER_PROPS_PAR_FMT) and (BytesDe(FMX) = Antes),
    Junta(Cada(Malos, function(M: string): string
begin
  Result := Copy(M, 1, 120);
end)));
  R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=Don''t save;Opacity=0.25']);
  F := BytesDe(FMX);
  // el compositor: #39
  Check('Q7 un apostrofo en un valor sin comillas (Don''t save) es una letra: las dos entradas se escriben', not Fallo(R) and
    F.Contains('Text = ''Don''#39''t save''') and F.Contains('Opacity = 0.25'), Copy(R, 1, 400));
  Antes := BytesDe(FMX);
  R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=''abierta;Opacity=0.5']);
  Check('Q7 ...un literal que se abre y no se cierra: DSGN-134 y nada escrito',
    Abre(R, SR_DESIGNER_COMILLA_SIN_CERRAR_FMT) and (BytesDe(FMX) = Antes), Copy(R, 1, 400));
  Antes := BytesDe(FMX);
  R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'PopupMenu=nil']);
  // la respuesta ES la nota (abre con ella), no un set con la nota dentro: con el bloque que no escribe quitado, el JSON
  // tambien la llevaba y reescribir daba los mismos bytes (revisor 3, B-1: el check era una guarda)
  Check('Q8 solo nil sobre una referencia que no esta: DSGN-112 y el form NO se reescribe (B-3)',
    Abre(R, SN_DESIGNER_NADA_QUE_QUITAR_FMT) and not R.TrimLeft.StartsWith('{') and (BytesDe(FMX) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'insert', 'classname', 'TLabel', 'component', 'Etiqueta3', 'props', 'Text=Tres;PopupMenu=nil']);
  var Props := LosQue(J(R)['props'].Lista, function(const P: TJson): Boolean
begin
  Result := (P['prop'].Txt = 'PopupMenu');
end);
  Check('Q8 ...insert con un nil que no hay que quitar: su entrada lo dice (DSGN-112), no value nil', not Fallo(R) and
    (Length(Props) = 1) and not Props[0].Trae('value') and Es(Props[0]['note'].Txt, SN_DESIGNER_NADA_QUE_QUITAR_FMT),
    Copy(R, 1, 500));
  // V73: Text= en props era DSGN-090 "value is missing", y Text='' pasaba
  R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'Text=;Opacity=0.4']);
  F := BytesDe(FMX);
  Check('Q9 props con Text= vacio: la cadena vacia, como Text='''' (era DSGN-090), y la otra entrada tambien',
    not Fallo(R) and not Es(R, SR_DESIGNER_SET_SIN_VALOR) and not F.Contains('Don''#39''t save') and
    F.Contains('Opacity = 0.4'), Copy(R, 1, 400));
  Antes := BytesDe(FMX);
  R := Dsg(['command', 'set', 'component', 'Button1', 'props', 'Opacity=;Text=Tres']);
  Check('Q9 ...Opacity= vacio lo niega su TIPO en su entrada (no DSGN-090), y nada escrito',
    Abre(R, SR_DESIGNER_PROPS_ENTRADA_FMT) and R.Contains('entry 1') and not Es(R, SR_DESIGNER_SET_SIN_VALOR) and
    (BytesDe(FMX) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'component', 'Button1', 'prop', 'Text', 'value', '']);
  Check('Q9 ...set de una sin value: DSGN-090, que dice que la cadena vacia va como ''''',
    Abre(R, SR_DESIGNER_SET_SIN_VALOR) and R.Contains('''''') and (BytesDe(FMX) = Antes), Copy(R, 1, 400));
end;

initialization
  Apunta('designer_props', 'designer props', TDesignerProps);

end.
