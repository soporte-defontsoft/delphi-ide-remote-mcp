unit Bat.Campo134;

{ 1.34, informes de campo del 15-dic-2026 (un agente con un proyecto FMX grande):

    C5 delphi_designer set de UNA propiedad de un item de una coleccion por su clave (Columns[5].Header.Text, la
       que el servidor ya escribe en loadWritten): DSGN-105 la negaba, y el agente cambiaba siete rotulos con
       delphi_edit o mandando la coleccion entera (11 columnas) para una tilde.
       E1 Panels[1].Width: escrita en SU item, el otro intacto; previous = el de antes
       E2 Panels[0].Text sin comillas y con acento: una cadena sigue siendo cadena, escrita como el IDE (#N)
       E3 la clave sin mayusculas (panels[0].text) es la misma
       E4 un item que no hay (Panels[5]) y E5 una propiedad que el item no escribe: DSGN-251, nada escrito
       E6 una clave mal formada (Panels[x].Width): DSGN-105
       E7 un bloque como valor: DSGN-252
       E8 un valor que su clase no lee (Width = abc): lo niega el CARGADOR del IDE, nada escrito
       E9 dos de una vez con props
       E10 el form pasa el lint (el parser del IDE)
    C6 check-binding daba clean=true y DSGN-034 ("a published field per object") con un componente sin campo
       cuya clase tenia otro campo (TReader lo crea: carga, pero el codigo no lo nombra, E2003)
       K1 Label2 (otro TLabel con campo) en componentsLoadedWithoutField; Memo1 (ningun TMemo) sigue en
          componentsWithoutField y clean=false
       K2 sin Memo1: clean=true, la nota DSGN-250 (no DSGN-034) y Label2 en su lista
       K3 con el campo de Label2: DSGN-034 y la lista vacia
       E11/E12 (revisores) un item ya roto: un valor bueno en otro entra; un segundo malo igual se niega
       I1-I7 (revisores) una propiedad con punto (Columns[0].Title.Caption), un item de un item, una coleccion
          dentro de un item (DSGN-252), un evento (su juez: un metodo que no hay se niega), un literal en un
          Variant, la clave de un item en la RAIZ (su linea no se quitaba como "no guardada")
    M  FILE-051 decia "copiado sin su .fmx" con el .fmx ya en el destino
       M1 copiado el .dfm y luego el .pas: sin FILE-051
       M2 el .pas solo a otra carpeta: FILE-051 (el control)
       M3 en el destino un .dfm DISTINTO: FILE-051
       M4 al MOVER, con el mismo .dfm en el destino: FILE-051 (el del origen se queda huerfano)
    Rondas de Haiku del 15-dic: lo que el servidor hace por su cuenta, dicho
       I5c el nil de un evento de un item: removed, y sin una linea que no hay (decia line 0)
       N1 renombrar un componente cuyo Caption era su nombre: le sigue, como el SetName del IDE, y la
          respuesta lo dice con su linea (textFollowed; lo cambiaba sin decirlo)
       N2 con un Caption que no es su nombre: ni lo toca ni lo dice (el control)
    O  informe de campo del 15-dic: set props=Align=None;Position.X=296 de un TLayout alineado a la izquierda daba
       la X notStored. Lo puesto iba al juez en el orden de las LINEAS (una nueva va detras de la cabecera, delante
       del Align) y la X llegaba con el control aun alineado; medido en el ayudante: en el orden pedido se escribe
       O1 Align=None;Position.X=296: la X escrita. ROJO contra la 1.34 sin el arreglo
       O2 Position.X=296;Align=None (el orden del Inspector al reves): notStored, como lo deja la clase
       O3 el form pasa el parser del IDE; O4 VCL, Align=alNone;Left=96: Left = 96 (el control: verde tambien antes)

  De tests\python\test_campo_134.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  VISTA_PAS_TXT = '''
    unit UVista;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

    type
      TFormVista = class(TForm)
        Label1: TLabel;
    %s  end;

    var
      FormVista: TFormVista;

    implementation

    {$R *.dfm}

    end.

    ''';
  MEMO = '''
      object Memo1: TMemo
        Left = 8
        Top = 60
        Width = 100
        Height = 40
      end

    ''';
  VISTA_TXT = '''
    object FormVista: TFormVista
      Left = 0
      Top = 0
      Caption = 'FormVista'
      ClientHeight = 200
      ClientWidth = 300
      object Label1: TLabel
        Left = 8
        Top = 8
        Width = 40
        Height = 15
        Caption = 'Uno'
      end
      object Label2: TLabel
        Left = 8
        Top = 30
        Width = 40
        Height = 15
        Caption = 'Dos'
      end
    %send

    ''';

type
  TCampo134 = class(TPrueba)
  strict private
    function Guarda(const Nombre: string; const ElTexto: string): string;
    function Par(const Unidad: string; const Clase: string; const Usos: string; const Campos: string; const Dfm: TArray<string>; const Metodos: string = ''): string;
    function ItemsDePanels(const ElTexto: string): TArray<string>;
    function Dsg(const Args: array of const): string;
    function Bloque(const ElTexto: string; const Nombre: string): TArray<string>;
    function Puesta(const R: string; const Prop: string): TJson;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCampo134.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TCampo134.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var P := Jaula + '\' + Nombre;
  CreaCarpeta(ExtractFileDir(P));
  EscribeDos(P, ElTexto);
  Result := P;
end;

{ Un form (o un data/web module) con su unidad: la clase, sus campos y sus metodos publicados. }
function TCampo134.Par(const Unidad: string; const Clase: string; const Usos: string; const Campos: string; const Dfm: TArray<string>; const Metodos: string = ''): string;
begin
  var Decl: string;
  if Metodos <> '' then
    Decl := string.Join('', Cada(Palabras(Metodos), function(M: string): string
begin
  Result := Format('    procedure %s(Sender: TObject);'#10, [M]);
end))
  else
    Decl := '';
  var Cuerpo := string.Join('', Cada(Palabras(Metodos), function(M: string): string
begin
  Result := Format('procedure %s.%s(Sender: TObject);'#10'begin'#10'end;'#10#10, [Clase, M]);
end));
  Guarda(Unidad + '.pas', Format('unit %s;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  %s'#10'%s%s  ' +
      'end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'%send.'#10,
    [Unidad, Usos, Clase + ' = class(' + Dfm[1] + ')', Campos, Decl, Cuerpo]));
  Result := Guarda(Unidad + '.dfm', Dfm[0]);
end;

{ Las lineas de cada item de Panels, por orden. }
function TCampo134.ItemsDePanels(const ElTexto: string): TArray<string>;
begin
  var LasLineas := ElTexto.Split([#13#10]);
  var Ini := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := (L.Trim = 'Panels = <');
end);
  var Items: TArray<string> := nil;
  var Actual: string := ''; // sus lineas, cada una entre saltos
  for var L in Copy(LasLineas, Ini + 1, MaxInt) do
  begin
    var S := L.Trim;
    if S = 'item' then
      Actual := #10
    else if MatchStr(S, ['end', 'end>']) then
    begin
      Items := Items + [Actual];
      if S = 'end>' then
        Break;
    end
    else if Actual <> '' then
      Actual := Actual + S + #10;
  end;
  Result := Items;
end;

function TCampo134.Dsg(const Args: array of const): string;
begin
  Result := Llama('delphi_designer', Args);
end;

{ Las lineas del bloque de un componente, sin las de sus hijos (no tienen). }
function TCampo134.Bloque(const ElTexto: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := ElTexto.Split([#13#10]);
  var Ini := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith(Format('object %s:', [Nombre]));
end);
  var Fin := Ini + 1;
  while LasLineas[Fin].Trim <> 'end' do
    Inc(Fin);
  Result := Cada(Tajada(LasLineas, Ini + 1, Fin), function(L: string): string
begin
  Result := L.Trim;
end);
end;

function TCampo134.Puesta(const R: string; const Prop: string): TJson;
begin
  Result := Primero(TJson.De(R)['props'].Lista, function(const P: TJson): Boolean
begin
  Result := (P['prop'].Txt = Prop);
end);
end;

procedure TCampo134.Mide;
begin
  var BarraPAS := Guarda('UBarra.pas', '''
    unit UBarra;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls;

    type
      TFormBarra = class(TForm)
        StatusBar1: TStatusBar;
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
        Top = 181
        Width = 300
        Height = 19
      end
    end

    ''');
  var VistaPAS := Guarda('UVista.pas', Format(VISTA_PAS_TXT, ['']));
  var Vista := Guarda('UVista.dfm', Format(VISTA_TXT, [MEMO]));
  var Grid := Par('UGrid', 'TFormGrid', 'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.Grids, Vcl.DBGrids', '    Grid: TDBGrid;'#10, ['''
    object FormGrid: TFormGrid
      Left = 0
      Top = 0
      Caption = 'FormGrid'
      ClientHeight = 200
      ClientWidth = 300
      object Grid: TDBGrid
        Left = 0
        Top = 0
        Width = 300
        Height = 200
        TabOrder = 0
        Columns = <
          item
            Expanded = False
            FieldName = 'A'
            Title.Caption = 'Uno'
            Visible = True
          end>
      end
    end

    ''', 'TForm']);
  var Cats := Par('UCats', 'TFormCats', 'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.CategoryButtons', '    Cats: TCategoryButtons;'#10, ['''
    object FormCats: TFormCats
      Left = 0
      Top = 0
      Caption = 'FormCats'
      ClientHeight = 200
      ClientWidth = 300
      object Cats: TCategoryButtons
        Left = 0
        Top = 0
        Width = 200
        Height = 150
        Categories = <
          item
            Caption = 'Cat'
            Color = 16771818
            Collapsed = False
            Items = <
              item
                Caption = 'A'
              end>
          end>
        TabOrder = 0
      end
    end

    ''', 'TForm']);
  var Grupo := Par('UGrupo', 'TFormGrupo', 'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ButtonGroup', '    Grupo: TButtonGroup;'#10, ['''
    object FormGrupo: TFormGrupo
      Left = 0
      Top = 0
      Caption = 'FormGrupo'
      ClientHeight = 200
      ClientWidth = 300
      object Grupo: TButtonGroup
        Left = 0
        Top = 0
        Width = 200
        Height = 150
        Items = <
          item
            Caption = 'A'
            OnClick = UnoClick
          end>
        TabOrder = 0
      end
    end

    ''', 'TForm'], 'UnoClick DosClick');
  var Datos := Par('UDatos', 'TFormDatos', 'System.Classes, Vcl.Controls, Vcl.Forms, Data.DB, Datasnap.DBClient', '    CDS: TClientDataSet;'#10, ['''
    object FormDatos: TFormDatos
      Left = 0
      Top = 0
      Caption = 'FormDatos'
      ClientHeight = 200
      ClientWidth = 300
      object CDS: TClientDataSet
        Aggregates = <>
        Params = <
          item
            DataType = ftInteger
            Name = 'P'
            ParamType = ptInput
            Value = 5
          end>
        Left = 40
        Top = 40
      end
    end

    ''', 'TForm']);
  var WEB := Par('UWeb', 'TWebModule1', 'System.SysUtils, System.Classes, Web.HTTPApp', '', ['''
    object WebModule1: TWebModule1
      Actions = <
        item
          Name = 'A0'
          PathInfo = '/b'
        end
        item
          Name = 'A1'
          PathInfo = '/a'
        end>
      Height = 230
      Width = 415
    end

    ''', 'TWebModule']);
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var Rt := EsperaTabla(Srv, Fw);
    Exige(TablaLista(Rt), Dice([Fw, Copy(Rt, 1, 300)]));
  end;
  // el fixture, por el escritor del IDE: la coleccion entera
  var R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels', 'value',
    '< item Text = ''Uno'' Width = 80 end item Text = ''Dos'' Width = 80 end >']);
  Exige(not Fallo(R), Copy(R, 1, 400));
  // C5
  var Antes := ItemsDePanels(TalCual(Barra));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[1].Width', 'value', '120']);
  var Despues := ItemsDePanels(TalCual(Barra));
  var J := TJson.De(R);
  Check('E1 Panels[1].Width: escrita en su item, el otro intacto, previous el de antes', not Fallo(R) and
    (Despues[0] = Antes[0]) and Despues[1].Contains(#10 + 'Width = 120' + #10) and not Despues[1].Contains(#10 + 'Width = 80' + #10) and
    (J['previous'].Txt = '80'), Dice([Copy(R, 1, 400), Junta(Antes), Junta(Despues)]));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[0].Text', 'value', 'Teléfono']);
  Despues := ItemsDePanels(TalCual(Barra));
  Check('E2 Panels[0].Text sin comillas y con acento: una cadena, escrita como el IDE (#233)', not Fallo(R) and
    Despues[0].Contains(#10 + 'Text = ''Tel''#233''fono''' + #10) and TJson.De(R)['quoted'].Si, Dice([Copy(R, 1, 400), Junta(Despues)]));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'panels[0].text', 'value', '''Uno''']);
  Check('E3 la clave sin mayusculas es la misma', not Fallo(R) and
    (ItemsDePanels(TalCual(Barra))[0]).Contains(#10 + 'Text = ''Uno''' + #10), Copy(R, 1, 400));
  var Foto := TalCual(Barra);
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[5].Width', 'value', '10']);
  Check('E4 un item que no hay: DSGN-251, nada escrito', Rechazado(R) and Abre(R, SR_DESIGNER_SET_ITEM_NO_ESCRITA_FMT) and
    (TalCual(Barra) = Foto), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[0].Alignment', 'value', 'taCenter']);
  Check('E5 una propiedad que el item no escribe: DSGN-251, nada escrito', Rechazado(R) and
    Abre(R, SR_DESIGNER_SET_ITEM_NO_ESCRITA_FMT) and (TalCual(Barra) = Foto), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[x].Width', 'value', '10']);
  Check('E6 una clave mal formada: DSGN-105', Abre(R, SR_DESIGNER_SET_PROP_FMT) and (TalCual(Barra) = Foto), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[1].Width', 'value', '(''a'' ''b'')']);
  Check('E7 un bloque como valor: DSGN-252', Abre(R, SR_DESIGNER_SET_ITEM_BLOQUE_FMT) and (TalCual(Barra) = Foto),
    Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[1].Width', 'value', 'abc']);
  // (el lector del IDE SALTA lo que no lee, como su Ignore, y el form carga: lo nuevo que salta lo niega DSGN-253; se
  // escribia, medido en la primera pasada de esta bateria) ('TStatusPanel.Width', lo que dijo el lector: 'Width' sale tambien
  // en el eco de la clave)
  Check('E8 un valor que su clase no lee: lo niega el cargador del IDE (DSGN-253), nada escrito',
    Abre(R, SR_DESIGNER_SET_ITEM_NO_CARGA_FMT) and R.Contains('TStatusPanel.Width') and (TalCual(Barra) = Foto),
    Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'props', 'Panels[0].Width=90;Panels[1].Width=95']);
  Despues := ItemsDePanels(TalCual(Barra));
  Check('E9 dos de una vez con props', not Fallo(R) and Despues[0].Contains(#10 + 'Width = 90' + #10) and
    Despues[1].Contains(#10 + 'Width = 95' + #10), Dice([Copy(R, 1, 400), Junta(Despues)]));
  R := Dsg(['command', 'lint', 'path', Barra]);
  Check('E10 el form pasa el parser del IDE (lint sin DSGN-123)', not Fallo(R) and not Es(R, SN_DSGN_PARSER_FMT),
    Copy(R, 1, 400));
  // E11/E12 (B1 de los revisores): un item ya roto a mano (Width = abc en el primero): un set bueno en el otro entra, y un
  // segundo valor malo de la misma clase es NUEVO (se cuentan) (leido ANTES de abrir para escribir: open(...,'wb') vacia el
  // fichero antes de evaluar su argumento)
  var Roto := TalCual(Barra).Replace('Width = 90', 'Width = abc');
  EscribeCrudo(Barra, Roto);
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[1].Width', 'value', '130']);
  Check('E11 con un item ya roto, un valor bueno en otro entra', not Fallo(R) and
    (ItemsDePanels(TalCual(Barra))[1]).Contains(#10 + 'Width = 130' + #10), Copy(R, 1, 400));
  Foto := TalCual(Barra);
  // (el MISMO valor malo que el del otro item: un salto identico, que como conjunto ya estaba)
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'StatusBar1', 'prop', 'Panels[1].Width', 'value', 'abc']);
  Check('E12 ...y un segundo valor malo de la misma clase se niega (DSGN-253): se cuentan, no basta con que ya saltara',
    Abre(R, SR_DESIGNER_SET_ITEM_NO_CARGA_FMT) and (TalCual(Barra) = Foto), Copy(R, 1, 400));
  var Sano := TalCual(Barra).Replace('Width = abc', 'Width = 90');
  EscribeCrudo(Barra, Sano);
  // C5: una propiedad con punto, colecciones anidadas, un evento, un Variant, la raiz
  R := Dsg(['command', 'set', 'path', Grid, 'component', 'Grid', 'prop', 'Columns[0].Title.Caption', 'value', 'Dos']);
  Check('I1 una propiedad con punto dentro de un item (Columns[0].Title.Caption)', not Fallo(R) and
    TalCual(Grid).Contains('Title.Caption = ''Dos''') and not TalCual(Grid).Contains('''Uno'''), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Cats, 'component', 'Cats', 'prop', 'Categories[0].Items[0].Caption', 'value', 'B']);
  Check('I2 un item de una coleccion de un item (Categories[0].Items[0].Caption)', not Fallo(R) and
    TalCual(Cats).Contains('Caption = ''B''') and not TalCual(Cats).Contains('Caption = ''A'''), Copy(R, 1, 400));
  Foto := TalCual(Cats);
  R := Dsg(['command', 'set', 'path', Cats, 'component', 'Cats', 'prop', 'Categories[0].Items', 'value', 'x']);
  Check('I3 una coleccion dentro de un item: DSGN-252 (decia DSGN-251, "no tiene linea")',
    Abre(R, SR_DESIGNER_SET_ITEM_BLOQUE_FMT) and (TalCual(Cats) = Foto), Copy(R, 1, 400));
  Foto := TalCual(Grupo);
  R := Dsg(['command', 'set', 'path', Grupo, 'component', 'Grupo', 'prop', 'Items[0].OnClick', 'value', 'NoExiste']);
  Check('I4 un evento de un item con un metodo que no hay: lo niega el juez del set de un evento, nada escrito',
    Abre(R, SR_DESIGNER_SET_EVENTO_FMT) and (TalCual(Grupo) = Foto), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Grupo, 'component', 'Grupo', 'prop', 'Items[0].OnClick', 'value', 'DosClick']);
  Check('I5 ...y con uno publicado de la clase, entra', not Fallo(R) and TalCual(Grupo).Contains('OnClick = DosClick'),
    Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Grupo, 'component', 'Grupo', 'prop', 'Items[0].OnClick', 'value', 'nil']);
  Check('I5b ...y nil quita el enlace, como en un componente (DSGN-088 lo promete; se negaba: nil is not declared)',
    not Fallo(R) and not TalCual(Grupo).Contains('OnClick') and TalCual(Grupo).Contains('Caption = ''A'''), Copy(R, 1, 400));
  Check('I5c ...y su respuesta no da una linea que no hay (decia line 0: Haiku, 15-dic)', TJson.De(R)['removed'].Si and
    not TJson.De(R).Trae('line'), Copy(R, 1, 400));
  // un literal con una ruta que el agente ve virtual (srvc:\...): la excepcion declarada de [Contenido] la pasa a la ruta
  // real, y el escritor del IDE no puede (con un acento a secas el escritor del IDE tapaba el crudo: esta pasaba contra la
  // 1.34 sin el arreglo)
  var Ruta := Jaula + '\datos.db';
  R := Dsg(['command', 'set', 'path', Datos, 'component', 'CDS', 'prop', 'Params[0].Value', 'value',
    Format('''%s''', [Virtual(Ruta)])]);
  // (una cadena de mas de 64 va en trozos como la escribe el IDE: se mira su principio)
  Check('I6 un literal en un item cuyo valor no era una cadena (un Variant): escrito como el IDE, con la ruta real',
    not Fallo(R) and TalCual(Datos).Contains('''' + Copy(Ruta, 1, 20)) and
    not TalCual(Datos).Contains(Copy(Virtual(Ruta), 1, 10)), Dice([Copy(R, 1, 400), Cola(TalCual(Datos), 300)]));
  R := Dsg(['command', 'set', 'path', WEB, 'component', 'WebModule1', 'prop', 'Actions[1].PathInfo', 'value', '''/b''']);
  // (no se reproduce aqui contra la 1.34 sin el arreglo: el juez de la raiz no llegaba a comparar. Su rojo llego en la 1.38:
  // contra c21d17a7, que trajo el tamano de un form por la raiz, la linea desaparecia)
  Check('I7 la clave de un item en la RAIZ, con el mismo valor que otro item: su linea se queda', not Fallo(R) and
    (Veces('PathInfo = ''/b''', TalCual(WEB)) = 2), Copy(R, 1, 400));
  // C6
  R := Dsg(['command', 'check-binding', 'path', Vista]);
  J := TJson.De(R);
  var Cargan := string.Join(' ', J['componentsLoadedWithoutField'].Textos);
  var Faltan := string.Join(' ', J['componentsWithoutField'].Textos);
  Check('K1 Label2 (otro TLabel con campo) carga sin campo y se lista aparte; Memo1 sigue sin campo, clean=false',
    Cargan.Contains('Label2') and not Cargan.Contains('Memo1') and Faltan.Contains('Memo1') and
    not Faltan.Contains('Label2') and J['clean'].No, Copy(R, 1, 700));
  EscribeDos(Vista, Format(VISTA_TXT, ['']));
  R := Dsg(['command', 'check-binding', 'path', Vista]);
  J := TJson.De(R);
  Check('K2 sin Memo1: clean=true, nota DSGN-250 (no "a published field per object") y Label2 en su lista', J['clean'].Si and
    J['note'].Txt.StartsWith('[DSGN-250]') and string.Join(' ', J['componentsLoadedWithoutField'].Textos).Contains('Label2'),
    Copy(R, 1, 700));
  EscribeDos(VistaPAS, Format(VISTA_PAS_TXT, ['    Label2: TLabel;'#10]));
  R := Dsg(['command', 'check-binding', 'path', Vista]);
  J := TJson.De(R);
  Check('K3 con su campo: DSGN-034 y la lista vacia', J['clean'].Si and J['note'].Txt.StartsWith('[DSGN-034]') and
    J['componentsLoadedWithoutField'].Vacia, Copy(R, 1, 700));
  // N (Haiku, 15-dic): el texto que sigue al nombre, dicho
  R := Dsg(['command', 'insert', 'path', Barra, 'classname', 'TButton', 'component', 'Boton1']);
  Exige(not Fallo(R), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'Boton1', 'prop', 'Name', 'value', 'Botón1']);
  var Seguido := IfThen(TJson.De(R)['textFollowed'].Algo, TJson.De(R)['textFollowed'].Txt, '');
  var Num := (Seguido.Substring(Seguido.LastIndexOf(':') + 1)).TrimRight([')']);
  var LasLineas := TalCual(Barra).Split([#13#10]);
  Check('N1 renombrar un componente cuyo Caption era su nombre: le sigue (el SetName del IDE) y la respuesta lo dice ' +
      'con su linea (textFollowed; lo cambiaba sin decirlo)', not Fallo(R) and Seguido.StartsWith('Caption (UBarra.dfm:') and
    SonDigitos(Num) and (LasLineas[StrToInt(Num) - 1].Trim = 'Caption = ''Bot''#243''n1'''), Dice([Copy(R, 1, 600), Seguido]));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'Botón1', 'prop', 'Caption', 'value', '''Otro texto''']);
  Exige(not Fallo(R), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'Botón1', 'prop', 'Name', 'value', 'Boton2']);
  Check('N2 ...y con un Caption que no es su nombre, ni lo toca ni lo dice (el control)', not Fallo(R) and
    not TJson.De(R).Trae('textFollowed') and TalCual(Barra).Contains('Caption = ''Otro texto'''), Copy(R, 1, 600));
  // O (informe de campo del 15-dic): lo puesto, al juez en el orden pedido
  Guarda('UFicha.pas', '''
    unit UFicha;

    interface

    uses
      System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts;

    type
      TFormFicha = class(TForm)
        Cuerpo: TLayout;
        CmpTel: TLayout;
        CmpFax: TLayout;
      end;

    var
      FormFicha: TFormFicha;

    implementation

    {$R *.fmx}

    end.

    ''');
  var Lado := '''
          Align = Left
          Size.Width = 280.000000000000000000
          Size.Height = 480.000000000000000000
          Size.PlatformDefault = False

    ''';
  var Ficha := Guarda('UFicha.fmx', '''
    object FormFicha: TFormFicha
      Left = 0
      Top = 0
      Caption = 'FormFicha'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object Cuerpo: TLayout
        Align = Client
        Size.Width = 640.000000000000000000
        Size.Height = 480.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 0
        object CmpTel: TLayout

    ''' + Lado + '''
          TabOrder = 0
        end
        object CmpFax: TLayout

    ''' + Lado + '''
          TabOrder = 1
        end
      end
    end

    ''');
  R := Dsg(['command', 'set', 'path', Ficha, 'component', 'CmpTel', 'props', 'Align=None;Position.X=296']);
  Check('O1 Align=None;Position.X=296 en una llamada: la X se escribe (el juez la recibia ANTES que el Align, con el ' +
      'control aun alineado, y salia notStored; informe de campo del 15-dic)', not Fallo(R) and
    not Puesta(R, 'Position.X').Trae('notStored') and
    MatchStr('Position.X = 296.000000000000000000', Bloque(TalCual(Ficha), 'CmpTel')) and
    not Alguno(Bloque(TalCual(Ficha), 'CmpTel'), function(const L: string): Boolean
begin
  Result := L.StartsWith('Align =');
end), Copy(R, 1, 700));
  R := Dsg(['command', 'set', 'path', Ficha, 'component', 'CmpFax', 'props', 'Position.X=296;Align=None']);
  Check('O2 ...y en el otro orden, el del Inspector: la X con el control alineado vuelve a su sitio, y la respuesta lo ' +
      'dice (notStored); el orden es el pedido, no el de las lineas del fichero', not Fallo(R) and
    Puesta(R, 'Position.X').Trae('notStored') and
    not Alguno(Bloque(TalCual(Ficha), 'CmpFax'), function(const L: string): Boolean
begin
  Result := L.StartsWith('Position.X =');
end), Copy(R, 1, 700));
  R := Dsg(['command', 'lint', 'path', Ficha]);
  Check('O3 ...y el form pasa el parser del IDE (lint sin DSGN-123)', not Fallo(R) and not Es(R, SN_DSGN_PARSER_FMT),
    Copy(R, 1, 400));
  // VCL, por el mismo camino (Left va en el fichero DELANTE de Align): el control. Verde tambien contra el build de antes,
  // medido: en VCL el orden no cambiaba lo escrito
  R := Dsg(['command', 'insert', 'path', Barra, 'classname', 'TPanel', 'component', 'PanelIzq', 'props', 'Align=alLeft']);
  Exige(not Fallo(R), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Barra, 'component', 'PanelIzq', 'props', 'Align=alNone;Left=96']);
  Check('O4 VCL: Align=alNone;Left=96 en una llamada deja Left = 96 (el control: el mismo camino en VCL)', not Fallo(R) and
    MatchStr('Left = 96', Bloque(TalCual(Barra), 'PanelIzq')),
    Dice([Copy(R, 1, 700), Junta(Bloque(TalCual(Barra), 'PanelIzq'))]));
  // M: FILE-051
  var Sub := Jaula + '\copia1';
  Llama('delphi_move', ['path', Barra, 'dest', Sub + '\UBarra.dfm', 'copy', True]);
  R := Llama('delphi_move', ['path', BarraPAS, 'dest', Sub + '\UBarra.pas', 'copy', True]);
  Check('M1 el .dfm ya copiado y luego el .pas: sin FILE-051', not Fallo(R) and not Es(R, SN_FILE_PAR_PARTIDO_FMT),
    Copy(R, 1, 500));
  R := Llama('delphi_move', ['path', BarraPAS, 'dest', Jaula + '\copia2\UBarra.pas', 'copy', True]);
  Check('M2 el .pas solo: FILE-051 (el control)', not Fallo(R) and Es(R, SN_FILE_PAR_PARTIDO_FMT), Copy(R, 1, 500));
  Guarda('copia3\UBarra.dfm', '''
    object FormBarra: TFormBarra
      Caption = 'Otro'
    end

    ''');
  R := Llama('delphi_move', ['path', BarraPAS, 'dest', Jaula + '\copia3\UBarra.pas', 'copy', True]);
  Check('M3 en el destino un .dfm DISTINTO: FILE-051', not Fallo(R) and Es(R, SN_FILE_PAR_PARTIDO_FMT), Copy(R, 1, 500));
  // M4: al MOVER, el .dfm del origen se queda huerfano aunque en el destino haya uno igual: se avisa
  var Sub4 := Jaula + '\copia4';
  Llama('delphi_move', ['path', Barra, 'dest', Sub4 + '\UBarra.dfm', 'copy', True]);
  R := Llama('delphi_move', ['path', BarraPAS, 'dest', Sub4 + '\UBarra.pas']);
  Check('M4 al mover, con el mismo .dfm en el destino, el del origen se queda: FILE-051', not Fallo(R) and
    Es(R, SN_FILE_PAR_PARTIDO_FMT), Copy(R, 1, 500));
end;

initialization
  Apunta('campo_134', 'informes de campo de la 1.34 (C5, C6, FILE-051)', TCampo134);

end.
