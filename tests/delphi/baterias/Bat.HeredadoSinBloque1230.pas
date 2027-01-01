unit Bat.HeredadoSinBloque1230;

{ Un heredado SIN bloque en la hija se toca como en el IDE (A16-G1, 1.23).

  El IDE escribe en una form heredada SOLO lo que difiere del ancestro (medido en
  el IDE el 24-oct-2026, con un Panel1 de la base que tiene Button1 y Button2:
  tocando el Caption de la form, ni Button1 ni Button2 tienen bloque en la hija;
  tocando Button1.Left escribe inherited Panel1 con inherited Button1 dentro y
  solo su Left). Asi que un heredado que nadie ha tocado no esta en el fichero, y
  get, set, delete e insert parent= de el decian DSGN-078 ("no hay ningun
  Button1"): el agente no tenia camino. Ahora set e insert parent= escriben sus
  bloques inherited (DSGN-171) donde el IDE los pone entre sus hermanos, get dice
  lo que es y como lo carga el IDE (DSGN-172), y delete y el renombrado dan la
  negativa de lo heredado (DSGN-084).

    H1  set Button1 Left=20: inherited Panel1 > inherited Button1 > Left = 20, y el lint del IDE lo carga
    H2  ...y despues set Button2: su bloque DETRAS del de Button1 (el orden del ancestro)
    H3  set Button2 primero y Button1 despues: el de Button1 DELANTE (el orden del IDE, no el ultimo)
    H4  donde lo pone el IDE entre los propios: DETRAS de un TLabel (la VCL escribe los graficos
        antes que las ventanas) y DELANTE de un TButton propio (lo heredado se crea antes)
    H5  insert TButton parent=Panel1: inherited Panel1 con el boton nuevo dentro
    H6  delete Button1 sin bloque: DSGN-084, nada escrito
    H7  renombrar Button1 sin bloque: DSGN-084, nada escrito
    H8  get Button1 sin bloque: DSGN-172 con sus lineas como lo carga el IDE
    H9  control: un nombre que no existe: DSGN-078 en get y en set
    H10 set parent=Panel1 de un Label9 propio: inherited Panel1 y el Label9 dentro

  Lo mismo en un frame puesto en linea: el escritor se salta tambien un hijo suyo que no
  difiere del frame (TWriter.WriteData), y DSGN-083 prometia poner aqui sus propiedades
  por su ruta (Marco1.Dentro), que decia DSGN-078. Medido el 24-oct: el juez escribe
  inline Marco1 con sus hijos dentro, y los encuentra por esa ruta.

    H11 set Marco1.Dentro Left=20: inline Marco1 > inherited PanelF > inherited Dentro > Left = 20
    H12 get Marco1.Fuera sin bloque: DSGN-172 del frame, con sus lineas
    H13 delete Marco1.Dentro sin bloque: DSGN-083, como con su bloque
    H14 insert parent=Marco1.PanelF sin bloque: DSGN-083

  Y before=/after= con un heredado sin bloque de referencia (decia DSGN-078): el juez lo
  ve donde lo crea el ancestro, y su bloque no se escribe (el IDE no escribe uno que no
  difiere, y sin [n] no cambia nada al cargar: TReader.ReadComponent).

    H15 Button7 before=Panel1: DSGN-136 con el orden del IDE (lo heredado se crea antes)
    H16 Label9 before=Panel1: ya esta (los graficos antes), en la 1 de 2 del FICHERO
    H17 Button8 after=Panel1: delante de Button7, sin bloque de Panel1, index 1 de 2

  Y los que el cambio de OTRO mueve (1.38, medido en el IDE por David el 26-dic-2026: la hija
  de un form de 620 con un alTop, un alClient y dos botones anclados a la derecha, ClientWidth
  a 900): sin su bloque, el boton se quedaba al ejecutar donde lo tiene el ancestro (un ancla
  no mueve a nadie al cargar: Left 520 donde el IDE guarda 800).

    H18 set ClientWidth=900 de la hija: los cuatro bloques inherited que guardo el IDE, cada uno
        dentro del de su padre y sin Explicit* ni DesignSize (ROJO sin el arreglo: solo el ancho)
    H19 ...y otra vez a 700: los mismos bloques, con lo suyo
    H20 insert de un alTop: el alClient del ancestro, realineado
    H21 (guarda) set Caption de la hija: ningun bloque

  Mutante: produccion antes de A16-G1 (r1222ao): H1-H8 y H10 rojos; antes de los
  hermanos (r1222ap): H11-H17 rojos, menos los dos lint, que miran un fichero sin tocar.

  De tests\python\test_heredado_sin_bloque_1230.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_USES = '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls';
  BASE_DFM = 'object FormBase: TFormBase'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Base'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Panel1: TPanel'#13#10'    Left = 8'#13#10'    Top ' +
      '= 8'#13#10'    Width = 200'#13#10'    Height = 150'#13#10'    TabOrder = 0'#13#10'    object Button1: ' +
      'TButton'#13#10'      Left = 8'#13#10'      Top = 8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'    object ' +
      'Button2: TButton'#13#10'      Left = 8'#13#10'      Top = 40'#13#10'      TabOrder = 1'#13#10'    end'#13#10'  ' +
      'end'#13#10'end'#13#10;
  CON_LABEL = '  object Label9: TLabel'#13#10'    Left = 240'#13#10'    Top = 8'#13#10'    Width = 34'#13#10'    Height ' +
      '= 15'#13#10'    Caption = ''Label9'''#13#10'  end'#13#10;
  CON_BOTON = '  object Button7: TButton'#13#10'    Left = 220'#13#10'    Top = 40'#13#10'    Width = 75'#13#10'    ' +
      'Height = 25'#13#10'    Caption = ''Button7'''#13#10'    TabOrder = 1'#13#10'  end'#13#10;
  CON_BOTON8 = '  object Button8: TButton'#13#10'    Left = 220'#13#10'    Top = 80'#13#10'    Width = 75'#13#10'    ' +
      'Height = 25'#13#10'    Caption = ''Button8'''#13#10'    TabOrder = 2'#13#10'  end'#13#10;
  MARCO_DFM = 'object Marco: TMarco'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Width = 200'#13#10'  Height = ' +
      '120'#13#10'  TabOrder = 0'#13#10'  object PanelF: TPanel'#13#10'    Left = 0'#13#10'    Top = 0'#13#10'    Width ' +
      '= 200'#13#10'    Height = 60'#13#10'    TabOrder = 0'#13#10'    object Dentro: TButton'#13#10'      Left = ' +
      '8'#13#10'      Top = 8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'  end'#13#10'  object Fuera: ' +
      'TButton'#13#10'    Left = 8'#13#10'    Top = 70'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10;

type
  THeredadoSinBloque1230 = class(TPrueba)
  strict private
    BasePAS: string;
    MarcoPAS: string;
    function Guarda(const P: string; const ElTexto: string): string;
    function Caso(const Nombre: string; const Cuerpo: string = ''; ConLabel: Boolean = False; ConBoton: Boolean = False; ConBoton8: Boolean = False): string;
    function CasoMarco(const Nombre: string): string;
    function LasLineas(const P: string): TArray<string>;
    function Dentro(const Ls: TArray<string>; const Padre: string; const Hijo: string): Boolean;
    function Antes(const Ls: TArray<string>; const A: string; const B: string): Boolean;
    function Dsg(const A: array of const): string;
    function Bloques(Ancho: Integer): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function THeredadoSinBloque1230.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function THeredadoSinBloque1230.Guarda(const P: string; const ElTexto: string): string;
begin
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, ElTexto);
  Result := P;
end;

{ Una carpeta con la base y una hija SIN bloques inherited (con su Label9, su Button7 o su Button8 propios si se piden): el form de la hija. }
function THeredadoSinBloque1230.Caso(const Nombre: string; const Cuerpo: string = ''; ConLabel: Boolean = False; ConBoton: Boolean = False; ConBoton8: Boolean = False): string;
begin
  var D := Jaula + '\' + Nombre;
  Guarda(D + '\UBase.dfm', BASE_DFM);
  Guarda(D + '\UBase.pas', BasePAS);
  var Campos := IfThen(ConLabel, '    Label9: TLabel;'#13#10, '') + IfThen(ConBoton, '    Button7: TButton;'#13#10, '') +
    IfThen(ConBoton8, '    Button8: TButton;'#13#10, '');
  Guarda(D + '\UHija.pas', Format('unit UHija;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'%s, ' +
      'UBase;'#13#10#13#10'type'#13#10'  TFormHija = class(TFormBase)'#13#10'%s  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10, [LA_USES, Campos]));
  Result := Guarda(D + '\UHija.dfm', Format('inherited FormHija: TFormHija'#13#10'  Caption = ' +
      '''Hija'''#13#10'%s%s%s%send'#13#10, [Cuerpo, IfThen(ConLabel, CON_LABEL, ''), IfThen(ConBoton, CON_BOTON, ''),
    IfThen(ConBoton8, CON_BOTON8, '')]));
end;

{ Una form (no heredada) con el frame Marco1 en linea y SIN bloques de sus hijos, como la escribe el IDE si nadie los toca: el form. }
function THeredadoSinBloque1230.CasoMarco(const Nombre: string): string;
begin
  var D := Jaula + '\' + Nombre;
  Guarda(D + '\UMarco.dfm', MARCO_DFM);
  Guarda(D + '\UMarco.pas', MarcoPAS);
  Guarda(D + '\UFormF.pas', Format('unit UFormF;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'%s, ' +
      'UMarco;'#13#10#13#10'type'#13#10'  TFormF = class(TForm)'#13#10'    Label1: TLabel;'#13#10'    Marco1: ' +
      'TMarco;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10, [LA_USES]));
  Result := Guarda(D + '\UFormF.dfm', 'object FormF: TFormF'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ' +
      '''F'''#13#10'  ClientHeight = 300'#13#10'  ClientWidth = 300'#13#10'  object Label1: TLabel'#13#10'    Left = ' +
      '8'#13#10'    Top = 8'#13#10'    Width = 30'#13#10'    Height = 15'#13#10'    Caption = ''L'''#13#10'  ' +
      'end'#13#10'  inline Marco1: TMarco'#13#10'    Left = 8'#13#10'    Top = 40'#13#10'    Width = 200'#13#10'    ' +
      'Height = 120'#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10);
end;

function THeredadoSinBloque1230.LasLineas(const P: string): TArray<string>;
begin
  Result := Crudo(P).Split([#13#10]);
end;

{ hijo es un bloque de primer nivel DENTRO del bloque padre (por sangria). }
function THeredadoSinBloque1230.Dentro(const Ls: TArray<string>; const Padre: string; const Hijo: string): Boolean;
var
  I: Integer;
begin
  try
    I := IndiceDe(Ls, function(const L: string): Boolean
begin
  Result := (L.Trim = Padre);
end);
  except
    Exit(False);
  end;
  var Ind := Length(Ls[I]) - Length(Ls[I].TrimLeft);
  for var L in Copy(Ls, I + 1, MaxInt) do
  begin
    if (L.Trim = 'end') and (Length(L) - Length(L.TrimLeft) = Ind) then
      Exit(False);
    if L.Trim = Hijo then
      Exit((Length(L) - Length(L.TrimLeft) = Ind + 2));
  end;
  Result := False;
end;

function THeredadoSinBloque1230.Antes(const Ls: TArray<string>; const A: string; const B: string): Boolean;
begin
  var Sa := Cada(Ls, function(L: string): string
begin
  Result := L.Trim;
end);
  Result := MatchStr(A, Sa) and MatchStr(B, Sa) and (IndexStr(A, Sa) < IndexStr(B, Sa));
end;

function THeredadoSinBloque1230.Dsg(const A: array of const): string;
begin
  Result := Llama('delphi_designer', A, 300);
end;

{ Lo que guardo el IDE de los hijos, sin las StyleElements que pone al abrir una de un Delphi anterior. }
function THeredadoSinBloque1230.Bloques(Ancho: Integer): string;
begin
  Result := Format('  inherited PanelArriba: TPanel'#10'    Width = %d'#10'    inherited BotonDerecha: TButton'#10'     ' +
      ' Left = %d'#10'    end'#10'  end'#10'  inherited MemoCentro: TMemo'#10'    Width = %d'#10'  end'#10'  inherited ' +
      'BotonAbajo: TButton'#10'    Left = %d'#10'  end'#10'end'#10, [Ancho, Ancho - 100, Ancho, Ancho - 120]);
end;

procedure THeredadoSinBloque1230.Mide;
var
  T: string;
begin
  BasePAS := 'unit UBase;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10 + LA_USES +
    ';'#13#10#13#10'type'#13#10'  TFormBase = class(TForm)'#13#10'    Panel1: TPanel;'#13#10'    Button1: ' +
        'TButton;'#13#10'    Button2: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
        '*.dfm}'#13#10#13#10'end.'#13#10;
  MarcoPAS := 'unit UMarco;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10 + LA_USES +
    ';'#13#10#13#10'type'#13#10'  TMarco = class(TFrame)'#13#10'    PanelF: TPanel;'#13#10'    Dentro: TButton;'#13#10' ' +
        '   Fuera: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  Arranca([], 900);
  try
    // la tabla del disenador, generada antes de medir nada (DSGN-051)
    EsperaInfo(Srv, ['command', 'info', 'classname', 'TButton'], '');
    // H1
    var H := Caso('h1');
    var R := Dsg(['command', 'set', 'path', H, 'component', 'Button1', 'prop', 'Left', 'value', '20']);
    var Ls := LasLineas(H);
    Check('H1 set Button1 Left=20 sin bloque: inherited Panel1 > inherited Button1 > Left = 20 (DSGN-171)', not Fallo(R) and
      Es(R, SN_DESIGNER_BLOQUES_HEREDADOS_FMT) and Dentro(Ls, 'inherited Panel1: TPanel', 'inherited Button1: TButton') and
      Dentro(Ls, 'inherited Button1: TButton', 'Left = 20') and (Length(LosQue(Ls, function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('inherited Button');
end)) = 1), Dice([Copy(R, 1, 400), Junta(Ls)]));
    R := Dsg(['command', 'lint', 'path', H]);
    Check('H1 ...y el lector del IDE lo carga (lint CLEAN)', Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
    // H2
    R := Dsg(['command', 'set', 'path', H, 'component', 'Button2', 'prop', 'Top', 'value', '60']);
    Ls := LasLineas(H);
    Check('H2 ...y set Button2 despues: su bloque DETRAS del de Button1, en el mismo Panel1', not Fallo(R) and
      Dentro(Ls, 'inherited Panel1: TPanel', 'inherited Button2: TButton') and
      Antes(Ls, 'inherited Button1: TButton', 'inherited Button2: TButton') and
      (Length(LosQue(Ls, function(const L: string): Boolean
begin
  Result := (L.Trim = 'inherited Panel1: TPanel');
end)) = 1), Dice([Copy(R, 1, 300), Junta(Ls)]));
    // H3
    H := Caso('h3');
    Dsg(['command', 'set', 'path', H, 'component', 'Button2', 'prop', 'Top', 'value', '60']);
    R := Dsg(['command', 'set', 'path', H, 'component', 'Button1', 'prop', 'Left', 'value', '20']);
    Ls := LasLineas(H);
    Check('H3 set Button2 y luego Button1: el bloque de Button1 DELANTE del de Button2 (el orden del IDE)', not Fallo(R) and
      Antes(Ls, 'inherited Button1: TButton', 'inherited Button2: TButton'), Dice([Copy(R, 1, 300), Junta(Ls)]));
    // H4
    H := Caso('h4', '', True, True);
    R := Dsg(['command', 'set', 'path', H, 'component', 'Panel1', 'prop', 'Width', 'value', '220']);
    Ls := LasLineas(H);
    Check('H4 entre los propios, donde lo pone el IDE: DETRAS de object Label9 (los graficos antes que las ventanas) y ' +
        'DELANTE de object Button7 (lo heredado se crea antes)', not Fallo(R) and
      Antes(Ls, 'object Label9: TLabel', 'inherited Panel1: TPanel') and
      Antes(Ls, 'inherited Panel1: TPanel', 'object Button7: TButton') and
      Dentro(Ls, 'inherited Panel1: TPanel', 'Width = 220'), Dice([Copy(R, 1, 300), Junta(Ls)]));
    // H5
    H := Caso('h5');
    R := Dsg(['command', 'insert', 'path', H, 'classname', 'TButton', 'component', 'Button9', 'parent', 'Panel1']);
    Ls := LasLineas(H);
    Check('H5 insert TButton parent=Panel1 sin bloque: inherited Panel1 con el Button9 dentro (DSGN-171)', not Fallo(R) and
      Es(R, SN_DESIGNER_BLOQUES_HEREDADOS_FMT) and Dentro(Ls, 'inherited Panel1: TPanel', 'object Button9: TButton'),
      Dice([Copy(R, 1, 400), Junta(Ls)]));
    // H6, H7, H8
    H := Caso('h6');
    var A := Crudo(H);
    R := Dsg(['command', 'delete', 'path', H, 'component', 'Button1']);
    Check('H6 delete Button1 sin bloque: DSGN-084 (se borra en el ancestro), nada escrito', Rechazado(R) and
      Es(R, SR_DESIGNER_HEREDADO_FMT) and (Crudo(H) = A), Copy(R, 1, 300));
    R := Dsg(['command', 'set', 'path', H, 'component', 'Button1', 'prop', 'Name', 'value', 'Boton']);
    Check('H7 renombrar Button1 sin bloque: DSGN-084, nada escrito', Rechazado(R) and Es(R, SR_DESIGNER_HEREDADO_FMT) and
      (Crudo(H) = A), Copy(R, 1, 300));
    R := Dsg(['command', 'get', 'path', H, 'component', 'Button1']);
    Check('H8 get Button1 sin bloque: DSGN-172, con sus lineas como lo carga el IDE (Top = 8 del ancestro)', not Fallo(R) and
      Es(R, SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT) and R.Contains('TButton') and TRegEx.Match(R, 'Top = 8\b').Success and
      (Crudo(H) = A), Copy(R, 1, 400));
    // H9 control
    R := Dsg(['command', 'get', 'path', H, 'component', 'NoExiste']);
    var R2 := Dsg(['command', 'set', 'path', H, 'component', 'NoExiste', 'prop', 'Left', 'value', '1']);
    Check('H9 control: un nombre que no existe tampoco en el ancestro: DSGN-078 en get y en set',
      Es(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and Es(R2, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and (Crudo(H) = A),
      Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
    // H10
    H := Caso('h10', '', True);
    R := Dsg(['command', 'set', 'path', H, 'component', 'Label9', 'parent', 'Panel1']);
    Ls := LasLineas(H);
    Check('H10 set parent=Panel1 de un Label9 propio: inherited Panel1 y el Label9 dentro', not Fallo(R) and
      Dentro(Ls, 'inherited Panel1: TPanel', 'object Label9: TLabel'), Dice([Copy(R, 1, 400), Junta(Ls)]));
    // H11-H14: los de un frame en linea, sin bloque
    var M := CasoMarco('h11');
    R := Dsg(['command', 'set', 'path', M, 'component', 'Marco1.Dentro', 'prop', 'Left', 'value', '20']);
    Ls := LasLineas(M);
    Check('H11 set Marco1.Dentro Left=20 sin bloque: inline Marco1 > inherited PanelF > inherited Dentro > Left = 20 ' +
        '(DSGN-171, que nombra el frame)', not Fallo(R) and Es(R, SN_DESIGNER_BLOQUES_HEREDADOS_FMT) and
      R.Contains('frame Marco1') and Dentro(Ls, 'inline Marco1: TMarco', 'inherited PanelF: TPanel') and
      Dentro(Ls, 'inherited PanelF: TPanel', 'inherited Dentro: TButton') and
      Dentro(Ls, 'inherited Dentro: TButton', 'Left = 20'), Dice([Copy(R, 1, 400), Junta(Ls)]));
    R := Dsg(['command', 'lint', 'path', M]);
    Check('H11 ...y el lector del IDE lo carga (lint CLEAN)', Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
    M := CasoMarco('h12');
    A := Crudo(M);
    R := Dsg(['command', 'get', 'path', M, 'component', 'Marco1.Fuera']);
    Check('H12 get Marco1.Fuera sin bloque: DSGN-172 del frame, con sus lineas como lo carga el IDE (Top = 70)',
      not Fallo(R) and Es(R, SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT) and R.Contains('frame Marco1') and
      TRegEx.Match(R, 'Top = 70\b').Success and (Crudo(M) = A), Copy(R, 1, 400));
    R := Dsg(['command', 'delete', 'path', M, 'component', 'Marco1.Dentro']);
    Check('H13 delete Marco1.Dentro sin bloque: DSGN-083 (se borra en el frame), como con su bloque; nada escrito',
      Abre(R, SR_DESIGNER_DENTRO_DE_INLINE_FMT) and (Crudo(M) = A), Copy(R, 1, 300));
    R := Dsg(['command', 'insert', 'path', M, 'classname', 'TButton', 'component', 'Button9', 'parent', 'Marco1.PanelF']);
    Check('H14 insert parent=Marco1.PanelF sin bloque: DSGN-083, nada escrito', Abre(R, SR_DESIGNER_DENTRO_DE_INLINE_FMT) and
      (Crudo(M) = A), Copy(R, 1, 300));
    // H15-H17: before=/after= con un heredado sin bloque de referencia
    H := Caso('h15', '', True, True);
    A := Crudo(H);
    R := Dsg(['command', 'set', 'path', H, 'component', 'Button7', 'before', 'Panel1']);
    Check('H15 Button7 before=Panel1 (heredado sin bloque): DSGN-136 con el orden del IDE (lo heredado se crea antes), ' +
        'no DSGN-078; nada escrito', Abre(R, SR_DESIGNER_ORDEN_EL_IDE_FMT) and R.Contains('Label9, Panel1, Button7') and
      (Crudo(H) = A), Copy(R, 1, 400));
    R := Dsg(['command', 'set', 'path', H, 'component', 'Label9', 'before', 'Panel1']);
    Check('H16 Label9 before=Panel1: ya esta (los graficos antes que las ventanas), en la 1 de 2 del FICHERO ' +
        '(DSGN-141); nada escrito', Es(R, SN_DESIGNER_ORDEN_YA_ESTA_FMT) and R.Contains('position 1 of 2') and (Crudo(H) = A),
      Copy(R, 1, 300));
    H := Caso('h17', '', False, True, True);
    R := Dsg(['command', 'set', 'path', H, 'component', 'Button8', 'after', 'Panel1']);
    Ls := LasLineas(H);
    var J := TJson.De(R);
    Check('H17 Button8 after=Panel1: delante de Button7 (el primero de los propios va justo detras de lo heredado), SIN ' +
        'bloque de Panel1 (el IDE no escribe uno que no difiere), index 1 de 2 y su linea', not Fallo(R) and
      Antes(Ls, 'object Button8: TButton', 'object Button7: TButton') and not Alguno(Ls, function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('inherited Panel1');
end) and (J['index'].Num = 1) and (J['of'].Num = 2) and (0 < J['line'].Num(0)) and (J['line'].Num(0) <= Length(Ls)) and
  (Ls[J['line'].Num(0) - 1].Trim = 'object Button8: TButton'), Dice([Copy(R, 1, 400), Junta(Ls)]));
    R := Dsg(['command', 'lint', 'path', H]);
    Check('H17 ...y el lector del IDE lo carga (lint CLEAN)', Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
    // H18-H21: un proyecto nacido por las tools, como el que guardo el IDE
    var Dh := Jaula + '\ancho';
    R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ancho', 'dir', Dh]);
    var LaBase := Dh + '\UMain.dfm';
    R := Llama('delphi_designer', ['command', 'insert', 'path', LaBase, 'items',
      Lista([Obj(['classname', 'TPanel', 'component', 'PanelArriba', 'props', 'Align=alTop;Height=41']),
      Obj(['classname', 'TButton', 'component', 'BotonDerecha', 'parent', 'PanelArriba', 'props',
      'Left=520;Top=8;Anchors=[akTop, akRight]']), Obj(['classname', 'TMemo', 'component', 'MemoCentro', 'props',
      'Align=alClient']), Obj(['classname', 'TButton', 'component', 'BotonAbajo', 'props',
      'Left=500;Top=380;Anchors=[akRight, akBottom]'])])], 300);
    Check('fixture: la base con sus alineados y sus anclados', not Fallo(R) and TalCual(LaBase).Contains('ClientWidth = 620'),
      Copy(R, 1, 300));
    R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UHija', 'project', Dh + '\Ancho.dproj', 'ancestor', 'TFormMain']);
    var Hija := Dh + '\UHija.dfm';
    var Nacio := TalCual(Hija);
    Check('fixture: la hija, sin ningun bloque', not Fallo(R) and Nacio.Contains('inherited FormUHija') and
      not Nacio.Contains('PanelArriba'), Nacio);
    var LosHLeido1: TArray<string> := ['H18', 'H19'];
    var LosAncho1: TArray<Integer> := [900, 700];
    for var N1 := 0 to 1 do
    begin
      var HLeido := LosHLeido1[N1];
      var Ancho := LosAncho1[N1];
      R := Llama('delphi_designer', ['command', 'set', 'path', Hija, 'component', 'FormUHija', 'prop', 'ClientWidth', 'value',
        IntToStr(Ancho)], 200);
      T := TalCual(Hija).Replace(#13#10, #10);
      Check(Format('%s ClientWidth=%d de la hija: los bloques inherited que guarda el IDE (ROJO sin el arreglo)',
        [HLeido, Ancho]), not Fallo(R) and (T.Substring(T.IndexOf('  inherited ')) = Bloques(Ancho)), T);
    end;
    Check('H18 ...y la respuesta lo dice (othersWritten)', R.Contains('BotonDerecha: Left = 600'), Copy(R, 1, 500));
    R := Llama('delphi_designer', ['command', 'lint', 'path', Hija], 200);
    Check('H19 ...y el lector del IDE lo carga (lint CLEAN)', Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
    Escribe(Hija, Nacio);
    R := Llama('delphi_designer', ['command', 'insert', 'path', Hija, 'classname', 'TPanel', 'component', 'Nuevo', 'props',
      'Align=alTop;Height=30'], 200);
    T := TalCual(Hija).Replace(#13#10, #10);
    Check('H20 insert de un alTop en la hija: el alClient del ancestro, realineado, delante del nuevo', not Fallo(R) and T.Contains('''
        inherited MemoCentro: TMemo
          Top = 71
          Height = 349
        end
        object Nuevo: TPanel

      '''), T);
    Escribe(Hija, Nacio);
    R := Llama('delphi_designer', ['command', 'set', 'path', Hija, 'component', 'FormUHija', 'prop', 'Caption', 'value',
      'Otra'], 200);
    Check('H21 (guarda) set Caption de la hija: ningun bloque', not Fallo(R) and
      TalCual(Hija).Contains('Caption = ''Otra''') and (Veces('inherited', TalCual(Hija)) = 1), TalCual(Hija));
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('heredado_sin_bloque_1230', 'bateria de lo heredado sin bloque (A16-G1)', THeredadoSinBloque1230);

end.
