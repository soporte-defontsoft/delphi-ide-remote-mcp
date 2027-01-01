unit Bat.DesignerEdit;

{ delphi_designer insert / set / delete (1.17.0, Lsp.DesignerEdit): editar
  un form y su unidad como el IDE, solo lo basico (David, 4 y 7-oct-2026). El
  criterio de lo basico es que el componente SE VEA: cada paso se comprueba con
  el proyecto recien creado COMPILANDO, check-binding y lint limpios, y preview
  de ORACULO (donde lo dibuja el renderizador, y por pixel). Lo que se mide
  sobre textos (el analizador de impacto, los planes) esta en LspTests.DesignerEdit.

    V1  insert en VCL: el bloque minimo (10,10, Caption, TabOrder), el campo
        published, Vcl.StdCtrls en el uses; build, binding, lint, y preview lo
        pinta en 10,10 con el tamano de su constructor y su texto
    V2  insert de un contenedor y de un control dentro (parent=)
    V3  set de una propiedad que se ve: el panel amarillo, por pixel
    V4  set juzgado ANTES de escribir: propiedad que no existe (y la parecida),
        enumerado que no existe, entero que no lo es, cadena sin comillas (las
        pone, con su acento como el IDE), evento, componente que no esta,
        referencia que no esta, parent con prop, value que falta
    V4b el valor por lo que acepta su tipo, leido del fuente (base B, constantes
        I): una cadena en un TColor, una constante mal escrita (con la parecida),
        un decimal en un TCursor; crHandPoint si
    V5  set parent=: mueve el bloque, TabOrder el siguiente, avisa si cae fuera
        del padre (layout), preview lo pinta en su sitio nuevo; ciclo, padre que
        no es contenedor, clase no visual, clase que no existe
    V6  delete: NIEGA con un manejador con cuerpo (y no escribe nada); con el
        manejador vacio, lo quita con el campo; un contenedor con su hijo y la
        referencia de otro componente a el
    V7  set Name: el form, su Caption que era su nombre, el campo; nombre ocupado
        y nombre que no vale
    V7b insert con nombre (component=): las reglas del renombrado (ocupado sin
        mirar mayusculas, la clase del form, reservada; con comillas vale) y su
        Caption nace con ese nombre; build, binding, lint y preview
    V8  todo o nada: la unidad de solo lectura y el form vuelve a como estaba
    V9  el DataSource de un TDBGrid: un componente de otra clase se niega con los
        que caben (DSGN-107); DataSource1 si; compila
    V10 un frame: su tamano y un control en su .dfm; metido en el form (inline)
        su tamano lo juzga TFrame (su clase es del proyecto); compila
    V10b delete: el campo con un comentario que sigue debajo niega (DSGN-108) y
        la declaracion de su manejador asi se queda (handlersKept); compila
    V10c set Name: su texto en trozos al crecer y leido entero al volver, y la
        referencia de debajo contada en el form que queda (Delta); compila
    V10d una ruta por una referencia (PopupMenu.AutoPopup con PopupMenu =
        PopupMenu1): set la niega (DSGN-119) y el lint la avisa; un
        subcomponente (EditLabel.Caption) entra; compila
    F1  insert en FMX: Position con 18 decimales, Text solo en las clases cuyo
        SetName lo pone, leido del fuente por el generador (TButton y TLabel si;
        TRectangle no; TEditButton no: el suyo lo vacia - el caso medido en 13.1),
        FMX.StdCtrls; un TLabel con nombre, su Text con el; build, binding, lint
        y preview
    F2  set de un color FMX que se ve, por pixel (una cadena no; xFF00FF00 si);
        una Single escrita como el IDE (0.7 -> 0.699999988079071000);
        set parent= en FMX; delete
    R1-R16 la revision de la 1.17.0 (escrituras que rompian el form diciendo OK):
        la cadena larga del IDE reescrita entera, #39, un Hint de 5000 en trozos;
        una llave en una cadena; Items = <> en un item y check-binding despues;
        literales como el IDE; valores que el cargador no lee; nil quita;
        TStrings (DSGN-109); csAcceptsControls (TPageControl/TButton no,
        TGroupBox si); los nombres de un frame en linea no son del form; un data
        module no recibe controles; la base de otra unidad de la carpeta; FMX
        Align = Client no es una referencia; TAlphaColor abierta (DSGN-110); el
        mapa de delphi_help; insert sin salida: no visual a mano, uses en ramas;
        una referencia de tipo interfaz (TFDBatchMove.Reader) renombrada y borrada
    X1  rechazos sin tabla: .dfm binario, sin unidad, frame inline, heredado, el
        form mismo; parametros; fuera de la jaula; credencial de solo lectura

  De tests\python\test_designer_edit.py. }

interface

implementation

uses
  Bat.Ide, Vcl.Graphics, System.SysUtils, Bat.Maquina, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TDesignerEdit = class(TPrueba)
  strict private
    NPNG: Integer;
    OUT_: string;
    Vdfm: string;
    function J(const T: string): TJson;
    function Guarda(const Ruta: string; const ElTexto: string): string;
    function Dsg(const Kw: array of const): string;
    procedure RectDe(out ASale1: TJson; out ASale2: string; const Path: string; const Comp: string);
    procedure CompilaYCuadra(const Etiqueta_: string; const Dproj: string; const Form: string);
    procedure LineaDeRef(out ASale1: Boolean; out ASale2: TArray<string>; const R: string; const Valor: string);
    procedure HijosDe(out ASale1: TJson; out ASale2: TArray<string>; const Path: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerEdit.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerEdit.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

{ El texto TAL CUAL (sus CRLF ya van en el: con newline='\r\n' un CRLF leido con mc.lee salia CR CR LF) y con el BOM si el fichero lo tenia. }
function TDesignerEdit.Guarda(const Ruta: string; const ElTexto: string): string;
begin
  EscribeCrudo(Ruta, IfThen(BytesDe(Ruta).StartsWith(#$EF#$BB#$BF), #$EF#$BB#$BF) + AUtf8(ElTexto));
  Result := Ruta;
end;

function TDesignerEdit.Dsg(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ (componentRect, png) de preview recortado a comp: donde lo DIBUJA el renderizador, el oraculo. }
procedure TDesignerEdit.RectDe(out ASale1: TJson; out ASale2: string; const Path: string; const Comp: string);
begin
  Inc(NPNG);
  var Png := OUT_ + '\' + Format('p%d.png', [NPNG]);
  var R := Dsg(['command', 'preview', 'path', Path, 'component', Comp, 'out', Png, 'inline', 'false']);
  ASale1 := J(R)['componentRect'];
  ASale2 := Png;
end;

procedure TDesignerEdit.CompilaYCuadra(const Etiqueta_: string; const Dproj: string; const Form: string);
begin
  var Err: string;
  var Ok := Construye(Srv, Dproj, Err);
  Check(Etiqueta_ + ' ...y el proyecto COMPILA', Ok, Err);
  var R := Dsg(['command', 'check-binding', 'path', Form]);
  Check(Etiqueta_ + ' ...check-binding limpio', J(R)['clean'].Si, Copy(R, 1, 400));
  R := Dsg(['command', 'lint', 'path', Form]);
  Check(Etiqueta_ + ' ...lint limpio, comparado con su .pas', Es(R, SN_DESIGNER_LINT_OK_FMT) and
    R.Contains(SF_DESIGNER_LINT_CON_PAS), Copy(R, 1, 400));
end;

procedure TDesignerEdit.LineaDeRef(out ASale1: Boolean; out ASale2: TArray<string>; const R: string; const Valor: string);
begin
  var Refs := J(R)['referencesRenamed'];
  var M: TMatch;
  if Length(Refs.Lista) = 1 then
    M := TRegEx.Match(Refs.Debe('[0]').Txt, '\A' + '.*:(\d+)$')
  else
    M := Default(TMatch);
  var LasLineas := TalCual(Vdfm).Split([#13#10]);
  ASale1 := M.Success and (LasLineas[StrToInt(M.Groups[1].Value) - 1].Trim = 'FocusControl = ' + Valor);
  ASale2 := [Refs.Txt, Valor];
end;

procedure TDesignerEdit.HijosDe(out ASale1: TJson; out ASale2: TArray<string>; const Path: string);
begin
  var T := J(Dsg(['command', 'tree', 'path', Path]))['root'];
  ASale1 := T['name'];
  ASale2 := T.TextosDe(['children', 'name']);
end;

procedure TDesignerEdit.Mide;
var
  R: string;
begin
  // se borra AUNQUE la bateria caiga a medias: sin esto una excepcion dejaba el arbol en %TEMP% (revision de la 1.17.0)
  var Fuera := Base + '\fuera';
  OUT_ := Jaula + '\out';
  for var D in [Jaula, Fuera, OUT_] do
    CreaCarpeta(D);
  Arranca([], 300, '', '', 'designer-edit');
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('T0 la tabla del disenador %s esta lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  // =================================================================== VCL
  var Vdir := Jaula + '\EdVcl';
  R := Llama('delphi_create', ['kind', 'project-vcl', 'dir', Vdir, 'name', 'EdVcl']);
  Check('V0 un proyecto VCL recien creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Vproj := Vdir + '\EdVcl.dproj';
  Vdfm := Ficheros(Vdir, '*.dfm')[0];
  var Vpas := Vdfm.Substring(0, Length(Vdfm) - 4) + '.pas';
  var Clase := PrimerGrupo(TalCual(Vdfm), '^object \w+: (\w+)');
  // V1
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton']);
  var JLeido := J(R);
  Check('V1 insert: Button1 en el form, con su bloque numerado, su campo y su unidad',
    (JLeido['inserted'].Txt = 'Button1') and (JLeido['class'].Txt = 'TButton') and
    (JLeido['parent'].Txt = PrimerGrupo(TalCual(Vdfm), '^object (\w+)')) and (JLeido['usesAdded'].Txt = 'Vcl.StdCtrls') and
    (JLeido['field'].Txt = 'Button1: TButton') and Alguno(JLeido['block'].Textos, function(const B: string): Boolean
begin
  Result := B.Contains('object Button1: TButton');
end) and Es(JLeido['note'].Txt, SN_DESIGNER_INSERT_FMT), Copy(R, 1, 700));
  var Dfm := TalCual(Vdfm);
  var Pas := TalCual(Vpas);
  // (1.22.1) como lo guarda el escritor del IDE: con el tamano de su constructor
  Check('V1 ...como lo guarda el IDE: 10,10, el tamano de su constructor, su nombre de Caption, TabOrder 0',
    TRegEx.Match(Dfm, '\r\n  object Button1: TButton\r\n    Left = 10\r\n    Top = 10\r\n    Width = 75\r\n    Height = ' +
        '25\r\n    Caption = ''Button1''\r\n    TabOrder = 0\r\n  end\r\nend').Success, Cola(Dfm, 300));
  Check('V1 ...el campo en la seccion published de la clase y Vcl.StdCtrls en el uses del interface',
    TRegEx.Match(Pas, '= class\(TForm\)\r\n    Button1: TButton;').Success and
    (Pas.Split(['implementation'])[0]).Contains('Vcl.StdCtrls'), Copy(Pas, 1, 700));
  CompilaYCuadra('V1', Vproj, Vdfm);
  var Rect: TJson;
  var Png: string;
  RectDe(Rect, Png, Vdfm, 'Button1');
  Check('V1 ...y preview lo DIBUJA donde dice: 10,10 con el tamano de su constructor (75x25)', Rect.Txt = '10,10,75,25',
    Rect.Txt);
  Check('V1 ...con su texto pintado (pixeles oscuros dentro del boton)', Length(PixelesOscuros(Png)) > 5, IntToStr(Length(PixelesOscuros(Png))));
  // V2
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TPanel']);
  Check('V2 insert de un contenedor: Panel1 con su Caption y el TabOrder siguiente (1)', (J(R)['inserted'].Txt = 'Panel1') and
    TRegEx.Match(TalCual(Vdfm), 'object Panel1: TPanel\r\n    Left = 10\r\n    Top = 10\r\n    Width = 185\r\n    ' +
        'Height = 41\r\n    Caption = ''Panel1''\r\n    TabOrder = 1\r\n').Success, Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TEdit', 'parent', 'Panel1']);
  JLeido := J(R);
  Check('V2 insert dentro de un padre: Edit1, Text con su nombre, TabOrder 0 dentro de Panel1',
    (JLeido['inserted'].Txt = 'Edit1') and (JLeido['parent'].Txt = 'Panel1') and
    TRegEx.Match(TalCual(Vdfm), '    object Edit1: TEdit\r\n      Left = 10\r\n      Top = 10\r\n      Width = \d+\r\n  ' +
        '    Height = \d+\r\n      TabOrder = 0\r\n      Text = ''Edit1''\r\n    end\r\n  end').Success, Copy(R, 1, 400));
  Check('V2 ...sin aviso de fuera del padre (cabe)', not JLeido.Trae('outsideParent'), Copy(R, 1, 400));
  // V3
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'prop', 'Color', 'value', 'clYellow']);
  Check('V3 set: Panel1.Color = clYellow, con su linea', (J(R)['set'].Txt = 'Panel1.Color') and (J(R)['line'].Num(0) > 0) and
    TalCual(Vdfm).Contains('    Color = clYellow'), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'prop', 'ParentBackground', 'value', 'False']);
  Check('V3 set de un Boolean', TalCual(Vdfm).Contains('    ParentBackground = False'), Copy(R, 1, 300));
  RectDe(Rect, Png, Vdfm, 'Panel1');
  Check('V3 ...y preview lo pinta: el panel (185x41 de su constructor) amarillo donde no esta el edit',
    (Rect.Txt = '10,10,185,41') and EsColor(Png, 170, 36, clYellow), Dice([Rect.Txt, ColorEn(Png, 170, 36)]));
  // V4
  var Antes := BytesDe(Vdfm);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Captoin', 'value', '''x''']);
  Check('V4 una propiedad que la clase no publica: DSGN-087 con la parecida, nada escrito',
    Abre(R, SR_DESIGNER_SET_INVALIDO_FMT) and R.Contains(Format(SF_DESIGNER_QUIZAS_FMT, ['Caption'])) and
    (BytesDe(Vdfm) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'prop', 'Align', 'value', 'alNada']);
  Check('V4 un valor de enumerado que no existe: DSGN-087 con los legales', Abre(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    R.Contains('alClient') and (BytesDe(Vdfm) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Left', 'value', 'abc']);
  Check('V4 un entero que no lo es: DSGN-093', Abre(R, SR_DESIGNER_SET_TIPO_FMT) and (BytesDe(Vdfm) = Antes), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'OnClick', 'value', 'Algo']);
  Check('V4 un evento a un metodo que no existe: DSGN-088 (C7 de la 1.29: set enlaza un manejador publicado)',
    Abre(R, SR_DESIGNER_SET_EVENTO_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'NoHay', 'prop', 'Caption', 'value', 'x']);
  Check('V4 un componente que no esta: DSGN-078 con los que si y "insert"', Abre(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and
    R.Contains('Button1') and R.Contains('insert'), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'PopupMenu', 'value', 'PopupNo']);
  Check('V4 una referencia a un componente que no esta: DSGN-098', Abre(R, SR_DESIGNER_REFERENCIA_NO_ESTA_FMT),
    Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Caption', 'value', 'x', 'parent', 'Panel1']);
  Check('V4 parent con prop: DSGN-094', Abre(R, SR_DESIGNER_SET_PARENT_SOLO), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Caption']);
  Check('V4 sin value: DSGN-090', Abre(R, SR_DESIGNER_SET_SIN_VALOR), Copy(R, 1, 300));
  Check('V4 ...y nada de eso escribio', BytesDe(Vdfm) = Antes, '');
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Caption', 'value', 'Aceptar']);
  Check('V4 una cadena sin comillas: set se las pone (quoted) y escribe el valor anterior', J(R)['quoted'].Si and
    (J(R)['previous'].Txt = '''Button1''') and TalCual(Vdfm).Contains('    Caption = ''Aceptar'''), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Caption', 'value', 'Acción']);
  Check('V4 ...con un acento, como lo escribe el IDE (#243)', TalCual(Vdfm).Contains('    Caption = ''Acci''#243''n'''),
    Copy(R, 1, 300));
  // V4b el valor, por lo que el cargador (TReader) acepta para su tipo, leido del fuente por el generador (David, 7-oct-2026:
  // comprobar tipos de verdad, sin listas): la base del tipo (hecho B) y las constantes de un entero (hecho I). Los tres casos
  // medidos en vivo esa manana se escribian
  Antes := BytesDe(Vdfm);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'prop', 'Color', 'value', '''hola''']);
  Check('V4b una cadena en un TColor: DSGN-093', Abre(R, SR_DESIGNER_SET_TIPO_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'prop', 'Color', 'value', 'clYelow']);
  Check('V4b una constante mal escrita: DSGN-093 con las del mapa del fuente y la parecida',
    Abre(R, SR_DESIGNER_SET_TIPO_FMT) and R.Contains(Format(SF_DESIGNER_QUIZAS_FMT, ['clYellow'])) and R.Contains('clBlack'),
    Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Cursor', 'value', '3.5']);
  Check('V4b un decimal en un TCursor: DSGN-093', Abre(R, SR_DESIGNER_SET_TIPO_FMT), Copy(R, 1, 300));
  Check('V4b ...y nada de eso escribio', BytesDe(Vdfm) = Antes, '');
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Cursor', 'value', 'crHandPoint']);
  Check('V4b una constante de TCursor que si esta (la VCL la delega en System.UIConsts)',
    TalCual(Vdfm).Contains('    Cursor = crHandPoint'), Copy(R, 1, 300));
  // V5
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Left', 'value', '300']);
  Check('V5 set de un entero', TalCual(Vdfm).Contains('    Left = 300'), Copy(R, 1, 300));
  // el tamano del panel, escrito: layout no juzga "fuera" de un padre cuyo tamano no sabe (desde la 1.22.1 insert ya escribe
  // el de su constructor)
  Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'prop', 'Width', 'value', '185']);
  Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'prop', 'Height', 'value', '41']);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'parent', 'Panel1']);
  JLeido := J(R);
  Check('V5 set parent=: Button1 a Panel1, el TabOrder siguiente alli (1)', (JLeido['moved'].Txt = 'Button1') and
    (JLeido['to'].Txt = 'Panel1') and (JLeido['tabOrder'].Num = 1), Copy(R, 1, 500));
  Check('V5 ...y como no cabe (Left 300 en un panel de 185) la respuesta lo dice',
    Alguno(JLeido['outsideParent'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Button1:');
end), Copy(R, 1, 600));
  Check('V5 ...el bloque entero, con su sangria nueva, ultimo hijo de Panel1',
    TRegEx.Match(TalCual(Vdfm), '      Text = ''Edit1''\r\n    end\r\n    object Button1: TButton\r\n(      ' +
        '[^\r\n]*\r\n)*      Left = 300\r\n').Success, Cola(TalCual(Vdfm), 500));
  Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Left', 'value', '60']);
  RectDe(Rect, Png, Vdfm, 'Button1');
  Check('V5 ...y preview lo pinta en su sitio nuevo: el panel (10,10) mas su Left/Top (60,10)', Rect.Txt = '70,20,75,25',
    Rect.Txt);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Panel1', 'parent', 'Edit1']);
  Check('V5 un padre que esta dentro de el: DSGN-097', Abre(R, SR_DESIGNER_PADRE_CICLO_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TLabel']);
  Check('V5 insert de un TLabel: Caption, sin TabOrder (no lo publica)', (J(R)['inserted'].Txt = 'Label1') and
    TRegEx.Match(TalCual(Vdfm), 'object Label1: TLabel\r\n    Left = 10\r\n    Top = 10\r\n    Width = \d+\r\n    ' +
        'Height = \d+\r\n    Caption = ''Label1''\r\n  end').Success, Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'parent', 'Label1']);
  Check('V5 un padre que no es contenedor en VCL: DSGN-080', Abre(R, SR_DESIGNER_PADRE_VCL_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TTimer']);
  // (1.32.0: un no visual se pone en el form mismo; hasta la 1.31 era DSGN-079 y a mano)
  Check('V5 una clase no visual (TTimer): en el form mismo, con su Left/Top, y el proyecto compila abajo', not Fallo(R) and
    TRegEx.Match(TalCual(Vdfm), '\r\n  object Timer1: TTimer\r\n    Left = \d+\r\n    Top = \d+\r\n  end\r\n').Success,
    Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TNoExisteJamas']);
  Check('V5 una clase que no esta en la tabla: DSGN-015', Abre(R, SR_DESIGNER_CLASS_FMT), Copy(R, 1, 300));
  CompilaYCuadra('V5', Vproj, Vdfm);
  // V6
  R := Llama('delphi_edit', ['path', Vpas, 'insert', 'metodo', 'inclass', Clase, 'visibility', 'published', 'code', '''
    procedure Button1Click(Sender: TObject);
    begin
      Caption := 'x';
    end;
    ''']);
  Guarda(Vdfm, TRegEx.Replace(TalCual(Vdfm), '(\r\n(\s+)object Button1: TButton\r\n)', '$1$2  OnClick = Button1Click'#13#10));
  Check('V6 preparado: Button1 con un OnClick que tiene cuerpo (y compila)',
    TalCual(Vdfm).Contains('OnClick = Button1Click') and ConstruyeBien(Srv, Vproj), Copy(R, 1, 200));
  var AntesDfm := BytesDe(Vdfm);
  var AntesPas := BytesDe(Vpas);
  R := Dsg(['command', 'delete', 'path', Vdfm, 'component', 'Button1']);
  Check('V6 delete con un manejador CON cuerpo: DSGN-086, con el metodo y su linea',
    Abre(R, SR_DESIGNER_DELETE_BLOQUEADO_FMT) and TRegEx.Match(R, 'Button1Click \(\w+\.pas:\d+, Button1\.OnClick\)').Success,
    Copy(R, 1, 500));
  Check('V6 ...y NO escribio nada, ni el form ni la unidad', (BytesDe(Vdfm) = AntesDfm) and (BytesDe(Vpas) = AntesPas), '');
  // un cuerpo con SOLO un comentario no esta vacio (el IDE tampoco quita ese manejador al guardar) y el aviso lo dice: "with
  // code" no casaba (11-dic-2026, test completo de la 1.33.0)
  Guarda(Vpas, TalCual(Vpas).Replace('  Caption := ''x'';'#13#10, '  // ya no hace nada'#13#10));
  AntesDfm := BytesDe(Vdfm);
  AntesPas := BytesDe(Vpas);
  R := Dsg(['command', 'delete', 'path', Vdfm, 'component', 'Button1']);
  Check('V6 delete con un manejador con SOLO un comentario: DSGN-086 con su texto entero (un comentario cuenta)',
    Abre(R, SR_DESIGNER_DELETE_BLOQUEADO_FMT) and
    TRegEx.Match(R, PatronDeFormato(SR_DESIGNER_DELETE_BLOQUEADO_FMT), [roSingleLine]).Success and
    (BytesDe(Vdfm) = AntesDfm) and (BytesDe(Vpas) = AntesPas), Copy(R, 1, 500));
  Guarda(Vpas, TalCual(Vpas).Replace('  // ya no hace nada'#13#10, ''));
  R := Dsg(['command', 'delete', 'path', Vdfm, 'component', 'Button1']);
  JLeido := J(R);
  Check('V6 con el manejador vacio: borrado, con su campo y su manejador', (JLeido['deleted'].Txt = 'Button1') and
    Alguno(JLeido['handlersRemoved'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('Button1Click');
end) and Alguno(JLeido['fieldsRemoved'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Button1 (');
end) and Es(JLeido['note'].Txt, SN_DESIGNER_DELETE_NOTE), Copy(R, 1, 600));
  Dfm := TalCual(Vdfm);
  Pas := TalCual(Vpas);
  Check('V6 ...ni rastro en el form ni en la unidad', not Dfm.Contains('Button1') and not Pas.Contains('Button1'),
    Cola(Pas, 400));
  CompilaYCuadra('V6', Vproj, Vdfm);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Label1', 'prop', 'FocusControl', 'value', 'Label1']);
  Check('V6 una referencia de otra clase (FocusControl es un TWinControl, Label1 un TLabel): DSGN-107 con los que caben',
    Abre(R, SR_DESIGNER_REFERENCIA_TIPO_FMT) and R.Contains('Edit1') and R.Contains('Panel1'), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Label1', 'prop', 'FocusControl', 'value', 'Edit1']);
  Check('V6 set de una referencia a un componente que si esta', TalCual(Vdfm).Contains('    FocusControl = Edit1'),
    Copy(R, 1, 300));
  R := Dsg(['command', 'delete', 'path', Vdfm, 'component', 'Panel1']);
  JLeido := J(R);
  Check('V6 delete de un contenedor: con su hijo, y la referencia de Label1 a el fuera',
    (JLeido['deleted'].Txt = 'Panel1') and Iguales(JLeido['alsoDeleted'].Textos, ['Edit1']) and
    Alguno(JLeido['referencesRemoved'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('FocusControl = Edit1');
end), Copy(R, 1, 600));
  Dfm := TalCual(Vdfm);
  Check('V6 ...Label1 sigue, sin su FocusControl', Dfm.Contains('object Label1: TLabel') and
    not Dfm.Contains('FocusControl') and not Dfm.Contains('Panel1') and not Dfm.Contains('Edit1'), Cola(Dfm, 400));
  CompilaYCuadra('V6b', Vproj, Vdfm);
  // V7
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton']);
  Check('V7 insert vuelve a dar Button1 (el nombre esta libre otra vez)', J(R)['inserted'].Txt = 'Button1', Copy(R, 1, 200));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Button1', 'prop', 'Name', 'value', 'BtnOk']);
  JLeido := J(R);
  Check('V7 set Name: renombrado en el form y en su campo', (JLeido['renamed'].Txt = 'Button1') and
    (JLeido['to'].Txt = 'BtnOk') and JLeido.Trae('fieldAt') and Es(JLeido['note'].Txt, SN_DESIGNER_RENAME_NOTE),
    Copy(R, 1, 500));
  Dfm := TalCual(Vdfm);
  Pas := TalCual(Vpas);
  Check('V7 ...su Caption, que era su nombre, sigue al nombre (como el IDE)', Dfm.Contains('object BtnOk: TButton') and
    Dfm.Contains('Caption = ''BtnOk''') and Pas.Contains('BtnOk: TButton;') and not (Dfm + Pas).Contains('Button1'),
    Cola(Dfm, 300));
  CompilaYCuadra('V7', Vproj, Vdfm);
  var Nada1: string;
  RectDe(Rect, Nada1, Vdfm, 'BtnOk');
  Check('V7 ...y preview lo encuentra con su nombre nuevo', Rect.Txt = '10,10,75,25', Rect.Txt);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnOk', 'prop', 'Name', 'value', 'Label1']);
  Check('V7 un nombre ocupado: DSGN-096', Abre(R, SR_DESIGNER_NOMBRE_OCUPADO_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnOk', 'prop', 'Name', 'value', '1abc']);
  Check('V7 un nombre que no vale: DSGN-095', Abre(R, SR_DESIGNER_NOMBRE_INVALIDO_FMT), Copy(R, 1, 300));
  // B1 del revisor del paisaje de la 1.35: el renombrado era el unico escritor del disenador sin el lint de despues (los otros
  // ocho lo dan, y la linea estaba escrita nueve veces): con un evento de Label1 que apunta a un metodo que no existe,
  // renombrar el boton lo dice tambien
  var R0 := Llama('delphi_edit', ['path', Vdfm, 'old', 'object Label1: TLabel', 'new',
    'object Label1: TLabel'#10'    OnClick = NoExisteB1Click']);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnOk', 'prop', 'Name', 'value', 'BtnB1']);
  JLeido := J(R);
  Check('B1 renombrar con un evento que apunta a un metodo que no existe: su lint lo dice, como los otros escritores ' +
      '(ROJA contra 78a0b9d2: sin lint)', not Fallo(R0) and (JLeido['to'].Txt = 'BtnB1') and
    Alguno(JLeido['lint'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('NoExisteB1Click');
end), Dice([Copy(R0, 1, 200), Copy(R, 1, 600)]));
  var R1 := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnB1', 'prop', 'Name', 'value', 'BtnOk']);
  var R2 := Llama('delphi_edit', ['path', Vdfm, 'old', 'OnClick = NoExisteB1Click', 'delete', True]);
  Check('B1 (fixture) vuelve como estaba: BtnOk y sin el evento', (J(R1)['to'].Txt = 'BtnOk') and not Fallo(R2) and
    not TalCual(Vdfm).Contains('NoExisteB1Click'), Dice([Copy(R1, 1, 200), Copy(R2, 1, 200)]));
  // el Name como literal del form (como lo escribe el IDE): su texto, igual que en delphi_styles; quitaba las comillas a mano
  // y 'Btn'#83'i' quedaba en Btn'#83'i, negado (P5 de la segunda revision de la 1.17.0)
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnOk', 'prop', 'Name', 'value', '''Btn''#83''i''']);
  JLeido := J(R);
  var LiteralOk := (JLeido['to'].Txt = 'BtnSi') and TalCual(Vdfm).Contains('object BtnSi: TButton');
  R2 := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnSi', 'prop', 'Name', 'value', 'BtnOk']);
  Check('V7 set Name con un literal del form: su texto (BtnSi), y de vuelta', LiteralOk and (J(R2)['to'].Txt = 'BtnOk'),
    Copy(R, 1, 300) + ' | ' + Copy(R2, 1, 200));
  // V7b insert con nombre: las reglas del renombrado (un solo juez), y su texto nace con ese nombre, como en el IDE al
  // teclearlo
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'BtnAceptar']);
  JLeido := J(R);
  Check('V7b insert component=: BtnAceptar, con su campo de ese nombre', (JLeido['inserted'].Txt = 'BtnAceptar') and
    (JLeido['field'].Txt = 'BtnAceptar: TButton'), Copy(R, 1, 400));
  Dfm := TalCual(Vdfm);
  Pas := TalCual(Vpas);
  Check('V7b ...y su Caption nace con su nombre (el texto sigue al nombre)',
    TRegEx.Match(Dfm, 'object BtnAceptar: TButton\r\n    Left = 10\r\n    Top = 10\r\n    Width = 75\r\n    Height = ' +
        '25\r\n    Caption = ''BtnAceptar''\r\n').Success and Pas.Contains('BtnAceptar: TButton;'), Cola(Dfm, 300));
  AntesDfm := BytesDe(Vdfm);
  AntesPas := BytesDe(Vpas);
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'btnaceptar']);
  Check('V7b un nombre ocupado, sin mirar mayusculas: DSGN-096', Abre(R, SR_DESIGNER_NOMBRE_OCUPADO_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', Clase]);
  Check('V7b el nombre de la clase del form: DSGN-096', Abre(R, SR_DESIGNER_NOMBRE_OCUPADO_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'begin']);
  Check('V7b una palabra reservada: DSGN-095', Abre(R, SR_DESIGNER_NOMBRE_INVALIDO_FMT), Copy(R, 1, 300));
  Check('V7b ...y nada de eso escribio', (BytesDe(Vdfm) = AntesDfm) and (BytesDe(Vpas) = AntesPas), '');
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', '''BtnCancelar''']);
  Check('V7b con comillas tambien (como en set Name)', (J(R)['inserted'].Txt = 'BtnCancelar') and
    TalCual(Vdfm).Contains('Caption = ''BtnCancelar'''), Copy(R, 1, 300));
  CompilaYCuadra('V7b', Vproj, Vdfm);
  RectDe(Rect, Nada1, Vdfm, 'BtnAceptar');
  Check('V7b ...y preview lo encuentra con su nombre', Rect.Txt = '10,10,75,25', Rect.Txt);
  // sin component=, el nombre del IDE: la clase sin su T y el primer numero libre (David, 7-oct-2026: Label1 existe, luego
  // Label2)
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TLabel']);
  Check('V7b sin component=, como el IDE: Label1 existe, sale Label2 con su Caption', (J(R)['inserted'].Txt = 'Label2') and
    TalCual(Vdfm).Contains('Caption = ''Label2'''), Copy(R, 1, 300));
  // V8
  AntesDfm := BytesDe(Vdfm);
  SoloLectura(Vpas, True);
  try
    R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TCheckBox']);
  finally
    SoloLectura(Vpas, False);
  end;
  // (revisor de baterias, 18-oct-2026) la negativa del +R de la unidad, la que llega DESPUES de escribir el .dfm: con
  // cualquier fallo, uno de antes de escribir dejaba el form intacto sin ejercitar el deshacer
  Check('V8 la unidad no se deja escribir: el insert falla por su atributo de solo lectura (SYS-029)...',
    Es(R, SR_SOLO_LECTURA_ATRIBUTO_FMT) and R.Contains(ExtractFileName(Vpas)), Copy(R, 1, 300));
  Check('V8 ...y el form vuelve a como estaba (todo o nada)', BytesDe(Vdfm) = AntesDfm, Cola(TalCual(Vdfm), 300));
  // V9 el ejemplo de David: el DataSource de un TDBGrid solo apunta a un TDataSource (o a una hija); otra clase se niega y la
  // respuesta dice cuales caben. El TDataSource va a mano aqui (desde la 1.32.0 lo pone insert tambien:
  // test_insert_no_visual_1320)
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TDBGrid', 'component', 'Rejilla']);
  // (1.32.0: y Data.DB, lo que pide su editor de seleccion, como el IDE al soltarlo; 1.35, W12: y Vcl.Grids, la de su
  // TCustomGrid, que el IDE pone al guardar el form - medido con David el 18-dic-2026 -)
  Check('V9 insert de un TDBGrid (Vcl.DBGrids, Data.DB la de su editor y Vcl.Grids la de su cadena, en el uses)',
    (J(R)['inserted'].Txt = 'Rejilla') and (J(R)['usesAdded'].Txt = 'Vcl.DBGrids, Data.DB, Vcl.Grids'), Copy(R, 1, 300));
  Guarda(Vdfm, TRegEx.Replace(TalCual(Vdfm), '\r\nend\r\n$',
    #13#10'  object DataSource1: TDataSource'#13#10'    Left = 300'#13#10'    Top = 10'#13#10'  end'#13#10'end'#13#10));
  Guarda(Vpas, TalCual(Vpas).Replace('    Rejilla: TDBGrid;'#13#10,
    '    Rejilla: TDBGrid;'#13#10'    DataSource1: TDataSource;'#13#10));
  R := Llama('delphi_edit', ['path', Vpas, 'adduses', 'Data.DB', 'section', 'interface']);
  Check('V9 preparado: DataSource1 en el form y en la clase, Data.DB en el uses',
    TalCual(Vdfm).Contains('object DataSource1: TDataSource') and TalCual(Vpas).Contains('DataSource1: TDataSource;') and
    TalCual(Vpas).Contains('Data.DB'), Copy(R, 1, 200));
  Antes := BytesDe(Vdfm);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Rejilla', 'prop', 'DataSource', 'value', 'BtnOk']);
  Check('V9 DataSource = un TButton: DSGN-107 con los que caben (DataSource1), nada escrito',
    Abre(R, SR_DESIGNER_REFERENCIA_TIPO_FMT) and R.Contains('DataSource1') and (BytesDe(Vdfm) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Rejilla', 'prop', 'DataSource', 'value', 'DataSource1']);
  Check('V9 DataSource = DataSource1: escrito', TalCual(Vdfm).Contains('    DataSource = DataSource1'), Copy(R, 1, 300));
  CompilaYCuadra('V9', Vproj, Vdfm);
  // V10 un frame: en su .dfm (su tamano, un control dentro) y metido en el form (inline, como lo deja el IDE): su tamano alli
  // lo juzga TFrame, porque su clase es del proyecto y no de la tabla (David, 7-oct-2026: el tamano de un form o un frame en
  // diseno; medido: se negaba con DSGN-082)
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarco', 'formname', 'Marco', 'project', Vdir + '\EdVcl.dpr']);
  var Mdfm := Vdir + '\UMarco.dfm';
  R := Dsg(['command', 'set', 'path', Mdfm, 'component', 'Marco', 'prop', 'Height', 'value', '40']);
  Check('V10 el tamano de un frame en su propio .dfm', TalCual(Mdfm).Contains('  Height = 40'), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Mdfm, 'classname', 'TLabel', 'component', 'LblAviso']);
  Check('V10 ...y un control dentro', (J(R)['inserted'].Txt = 'LblAviso') and (J(R)['parent'].Txt = 'Marco'), Copy(R, 1, 300));
  Guarda(Vdfm, TRegEx.Replace(TalCual(Vdfm), '\r\nend\r\n$',
    #13#10'  inline Marco1: TMarco'#13#10'    Left = 10'#13#10'    Top = 200'#13#10'    Width = 320'#13#10'    Height = ' +
        '40'#13#10'    TabOrder = 9'#13#10'  end'#13#10'end'#13#10));
  Guarda(Vpas, TalCual(Vpas).Replace('    DataSource1: TDataSource;'#13#10,
    '    DataSource1: TDataSource;'#13#10'    Marco1: TMarco;'#13#10));
  Llama('delphi_edit', ['path', Vpas, 'adduses', 'UMarco', 'section', 'interface']);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Marco1', 'prop', 'Width', 'value', '300']);
  Check('V10 el ancho del frame metido en el form: lo juzga TFrame y se escribe', (J(R)['set'].Txt = 'Marco1.Width') and
    TalCual(Vdfm).Contains('    Width = 300'), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Marco1', 'prop', 'Width', 'value', 'ancho']);
  Check('V10 ...y un valor que no es un entero se niega igual', Abre(R, SR_DESIGNER_SET_TIPO_FMT), Copy(R, 1, 300));
  CompilaYCuadra('V10', Vproj, Vdfm);
  // V10b 7.1 de la 1.18.0 (sin prueba desde la segunda revision de la 1.17.0): quitar las lineas de un campo o de la
  // declaracion de un manejador no deja medio comentario detras (LineasLimpias). Uno con su comentario de bloque que sigue en
  // la linea de debajo: el campo niega el borrado; el manejador se queda, con su comentario, y el resto se borra
  Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'BtnSucio']);
  Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'BtnSucio2']);
  Llama('delphi_edit', ['path', Vpas, 'insert', 'metodo', 'inclass', Clase, 'visibility', 'published', 'code',
    'procedure BtnSucio2Click(Sender: TObject);'#10'begin'#10'end;']);
  Guarda(Vdfm, TRegEx.Replace(TalCual(Vdfm), '(\r\n(\s+)object BtnSucio2: TButton\r\n)',
    '$1$2  OnClick = BtnSucio2Click'#13#10));
  Guarda(Vpas, TalCual(Vpas).Replace('    BtnSucio: TButton;'#13#10,
    '    BtnSucio: TButton; (* nota'#13#10'      que sigue *)'#13#10).Replace('    procedure BtnSucio2Click(Sender: ' +
        'TObject);'#13#10, '    procedure BtnSucio2Click(Sender: TObject); { nota'#13#10'      que sigue }'#13#10));
  Check('V10b preparado: los dos comentarios que siguen debajo, y compila', TalCual(Vpas).Contains('(* nota') and
    TalCual(Vpas).Contains('{ nota') and ConstruyeBien(Srv, Vproj), Cola(TalCual(Vpas), 600));
  AntesDfm := BytesDe(Vdfm);
  AntesPas := BytesDe(Vpas);
  R := Dsg(['command', 'delete', 'path', Vdfm, 'component', 'BtnSucio']);
  Check('V10b el campo con un comentario que sigue en la linea de debajo: DSGN-108, nada escrito',
    Abre(R, SR_DESIGNER_CAMPO_LINEA_SUCIA_FMT) and (BytesDe(Vdfm) = AntesDfm) and (BytesDe(Vpas) = AntesPas),
    Copy(R, 1, 400));
  R := Dsg(['command', 'delete', 'path', Vdfm, 'component', 'BtnSucio2']);
  JLeido := J(R);
  Pas := TalCual(Vpas);
  Check('V10b la declaracion de su manejador con un comentario que sigue debajo: el componente y su campo se van, el ' +
      'manejador se queda con su comentario (handlersKept)', (JLeido['deleted'].Txt = 'BtnSucio2') and
    Alguno(JLeido['handlersKept'].Lista, function(const X: TJson): Boolean
begin
  Result := (X['method'].Txt = 'BtnSucio2Click');
end) and not Alguno(JLeido['handlersRemoved'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('BtnSucio2Click');
end) and Pas.Contains('procedure BtnSucio2Click(Sender: TObject); { nota'#13#10'      que sigue }') and
  not Pas.Contains('BtnSucio2:'), Copy(R, 1, 600));
  Guarda(Vpas, TalCual(Vpas).Replace('    BtnSucio: TButton; (* nota'#13#10'      que sigue *)'#13#10,
    '    BtnSucio: TButton;'#13#10));
  CompilaYCuadra('V10b', Vproj, Vdfm);
  // V10c 7.1: el texto que es su nombre sigue al nombre tambien en VARIAS lineas (leido entero), y las referencias de debajo
  // se cuentan en el form que QUEDA cuando el texto cambia de largo (el Delta de PlanDeRenombre) (primero el que CRECE desde
  // una linea: asi el Delta se ve aunque fallara la lectura entera, que mide la vuelta)
  Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'BtnLargo']);
  Guarda(Vdfm, TRegEx.Replace(TalCual(Vdfm), '\r\nend\r\n$',
    #13#10'  object LblLargo: TLabel'#13#10'    Left = 10'#13#10'    Top = 260'#13#10'    Caption = ''x'''#13#10'    ' +
        'FocusControl = BtnLargo'#13#10'  end'#13#10'end'#13#10));
  Guarda(Vpas, TalCual(Vpas).Replace('    BtnLargo: TButton;'#13#10,
    '    BtnLargo: TButton;'#13#10'    LblLargo: TLabel;'#13#10));
  var Largo_ := 'Btn' + StringOfChar('X', 67);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnLargo', 'prop', 'Name', 'value', Largo_]);
  Dfm := TalCual(Vdfm);
  var Ok: Boolean;
  var Det: TArray<string>;
  LineaDeRef(Ok, Det, R, Largo_);
  Check('V10c un nombre de 70: su texto en trozos (dos lineas mas) y referencesRenamed senala la linea de FocusControl ' +
      'en el form que QUEDA', Ok and Dfm.Contains('    Caption = '#13#10'      ''' + 'Btn' + StringOfChar('X', 61) +
    ''' +'#13#10), Dice([Junta(Det), Cola(Dfm, 400)]));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', Largo_, 'prop', 'Name', 'value', 'BtnCorto']);
  Dfm := TalCual(Vdfm);
  Check('V10c ...y de vuelta: su texto en VARIAS lineas se lee entero, sigue al nombre y queda en una',
    (J(R)['to'].Txt = 'BtnCorto') and Dfm.Contains('    Caption = ''BtnCorto'''#13#10) and not Dfm.Contains('XXXX'),
    Cola(Dfm, 500));
  LineaDeRef(Ok, Det, R, 'BtnCorto');
  Check('V10c ...y la referencia de debajo, contada con dos lineas menos', Ok, Junta(Det));
  CompilaYCuadra('V10c', Vproj, Vdfm);
  // V10d 3.3 de la 1.18.0 (medido): una ruta por una REFERENCIA (PopupMenu = PopupMenu1 y prop=PopupMenu.AutoPopup) se
  // escribia en el boton, el lint decia CLEAN y el form no cargaba: el cargador lee la ruta antes de resolver la referencia.
  // Un subcomponente (EditLabel) si entra
  Guarda(Vdfm, TRegEx.Replace(TalCual(Vdfm), '\r\nend\r\n$',
    #13#10'  object PopupMenu1: TPopupMenu'#13#10'    Left = 300'#13#10'    Top = 60'#13#10'  end'#13#10'end'#13#10));
  Guarda(Vpas, TalCual(Vpas).Replace('    LblLargo: TLabel;'#13#10,
    '    LblLargo: TLabel;'#13#10'    PopupMenu1: TPopupMenu;'#13#10));
  Llama('delphi_edit', ['path', Vpas, 'adduses', 'Vcl.Menus', 'section', 'interface']);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnCorto', 'prop', 'PopupMenu', 'value', 'PopupMenu1']);
  Check('V10d preparado: BtnCorto.PopupMenu = PopupMenu1', TalCual(Vdfm).Contains('    PopupMenu = PopupMenu1'),
    Copy(R, 1, 300));
  Antes := BytesDe(Vdfm);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'BtnCorto', 'prop', 'PopupMenu.AutoPopup', 'value', 'False']);
  Check('V10d set PopupMenu.AutoPopup con PopupMenu = PopupMenu1: DSGN-119, que dice donde ponerlo, nada escrito',
    Abre(R, SR_DESIGNER_SET_POR_REFERENCIA_FMT) and R.Contains('component=PopupMenu1 prop=AutoPopup') and
    (BytesDe(Vdfm) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'PopupMenu1', 'prop', 'AutoPopup', 'value', 'False']);
  Check('V10d ...y en PopupMenu1 entra', TalCual(Vdfm).Contains('    AutoPopup = False'), Copy(R, 1, 300));
  Guarda(Vdfm, TalCual(Vdfm).Replace('    PopupMenu = PopupMenu1'#13#10,
    '    PopupMenu.AutoPopup = False'#13#10'    PopupMenu = PopupMenu1'#13#10));
  R := Dsg(['command', 'lint', 'path', Vdfm]);
  Check('V10d el lint la avisa (la linea a mano, antes de la referencia, como la dejaba set)',
    not Es(R, SN_DESIGNER_LINT_OK_FMT) and R.Contains('PopupMenu.AutoPopup = False') and
    R.Contains('holds a reference to another component'), Copy(R, 1, 500));
  Guarda(Vdfm, TalCual(Vdfm).Replace('    PopupMenu.AutoPopup = False'#13#10, ''));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TLabeledEdit', 'component', 'Etiquetado']);
  R := Dsg(['command', 'set', 'path', Vdfm, 'component', 'Etiquetado', 'prop', 'EditLabel.Caption', 'value', 'Nombre']);
  Check('V10d un subcomponente (EditLabel de un TLabeledEdit) no es una referencia: su Caption entra',
    TalCual(Vdfm).Contains('    EditLabel.Caption = ''Nombre'''), Copy(R, 1, 300));
  CompilaYCuadra('V10d', Vproj, Vdfm);
  // V11 3.8 de la 1.18.0 (Hermes, medido): usesInCode daba las lineas de la unidad de ANTES del borrado, y el borrado quita su
  // campo por encima del uso: el agente iba a otra linea. Ahora, las de la unidad que QUEDA. (Lo ultimo del proyecto VCL:
  // despues de esto ya no compila, el uso queda.)
  Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'component', 'BtnUso']);
  Llama('delphi_edit', ['path', Vpas, 'insert', 'metodo', 'inclass', Clase, 'visibility', 'public', 'code', '''
    procedure UsaBoton;
    begin
      BtnUso.Caption := 'x';
    end;
    ''']);
  R := Dsg(['command', 'delete', 'path', Vdfm, 'component', 'BtnUso']);
  var Usos := J(R)['usesInCode'];
  var LineasPas := Lineas(TalCual(Vpas));
  var M: TMatch;
  if Usos.Algo then
    M := TRegEx.Match(Usos.Debe('[0]').Txt, '\A' + '.*?:(\d+): ')
  else
    M := Default(TMatch);
  var N: Integer;
  if M.Success then
    N := StrToInt(M.Groups[1].Value)
  else
    N := 0;
  Check('V11 delete: usesInCode senala la linea del uso en la unidad que QUEDA', (0 < N) and (N <= Length(LineasPas)) and
    LineasPas[N - 1].Contains('BtnUso.Caption'), Dice([Usos.Txt,
    (if (0 < N) and (N <= Length(LineasPas)) then LineasPas[N - 1] else '-')]));
  // =================================================================== FMX
  var Fdir := Jaula + '\EdFmx';
  R := Llama('delphi_create', ['kind', 'project-fmx', 'dir', Fdir, 'name', 'EdFmx']);
  Check('F0 un proyecto FMX recien creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Fproj := Fdir + '\EdFmx.dproj';
  var Ffmx := Ficheros(Fdir, '*.fmx')[0];
  var Fpas := Ffmx.Substring(0, Length(Ffmx) - 4) + '.pas';
  // F1
  R := Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TButton']);
  JLeido := J(R);
  // (1.35, W12: y FMX.Controls.Presentation, la de su TPresentedTextControl, que el IDE pone al guardar el form)
  Check('F1 insert en FMX: Button1, FMX.StdCtrls y FMX.Controls.Presentation en el uses',
    (JLeido['inserted'].Txt = 'Button1') and (JLeido['usesAdded'].Txt = 'FMX.StdCtrls, FMX.Controls.Presentation'),
    Copy(R, 1, 500));
  var Fmx := TalCual(Ffmx);
  // TabOrder 0, el primero del form vacio: con '\d+' pasaban el 32767 y el 32768 que FMX guardaba del centinela (D1 del
  // revisor de cierre de la 1.18.2)
  Check('F1 ...Position con los 18 decimales del IDE, TabOrder 0 y su Text (un TPresentedTextControl)',
    TRegEx.Match(Fmx, '\r\n  object Button1: TButton\r\n    Position\.X = 10\.000000000000000000\r\n    Position\.Y = ' +
        '10\.000000000000000000\r\n    TabOrder = 0\r\n    Text = ''Button1''\r\n  end').Success, Cola(Fmx, 400));
  // (revisor de baterias de la 1.27) el preview de Button1 AQUI, antes de los demas inserts: abajo tenia cinco componentes
  // encima (todos nacen en 10,10) y sus pixeles oscuros contaban como el texto del boton
  RectDe(Rect, Png, Ffmx, 'Button1');
  Check('F1 ...y preview lo dibuja en 10,10 con su texto', Rect.Txt.StartsWith('10,10,') and (Length(PixelesOscuros(Png)) > 5),
    Dice([Rect.Txt, Length(PixelesOscuros(Png))]));
  R := Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TRectangle']);
  Check('F1 un TRectangle no lleva Text (su SetName no lo pone)', (J(R)['inserted'].Txt = 'Rectangle1') and
    TRegEx.Match(TalCual(Ffmx), 'object Rectangle1: TRectangle\r\n(    (?!Text)[^\r\n]*\r\n)*  end').Success,
    Cola(TalCual(Ffmx), 300));
  // el caso medido en el fuente de 13.1 (David, 7-oct-2026): lo dice el SetName de cada clase, que el generador lee (hecho T);
  // TEditButton hereda de un TPresentedTextControl y su SetName lo VACIA
  R := Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TEditButton']);
  Check('F1 un TEditButton no lleva Text: su SetName lo vacia (leido del fuente por el generador)',
    (J(R)['inserted'].Txt = 'EditButton1') and TRegEx.Match(TalCual(Ffmx),
    'object EditButton1: TEditButton\r\n(    (?!Text)[^\r\n]*\r\n)*  end').Success, Cola(TalCual(Ffmx), 300));
  R := Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TLayout']);
  R := Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TLabel', 'parent', 'Layout1']);
  Check('F1 un TLabel dentro de un TLayout, con su Text', (J(R)['parent'].Txt = 'Layout1') and
    TalCual(Ffmx).Contains('      Text = ''Label1'''), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TLabel', 'component', 'LblTitulo']);
  Check('F1 insert component= en FMX: LblTitulo, su Text nace con su nombre', (J(R)['inserted'].Txt = 'LblTitulo') and
    TRegEx.Match(TalCual(Ffmx), 'object LblTitulo: TLabel\r\n(    [^\r\n]*\r\n)*    Text = ''LblTitulo''\r\n(    ' +
        '[^\r\n]*\r\n)*  end').Success, Cola(TalCual(Ffmx), 300));
  CompilaYCuadra('F1', Fproj, Ffmx);
  // 3.7 de la 1.18.0 (Hermes, medido): en FMX Left/Top los guarda TComponent (el sitio del ICONO de un no visual): set los
  // escribia, contestaba bien y el control no se movia. Ahora se niega nombrando Position.X/Y, y el lint avisa de una linea
  // Left/Top en un control
  Antes := TalCual(Ffmx);
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Button1', 'prop', 'Left', 'value', '50']);
  Check('F1b set Left en un control FMX: DSGN-118 nombra Position.X, sin escribir', Abre(R, SR_DESIGNER_FMX_LEFT_TOP_FMT) and
    R.Contains('Position.X') and (TalCual(Ffmx) = Antes), Copy(R, 1, 300));
  Guarda(Ffmx, StringReplace(Antes, '  object Button1: TButton'#13#10, '  object Button1: TButton'#13#10'    Top = 7'#13#10,
    []));
  R := Dsg(['command', 'lint', 'path', Ffmx]);
  Check('F1b lint: una linea Top en un control FMX avisa, con Position.Y', R.Contains('Top does not place an FMX control') and
    R.Contains('Position.Y'), Copy(R, 1, 400));
  // 3.1 de la 1.18.0: lint con el juez de tipos de set - una cadena en una Single decia CLEAN, y el form no carga
  Guarda(Ffmx, StringReplace(Antes, '  object Button1: TButton'#13#10,
    '  object Button1: TButton'#13#10'    Opacity = ''hola'''#13#10, []));
  R := Dsg(['command', 'lint', 'path', Ffmx]);
  Check('F1c lint: una cadena en una Single (Opacity) avisa con lo que toma', R.Contains('Opacity is') and
    R.Contains('not ''hola''') and R.Contains('will not load'), Copy(R, 1, 400));
  Guarda(Ffmx, Antes);
  // F2
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Rectangle1', 'prop', 'Fill.Color', 'value', '''rojo''']);
  Check('F2 una cadena en un TAlphaColor: DSGN-093', Abre(R, SR_DESIGNER_SET_TIPO_FMT), Copy(R, 1, 300));
  // 3.9 de la 1.18.0 (Hermes, medido): el DSGN-093 de un valor que no es un nombre solo daba los nombres; ahora, lo que su
  // lector tambien toma (xAARRGGBB y las formas cl)
  Check('F2 ...y ensena lo que el lector de TAlphaColor tambien toma: xFF00FF00', R.Contains('xFF00FF00'), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Rectangle1', 'prop', 'Fill.Color', 'value', 'xFF00FF00']);
  // (1.22.1) el IDE lo guarda por su nombre, y la respuesta lo dice
  Check('F2 xAARRGGBB en un TAlphaColor: su IdentTo lo acepta, y el IDE lo guarda por su nombre (storedAs)',
    TalCual(Ffmx).Contains('    Fill.Color = claLime') and (J(R)['storedAs'].Txt = 'claLime'), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Rectangle1', 'prop', 'Fill.Color', 'value', 'claRed']);
  Check('F2 set de una subpropiedad FMX (Fill.Color)', TalCual(Ffmx).Contains('    Fill.Color = claRed'), Copy(R, 1, 300));
  RectDe(Rect, Png, Ffmx, 'Rectangle1');
  Check('F2 ...y preview lo pinta rojo', Rect.Txt.StartsWith('10,10,') and EsColor(Png, 25, 25, clRed),
    Dice([Rect.Txt, ColorEn(Png, 25, 25)]));
  // un numero de coma flotante, escrito como el IDE (FloatToStrF ffFixed 16 18 del valor que guarda la propiedad): nadie lo
  // reescribe despues
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Rectangle1', 'prop', 'Opacity', 'value', '0.7']);
  Check('F2 una Single como la escribe el IDE: redondeada a Single, 18 decimales',
    TalCual(Ffmx).Contains('    Opacity = 0.699999988079071000'), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Rectangle1', 'prop', 'Opacity', 'value', '1E39']);
  Check('F2 ...una que no cabe en una Single (1E39): no se escribe', Abre(R, SR_DESIGNER_SET_TIPO_FMT) and
    R.Contains('a number its type holds') and TalCual(Ffmx).Contains('Opacity = 0.699999988079071000'), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Rectangle1', 'prop', 'Size.Width', 'value', '51']);
  Check('F2 ...y un entero en una Single, con sus 18 decimales',
    TalCual(Ffmx).Contains('    Size.Width = 51.000000000000000000'), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Rectangle1', 'prop', 'Size.Height', 'value', '$20']);
  Check('F2 ...y un entero hexadecimal ($20) en una Single: 32 con sus 18 decimales',
    TRegEx.Match(TalCual(Ffmx), 'object Rectangle1: TRectangle\r\n(    [^\r\n]*\r\n)*?    Size\.Height = ' +
        '32\.000000000000000000\r\n').Success, Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Button1', 'parent', 'Layout1']);
  // y, como en VCL, dice que se sale (80 de ancho en un TLayout de 50): FMX se saltaba con la razon de antes de que layout lo
  // midiera (revisor del paisaje de la 1.26, G)
  Check('F2 set parent= en FMX: a un TLayout', (J(R)['moved'].Txt = 'Button1') and (J(R)['to'].Txt = 'Layout1') and
    Alguno(J(R)['outsideParent'].Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Button1:');
end), Copy(R, 1, 300));
  R := Dsg(['command', 'delete', 'path', Ffmx, 'component', 'Rectangle1']);
  Check('F2 delete en FMX', (J(R)['deleted'].Txt = 'Rectangle1') and not TalCual(Ffmx).Contains('Rectangle1') and
    not TalCual(Fpas).Contains('Rectangle1'), Copy(R, 1, 400));
  CompilaYCuadra('F2', Fproj, Ffmx);
  // =================================================================== R La revision de la 1.17.0: lo que trajeron cinco
  // revisores y la suite no veia, escrituras que rompian el form diciendo OK (medido en vivo en DisenoVivo\SondaRev). Un
  // proyecto propio: cada caso, contra el servidor
  var Rdir := Jaula + '\EdRev';
  R := Llama('delphi_create', ['kind', 'project-vcl', 'dir', Rdir, 'name', 'EdRev']);
  Check('R0 un proyecto VCL para la revision', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Rproj := Rdir + '\EdRev.dproj';
  var Rdpr := Rdir + '\EdRev.dpr';
  var Rdfm := Ficheros(Rdir, '*.dfm')[0];
  var Rpas := Rdfm.Substring(0, Length(Rdfm) - 4) + '.pas';
  var Rform := PrimerGrupo(TalCual(Rdfm), '^object (\w+)');
  // R1
  Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TLabel']);
  // la cadena larga como la escribe el IDE: empieza en la linea de DEBAJO
  Guarda(Rdfm, TalCual(Rdfm).Replace('    Caption = ''Label1'''#13#10, '    Caption = '#13#10'      ''' +
    StringOfChar('a', 64) + ''' +'#13#10'      ''' + StringOfChar('b', 10) + ''''#13#10));
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Caption', 'value', 'Corto']);
  Dfm := TalCual(Rdfm);
  Check('R1 set sobre la cadena larga del IDE (empieza debajo): la reescribe ENTERA, sin trozos sueltos',
    Dfm.Contains('    Caption = ''Corto'''#13#10'  end') and not Dfm.Contains('aaaa') and not Dfm.Contains('bbbb'),
    Dice([Copy(R, 1, 200), Cola(Dfm, 300)]));
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Caption', 'value', 'Conway''s Life']);
  Check('R1 una comilla como la escribe el IDE: ''Conway''#39''s Life''',
    TalCual(Rdfm).Contains('    Caption = ''Conway''#39''s Life'''), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Hint', 'value', StringOfChar('x', 5000)]);
  Dfm := TalCual(Rdfm);
  Check('R1 un Hint de 5000: trozos de 64 en las lineas de debajo, ninguna linea larga (4095 = "Line too long")',
    not TRegEx.IsMatch(Dfm, '[^\r\n]{100}') and
    Dfm.Contains('    Hint = '#13#10'      ''' + StringOfChar('x', 64) + ''' +'#13#10),
    Dice([Copy(R, 1, 400), Copy(Dfm, 1, 400)]));
  CompilaYCuadra('R1', Rproj, Rdfm);
  // R2
  Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Caption', 'value', 'Total = {0}']);
  R := Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TButton']);
  var Raiz: TJson;
  var Hijos: TArray<string>;
  HijosDe(Raiz, Hijos, Rdfm);
  Check('R2 una llave en una cadena (Total = {0}) no abre un bloque binario: el insert cae en el form',
    (J(R)['inserted'].Txt = 'Button1') and (J(R)['parent'].Txt = Rform) and (Raiz.Txt = Rform) and
    (Menos(['Label1', 'Button1'], Menos(Hijos, nil)) = nil), Dice([Copy(R, 1, 300), Raiz.Txt, Junta(Hijos)]));
  CompilaYCuadra('R2', Rproj, Rdfm);
  // R3
  Guarda(Rdfm, TRegEx.Replace(TalCual(Rdfm), '\r\nend\r\n$',
    #13#10'  object Cats: TCategoryButtons'#13#10'    Left = 10'#13#10'    Top = 60'#13#10'    Width = 150'#13#10'    ' +
        'Height = 100'#13#10'    Categories = <'#13#10'      item'#13#10'        Caption = ''Uno'''#13#10'        Items ' +
        '= <>'#13#10'      end>'#13#10'    TabOrder = 5'#13#10'  end'#13#10'  object Lbl2: TCheckBox'#13#10'    Left = ' +
        '10'#13#10'    Top = 170'#13#10'    Caption = ''Lbl2'''#13#10'  end'#13#10'end'#13#10));
  Guarda(Rpas, TalCual(Rpas).Replace('    Button1: TButton;'#13#10,
    '    Button1: TButton;'#13#10'    Cats: TCategoryButtons;'#13#10));
  Llama('delphi_edit', ['path', Rpas, 'adduses', 'Vcl.CategoryButtons', 'section', 'interface']);
  HijosDe(Raiz, Hijos, Rdfm);
  Check('R3 un Items = <> dentro de un item no descoloca el arbol: la raiz es el form, Cats y Lbl2 sus hijos',
    (Raiz.Txt = Rform) and (Menos(['Cats', 'Lbl2'], Menos(Hijos, nil)) = nil), Dice([Raiz.Txt, Junta(Hijos)]));
  // (18-oct-2026) Lbl2 es un TCheckBox: de un TLabel, con Label1 en la clase, TReader lo crea sin campo (System.Classes,
  // GetFieldClass) y ya no se avisa
  R := Dsg(['command', 'check-binding', 'path', Rdfm]);
  Check('R3 ...y check-binding ve el Lbl2 de DESPUES de la coleccion, sin su campo', J(R)['clean'].No and R.Contains('Lbl2'),
    Copy(R, 1, 400));
  Guarda(Rpas, TalCual(Rpas).Replace('    Cats: TCategoryButtons;'#13#10,
    '    Cats: TCategoryButtons;'#13#10'    Lbl2: TCheckBox;'#13#10));
  CompilaYCuadra('R3', Rproj, Rdfm);
  // R4
  Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Caption', 'value', '''Acción''']);
  Dsg(['command', 'set', 'path', Rdfm, 'component', 'Lbl2', 'prop', 'Caption', 'value', 'It''s']);
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Hint', 'value', '#hashtag']);
  Dfm := TalCual(Rdfm);
  Check('R4 los literales como el IDE: un acento entre comillas es #243, It''s es #39, #hashtag es texto',
    Dfm.Contains('    Caption = ''Acci''#243''n''') and Dfm.Contains('    Caption = ''It''#39''s''') and
    Dfm.Contains('    Hint = ''#hashtag''') and not Dfm.Contains('ó'), Dice([Copy(R, 1, 200), Cola(Dfm, 500)]));
  // R5
  Antes := BytesDe(Rdfm);
  var Casos: TArray<TArray<string>> := [['Button1', 'Align', '2'], ['Button1', 'Align', '''alClient'''], ['Button1', 'Anchors', '3'],
    ['Button1', 'Anchors', '[akLeft,]'], ['Label1', 'Font.Style', '''fsBold'''], ['Label1', 'Color', '$FFFF0000']];
  var Negados := 0;
  for var Caso in Casos do
  begin
    var X := Dsg(['command', 'set', 'path', Rdfm, 'component', Caso[0], 'prop', Caso[1], 'value', Caso[2]]);
    if not J(X)['set'].Hay and (Abre(X, SR_DESIGNER_SET_TIPO_FMT) or Abre(X, SR_DESIGNER_SET_INVALIDO_FMT) or
      Abre(X, SR_DESIGNER_SET_GRAMATICA_FMT)) then
      Inc(Negados);
  end;
  Check('R5 lo que el cargador no lee se niega (Align=2, un enumerado entre comillas, Anchors=3, [akLeft,], fsBold ' +
      'suelto, un TColor de mas de 32 bits) y no se escribe nada',
    (Negados = Length(Casos)) and (BytesDe(Rdfm) = Antes));
  // 1.20.1: un elemento que no es del conjunto dice los que si, como un enumerado (Hermes/Flash, 17-oct:
  // Font.Style=[Underline] obligaba a saber fsUnderline de memoria)
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Font.Style', 'value', '[Underline]']);
  Check('R5 ...[Underline] en un TFontStyles: negado con sus elementos (fsUnderline entre ellos), nada escrito',
    not J(R)['set'].Hay and R.Contains('Underline') and R.Contains('is not an element of TFontStyles; valid:') and
    R.Contains('fsUnderline') and (BytesDe(Rdfm) = Antes), Copy(R, 1, 400));
  // un numero que no cabe en su tipo: 1E400 en un TDate (Double), que el servidor no llega a leer, se escribia tal cual
  // (segunda revision)
  Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TDateTimePicker']);
  Antes := BytesDe(Rdfm);
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'DateTimePicker1', 'prop', 'Date', 'value', '1E400']);
  Check('R5 ...1E400 en un TDate (un Double): no cabe, nada escrito', Abre(R, SR_DESIGNER_SET_TIPO_FMT) and
    R.Contains('a number its type holds') and (BytesDe(Rdfm) = Antes), Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'Font', 'value', 'x']);
  Check('R5 ...Font, un objeto que el componente guarda, no toma valor: sus subpropiedades, nada escrito',
    not J(R)['set'].Hay and R.Contains('no value of its own') and (BytesDe(Rdfm) = Antes), Copy(R, 1, 300));
  // R6
  Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TEdit']);
  Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'FocusControl', 'value', 'Edit1']);
  Check('R6 (de partida) Label1.FocusControl = Edit1 escrito', TalCual(Rdfm).Contains('    FocusControl = Edit1'));
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'FocusControl', 'value', 'nil']);
  Check('R6 nil en una referencia la quita (lo que escribe el IDE): ni la linea ni un DSGN-098', J(R)['removed'].Si and
    not TalCual(Rdfm).Contains('FocusControl'), Copy(R, 1, 300));
  Antes := BytesDe(Rdfm);
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Label1', 'prop', 'FocusControl', 'value', 'nil']);
  Check('R6 ...otra vez nil, sin linea que quitar: DSGN-112 (nada cambiado), no un removed',
    Abre(R, SN_DESIGNER_NADA_QUE_QUITAR_FMT) and (BytesDe(Rdfm) = Antes), Copy(R, 1, 300));
  // R7
  Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TMemo']);
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'Memo1', 'prop', 'Lines', 'value', '''hola''']);
  Check('R7 una TStrings (Memo1.Lines) se escribe con delphi_edit: DSGN-109, no "un componente"',
    Abre(R, SR_DESIGNER_SET_LISTA_FMT), Copy(R, 1, 300));
  // R8
  Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TPageControl']);
  Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TGroupBox']);
  R1 := Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TButton', 'parent', 'PageControl1']);
  R2 := Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TButton', 'parent', 'Button1']);
  var R3 := Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TCheckBox', 'parent', 'GroupBox1']);
  Check('R8 csAcceptsControls del constructor: un TPageControl y un TButton no son padre (DSGN-080), un TGroupBox si',
    Abre(R1, SR_DESIGNER_PADRE_VCL_FMT) and Abre(R2, SR_DESIGNER_PADRE_VCL_FMT) and (J(R3)['parent'].Txt = 'GroupBox1'),
    Dice([Copy(R1, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200)]));
  CompilaYCuadra('R8', Rproj, Rdfm);
  // R9 un frame en linea con su LblAviso, y el form con un LblAviso propio: los nombres del frame no son del form (el fixup de
  // TReader resuelve en el form)
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarcoRev', 'formname', 'MarcoRev', 'project', Rdpr]);
  var Mrdfm := Rdir + '\UMarcoRev.dfm';
  Dsg(['command', 'insert', 'path', Mrdfm, 'classname', 'TLabel', 'component', 'LblAviso']);
  Guarda(Rdfm, TRegEx.Replace(TalCual(Rdfm), '\r\nend\r\n$',
    #13#10'  inline MarcoRev1: TMarcoRev'#13#10'    Left = 300'#13#10'    Top = 10'#13#10'    Width = 150'#13#10'    ' +
        'Height = 40'#13#10'    TabOrder = 9'#13#10'    inherited LblAviso: TLabel'#13#10'      Caption = ''Del ' +
        'frame'''#13#10'    end'#13#10'  end'#13#10'end'#13#10));
  Guarda(Rpas, TalCual(Rpas).Replace('    Lbl2: TCheckBox;'#13#10,
    '    Lbl2: TCheckBox;'#13#10'    MarcoRev1: TMarcoRev;'#13#10));
  Llama('delphi_edit', ['path', Rpas, 'adduses', 'UMarcoRev', 'section', 'interface']);
  R := Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TLabel', 'component', 'LblAviso']);
  Check('R9 un LblAviso del FORM aunque el frame en linea tenga el suyo', J(R)['inserted'].Txt = 'LblAviso', Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'LblAviso', 'prop', 'Caption', 'value', 'Del form']);
  Dfm := TalCual(Rdfm);
  Check('R9 ...set va al del form, y el del frame se queda', Dfm.Contains('    Caption = ''Del form''') and
    Dfm.Contains('      Caption = ''Del frame'''), Dice([Copy(R, 1, 200), Cola(Dfm, 600)]));
  R := Dsg(['command', 'delete', 'path', Rdfm, 'component', 'LblAviso']);
  Dfm := TalCual(Rdfm);
  Check('R9 ...delete borra el del form, y la redefinicion dentro del frame sigue', (J(R)['deleted'].Txt = 'LblAviso') and
    not Dfm.Contains('Del form') and Dfm.Contains('inherited LblAviso: TLabel'), Dice([Copy(R, 1, 300), Cola(Dfm, 400)]));
  CompilaYCuadra('R9', Rproj, Rdfm);
  // R10
  Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatosRev', 'project', Rdpr]);
  R := Dsg(['command', 'insert', 'path', Rdir + '\UDatosRev.dfm', 'classname', 'TButton']);
  Check('R10 un control en un data module: DSGN-080 (entraba)', Abre(R, SR_DESIGNER_PADRE_VCL_FMT), Copy(R, 1, 300));
  // R11
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UBaseRev', 'formname', 'FormBaseRev', 'project', Rdpr]);
  var Hrdfm := Guarda(Rdir + '\UHijaRev.dfm', 'inherited FormHijaRev: TFormHijaRev'#13#10'  Caption = ' +
      '''FormHijaRev'''#13#10'end'#13#10);
  Guarda(Rdir + '\UHijaRev.pas', 'unit UHijaRev;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, ' +
      'UBaseRev;'#13#10#13#10'type'#13#10'  TFormHijaRev = class(TFormBaseRev)'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  R := Dsg(['command', 'set', 'path', Hrdfm, 'component', 'FormHijaRev', 'prop', 'Caption', 'value', 'Hija']);
  Check('R11 la raiz de una form que hereda de una base de OTRA unidad de la carpeta: set entra (era DSGN-082)',
    (J(R)['set'].Txt = 'FormHijaRev.Caption') and TalCual(Hrdfm).Contains('  Caption = ''Hija'''), Copy(R, 1, 300));
  // 3.2 de la 1.18.0: un componente de la BASE que la hija no cambia no esta en el .dfm de la hija ni en su clase, y el nombre
  // se daba por libre: el form saltaba EComponentError al crearse
  Dsg(['command', 'insert', 'path', Rdir + '\UBaseRev.dfm', 'classname', 'TButton']);
  R := Dsg(['command', 'insert', 'path', Hrdfm, 'classname', 'TButton']);
  Check('R11b insert en un form heredado: no toma el nombre de un componente de su base (Button1)',
    J(R)['inserted'].Txt = 'Button2', Copy(R, 1, 300));
  R := Dsg(['command', 'set', 'path', Hrdfm, 'component', 'Button2', 'prop', 'Name', 'value', 'Button1']);
  Check('R11b ...ni se renombra a el: DSGN-096 dice que lo hereda de TFormBaseRev',
    Abre(R, SR_DESIGNER_NOMBRE_OCUPADO_FMT) and R.Contains('TFormBaseRev'), Copy(R, 1, 300));
  // R12
  Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TLayout', 'component', 'Client']);
  Dsg(['command', 'insert', 'path', Ffmx, 'classname', 'TRectangle', 'component', 'Fondo']);
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Fondo', 'prop', 'Align', 'value', 'Client']);
  Check('R12 FMX: Align = Client (un enumerado sin prefijo) con un componente llamado Client',
    TalCual(Ffmx).Contains('    Align = Client'), Copy(R, 1, 300));
  // el renombrado pasa por el mismo juez: Client -> Cliente no toca el Align
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Client', 'prop', 'Name', 'value', 'Cliente']);
  Fmx := TalCual(Ffmx);
  Check('R12 ...renombrar Client tampoco lo toca: el bloque cambia y el Align de Fondo sigue en Client',
    (J(R)['renamed'].Txt = 'Client') and Fmx.Contains('object Cliente: TLayout') and Fmx.Contains('    Align = Client') and
    not Fmx.Contains('Align = Cliente'), Dice([Copy(R, 1, 300), Cola(Fmx, 400)]));
  R := Dsg(['command', 'delete', 'path', Ffmx, 'component', 'Cliente']);
  Check('R12 ...borrar Cliente no se lleva el Align de Fondo: no es una referencia (lo dice la tabla)',
    (J(R)['deleted'].Txt = 'Cliente') and TalCual(Ffmx).Contains('    Align = Client') and
    not (J(R)['referencesRemoved'].Algo), Copy(R, 1, 400));
  // R13 TAlphaColor: una lista ABIERTA, con lo que su IdentTo lee de verdad, sacado de su fuente (generacion 12): las tres
  // formas que cargan entran sin aviso, y lo demas se niega - 'Rojo' se escribia callado y el form no abria (segunda revision
  // de la 1.17.0). claRde y no claRedd: la parecida no puede estar ya en el valor (un check que no podia fallar) (1.22.1)
  // escrito como lo guarda el IDE, por su nombre: storedAs lo dice
  var Filas1: TArray<TArray<string>> := [
    ['claRed', 'claRed'],
    ['clRed', 'claRed'],
    ['xFF00FF00', 'claLime']];
  for var Fila in Filas1 do
  begin
    var V := Fila[0];
    var Guardado := Fila[1];
    R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Fondo', 'prop', 'Fill.Color', 'value', V]);
    Check(Format('R13 TAlphaColor %s: lo carga IdentToAlphaColor, sin aviso, y se escribe como lo guarda el IDE', [V]),
      (J(R)['set'].Txt = 'Fondo.Fill.Color') and not J(R).Trae('warning') and
      TalCual(Ffmx).Contains(Format('    Fill.Color = %s', [Guardado])) and
      (J(R)['storedAs'].Txt = IfThen((V = Guardado), '', Guardado)), Copy(R, 1, 300));
  end;
  Antes := BytesDe(Ffmx);
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Fondo', 'prop', 'Fill.Color', 'value', 'Rojo']);
  Check('R13 ...Rojo no lo carga: se niega (y dice que formas toma), nada escrito', Abre(R, SR_DESIGNER_SET_TIPO_FMT) and
    R.Contains('keeps the form from opening') and R.Contains('xFF00FF00') and (BytesDe(Ffmx) = Antes), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', Ffmx, 'component', 'Fondo', 'prop', 'Fill.Color', 'value', 'claRde']);
  Check('R13 ...claRde tampoco: se niega con la parecida (Did you mean claRed?)', Abre(R, SR_DESIGNER_SET_TIPO_FMT) and
    R.Contains(Format(SF_DESIGNER_QUIZAS_FMT, ['claRed'])) and (BytesDe(Ffmx) = Antes), Copy(R, 1, 400));
  CompilaYCuadra('R13', Fproj, Ffmx);
  // R14
  R := Llama('delphi_help', ['command', 'tasks']);
  Check('R14 el mapa de delphi_help nombra preview e insert / set / delete', R.Contains('delphi_designer preview') and
    R.Contains('delphi_designer insert / set'), Copy(R, 1, 200));
  // R15 las salidas cuando insert no puede: a mano, y dicho como con TImageList: el ejemplo del mensaje es un TTimer fijo, y
  // un check que buscaba 'object Timer1' no podia fallar (segunda revision de la 1.17.0)
  Antes := BytesDe(Rdfm);
  // (1.32.0: un no visual ya lo pone insert; la salida a mano sigue para una clase que la tabla no tiene)
  R := Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TNoEstaEnLaTabla']);
  Check('R15 una clase que la tabla no tiene: DSGN-015 y como ponerla a mano (bloque, campo, uses con ' +
      'section=interface, check-binding), nada escrito', Abre(R, SR_DESIGNER_CLASS_FMT) and
    R.Contains('section=interface') and R.Contains('check-binding') and (BytesDe(Rdfm) = Antes), Copy(R, 1, 500));
  R := Dsg(['command', 'insert', 'path', Rdfm, 'classname', 'TFont']);
  Check('R15b una que no es un componente (TFont): DSGN-079, nada escrito', Abre(R, SR_DESIGNER_INSERT_NO_VISUAL_FMT) and
    R.Contains('TFont is neither a control') and (BytesDe(Rdfm) = Antes), Copy(R, 1, 400));
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'URamas', 'formname', 'FormRamas', 'project', Rdpr]);
  var Ramdfm := Rdir + '\URamas.dfm';
  var Rampas := Rdir + '\URamas.pas';
  Pas := TalCual(Rampas);
  M := TRegEx.Match(Pas, 'uses\r\n(.*?);\r\n', [roSingleLine]);
  var LaLista: string;
  if M.Success then
    LaLista := M.Groups[1].Value
  else
    LaLista := '';
  Guarda(Rampas, (if M.Success then Copy(Pas, 1, M.Index - 1) + 'uses'#13#10'{$IFDEF MSWINDOWS}'#13#10 + LaLista +
    ';'#13#10'{$ELSE}'#13#10 + LaLista + ';'#13#10'{$ENDIF}'#13#10 + Pas.Substring(M.Index - 1 + M.Length) else Pas));
  AntesDfm := BytesDe(Ramdfm);
  AntesPas := BytesDe(Rampas);
  R := Dsg(['command', 'insert', 'path', Ramdfm, 'classname', 'TButton']);
  Check('R15 un uses partido en ramas sin la unidad: USES-001 y que hacer (anadirla a mano y repetir), nada escrito',
    Abre(R, SR_USES_EN_RAMAS_FMT) and R.Contains('Vcl.StdCtrls') and R.Contains('repeat the insert') and
    (BytesDe(Ramdfm) = AntesDfm) and (BytesDe(Rampas) = AntesPas), Copy(R, 1, 500));
  Guarda(Rampas, TalCual(Rampas).Replace(LaLista + ';', LaLista + ', Vcl.StdCtrls;'));
  R := Dsg(['command', 'insert', 'path', Ramdfm, 'classname', 'TButton']);
  Check('R15 ...con la unidad en las ramas, el insert entra y no la vuelve a poner', (J(R)['inserted'].Txt = 'Button1') and
    not (J(R)['usesAdded'].Algo) and (Veces('Vcl.StdCtrls', TalCual(Rampas)) = 2), Copy(R, 1, 400));
  CompilaYCuadra('R15', Rproj, Ramdfm);
  // R16 una propiedad de tipo INTERFAZ (TFDBatchMove.Reader: IFDBatchMoveReader) tambien es una referencia: el renombrado la
  // sigue y el delete la quita (revision de la 1.17.0: el juez solo miraba las clases)
  Guarda(Rdfm, TRegEx.Replace(TalCual(Rdfm), '\r\nend\r\n$',
    #13#10'  object FDBatchMove1: TFDBatchMove'#13#10'    Reader = FDBatchMoveTextReader1'#13#10'    Left = 400'#13#10' ' +
        '   Top = 200'#13#10'  end'#13#10'  object FDBatchMoveTextReader1: TFDBatchMoveTextReader'#13#10'    Left = ' +
        '440'#13#10'    Top = 200'#13#10'  end'#13#10'end'#13#10));
  Guarda(Rpas, TalCual(Rpas).Replace('    Lbl2: TCheckBox;'#13#10,
    '    Lbl2: TCheckBox;'#13#10'    FDBatchMove1: TFDBatchMove;'#13#10'    FDBatchMoveTextReader1: ' +
        'TFDBatchMoveTextReader;'#13#10));
  Llama('delphi_edit', ['path', Rpas, 'adduses', 'FireDAC.Comp.BatchMove;FireDAC.Comp.BatchMove.Text', 'section', 'interface']);
  CompilaYCuadra('R16 (de partida)', Rproj, Rdfm);
  R := Dsg(['command', 'set', 'path', Rdfm, 'component', 'FDBatchMoveTextReader1', 'prop', 'Name', 'value', 'LectorTxt']);
  Dfm := TalCual(Rdfm);
  Check('R16 renombrar el lector reescribe la referencia de tipo interfaz: Reader = LectorTxt',
    (J(R)['renamed'].Txt = 'FDBatchMoveTextReader1') and Dfm.Contains('    Reader = LectorTxt') and
    not (Dfm + TalCual(Rpas)).Contains('FDBatchMoveTextReader1'), Dice([Copy(R, 1, 300), Cola(Dfm, 400)]));
  CompilaYCuadra('R16', Rproj, Rdfm);
  R := Dsg(['command', 'delete', 'path', Rdfm, 'component', 'LectorTxt']);
  Dfm := TalCual(Rdfm);
  Check('R16 ...y borrarlo quita la linea Reader del que lo usaba (con el campo)', (J(R)['deleted'].Txt = 'LectorTxt') and
    Alguno(J(R)['referencesRemoved'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('Reader = LectorTxt');
end) and not Dfm.Contains('Reader =') and Dfm.Contains('object FDBatchMove1: TFDBatchMove') and
  not TalCual(Rpas).Contains('LectorTxt'), Dice([Copy(R, 1, 400), Cola(Dfm, 300)]));
  CompilaYCuadra('R16b', Rproj, Rdfm);
  // R17 un nombre con acento: solo con el form en UTF-8 con BOM (TParser lee en ANSI un form sin el, y en ANSI no hay letra
  // alta en un nombre) y la unidad con BOM o en CP1252 (dcc lee en ANSI un fuente sin BOM). Sin el, el proyecto dejaba de
  // compilar (RLINK32) diciendo OK, y la codificacion de un fichero no se cambia de paso: DSGN-111 (segunda revision de la
  // 1.17.0)
  var BOM_2 := #$EF#$BB#$BF;
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UAcento', 'formname', 'FormAcento', 'project', Rdpr]);
  var Acdfm := Rdir + '\UAcento.dfm';
  var Acpas := Rdir + '\UAcento.pas';
  // (de partida) la unidad, lo que pide el IDE de esta maquina para un fuente nuevo (su DefaultFileFilter, el juez del
  // servidor: mc.ide_prefiere_utf8): con BOM en UTF-8, sin el en ANSI. Era el BOM dado por hecho. Y el form, todo ASCII, SIN
  // BOM: como lo guarda el escritor del IDE (O1 de la 1.34; test_form_sin_bom_134)
  var Utf8 := PrefiereUtf8;
  // (existe y es ASCII: la ausencia del BOM sola pasaba con b'' de un form que no se creo; B10 del revisor de baterias de la
  // 1.34)
  Check(Format('R17 (de partida) la unidad recien creada %s (lo que pide el IDE de esta maquina) y el form, en ASCII, ' +
      'sin BOM (como lo guarda el IDE)', [IfThen(Utf8, 'lleva BOM', 'no lleva BOM')]), (BytesDe(Acdfm) <> '') and
    not TRegEx.IsMatch(BytesDe(Acdfm), '[^\x00-\x7F]') and not BytesDe(Acdfm).StartsWith(BOM_2) and
    (BytesDe(Acpas).StartsWith(BOM_2) = Utf8), Dice([Copy(BytesDe(Acdfm), 1, 3), Copy(BytesDe(Acpas), 1, 3)]));
  // (revisor de baterias de la 1.27) el BOM se quita SI esta: con un IDE en ANSI el creador no lo pone y [3:] cortaba el
  // principio del form (y de la unidad, abajo) leido ANTES: open('wb') lo vacia
  var SinBom := BytesDe(Acdfm);
  if SinBom.StartsWith(BOM_2) then
    SinBom := SinBom.Substring(3)
  else
    SinBom := SinBom;
  // (T6 del cierre de la 1.34) un form SOLO ASCII sin BOM ya no tiene codificacion que respetar: un nombre con acento lo pasa
  // a UTF-8 con BOM, lo que pide DSGN-111 (test_cierre_134). Uno que YA la tiene - un byte ANSI de un form antiguo, aqui un
  // Hint escrito en la ANSI - no se cambia de paso: DSGN-111 sigue
  EscribeCrudo(Acdfm, StringReplace(SinBom, #13#10, #13#10'  Hint = ''Dirección'''#13#10, []));
  AntesDfm := BytesDe(Acdfm);
  AntesPas := BytesDe(Acpas);
  R := Dsg(['command', 'insert', 'path', Acdfm, 'classname', 'TLabel', 'component', 'LblDirección']);
  Check('R17 un nombre con acento en un form sin BOM y en ANSI (un byte alto): DSGN-111 nombrando el form, y nada escrito',
    Abre(R, SR_DESIGNER_NOMBRE_SIN_BOM_FMT) and R.Contains('UAcento.dfm') and (BytesDe(Acdfm) = AntesDfm) and
    (BytesDe(Acpas) = AntesPas), Copy(R, 1, 300));
  EscribeCrudo(Acdfm, BOM_2 + SinBom);
  EscribeCrudo(Acpas, (if AntesPas.StartsWith(BOM_2) then AntesPas.Substring(3) else AntesPas));
  R := Dsg(['command', 'insert', 'path', Acdfm, 'classname', 'TButton']);
  Check('R17 ...un nombre ASCII entra igual con la unidad sin BOM', J(R)['inserted'].Txt = 'Button1', Copy(R, 1, 300));
  // una unidad SOLO ASCII no tiene codificacion que respetar: el nombre la elige, como el IDE al guardar -CP1252 si cabe, que
  // dcc lee- (4.1 de la 1.18.0). DSGN-111 la negaba por la preferencia del IDE (revisor propio de la 4.1, 9-oct-2026: una
  // segunda copia de la regla del escritor) (lo de aqui abajo es de la 1252: la o con tilde cabe en la ANSI, y la unidad que
  // se deja en UTF-8 sin BOM se lee de sus bytes CP1252)
  if EnLa1252('R17 un nombre con acento en una unidad ANSI') then
  begin
    R := Dsg(['command', 'set', 'path', Acdfm, 'component', 'Button1', 'prop', 'Name', 'value', 'BtnAcción']);
    Pas := BytesDe(Acpas);
    Check('R17 ...el renombrado a uno con acento con la unidad SOLO ASCII y sin BOM entra: la unidad pasa a CP1252 sin ' +
        'BOM, como la guarda el IDE (DSGN-111 lo negaba)', (J(R)['renamed'].Txt = 'Button1') and not Pas.StartsWith(BOM_2) and
      Pas.Contains(AAnsi('BtnAcción')), Dice([Copy(R, 1, 300), Copy(Pas, 1, 60)]));
    CompilaYCuadra('R17a', Rproj, Acdfm);
    // una unidad que YA tiene su codificacion en UTF-8 SIN BOM (acentos ya escritos asi, que dcc lee en ANSI): un nombre con
    // acento no entra sin cambiarla
    EscribeCrudo(Acpas, AUtf8(DeAnsi(Pas)));
    AntesDfm := BytesDe(Acdfm);
    AntesPas := BytesDe(Acpas);
    R := Dsg(['command', 'insert', 'path', Acdfm, 'classname', 'TLabel', 'component', 'LblDirección']);
    Check('R17 ...con la unidad en UTF-8 sin BOM y ya con acentos: DSGN-111 nombrando la unidad, nada escrito',
      Abre(R, SR_DESIGNER_NOMBRE_SIN_BOM_FMT) and R.Contains('UAcento.pas') and (BytesDe(Acdfm) = AntesDfm) and
      (BytesDe(Acpas) = AntesPas), Copy(R, 1, 300));
    EscribeCrudo(Acpas, BOM_2 + AntesPas);
    R := Dsg(['command', 'insert', 'path', Acdfm, 'classname', 'TLabel', 'component', 'LblDirección']);
    Check('R17 ...con los dos con BOM, entra (y los dos siguen con BOM)', (J(R)['inserted'].Txt = 'LblDirección') and
      BytesDe(Acdfm).StartsWith(BOM_2) and BytesDe(Acpas).StartsWith(BOM_2), Copy(R, 1, 300));
    CompilaYCuadra('R17', Rproj, Acdfm);
    RectDe(Rect, Nada1, Acdfm, 'LblDirección');
    Check('R17 ...y preview lo encuentra por su nombre con acento', Rect.Algo and Rect.Txt.StartsWith('10,10,'), Rect.Txt);
  end;
  // =================================================================== X1
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UOtra', 'project', Vdir + '\EdVcl.dpr']);
  var Otra := Vdir + '\UOtra.dfm';
  Dsg(['command', 'to-binary', 'path', Otra]);
  R := Dsg(['command', 'insert', 'path', Otra, 'classname', 'TButton']);
  Check('X1 un .dfm binario: DSGN-075 (a texto primero)', Abre(R, SR_DESIGNER_EDIT_BINARIO_FMT), Copy(R, 1, 300));
  var Suelto := Guarda(Jaula + '\Suelto.dfm', 'object Suelto: TSuelto'#13#10'end'#13#10);
  R := Dsg(['command', 'insert', 'path', Suelto, 'classname', 'TButton']);
  Check('X1 un form sin su unidad: DSGN-076', Abre(R, SR_DESIGNER_EDIT_SIN_UNIDAD_FMT), Copy(R, 1, 300));
  var Hdfm := Guarda(Jaula + '\UHija.dfm', 'inherited FormHija: TFormHija'#13#10'  inherited Boton: TButton'#13#10'  ' +
      'end'#13#10'  inline Marco1: TMarco'#13#10'    inherited Dentro: TButton'#13#10'    end'#13#10'    object Nuevo: ' +
      'TButton'#13#10'    end'#13#10'  end'#13#10'end'#13#10);
  Guarda(Jaula + '\UHija.pas', 'unit UHija;'#13#10'interface'#13#10'uses UBase, UMarco;'#13#10'type'#13#10'  TFormHija ' +
      '= class(TFormBase)'#13#10'    Marco1: TMarco;'#13#10'  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.'#13#10);
  R := Dsg(['command', 'delete', 'path', Hdfm, 'component', 'Boton']);
  Check('X1 un componente heredado: DSGN-084', Abre(R, SR_DESIGNER_HEREDADO_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'delete', 'path', Hdfm, 'component', 'Marco1.Nuevo']);
  Check('X1 un componente de un frame en linea: DSGN-083', Abre(R, SR_DESIGNER_DENTRO_DE_INLINE_FMT), Copy(R, 1, 300));
  // a secas no es del form (su FindComponent): no esta, y la negativa da su ruta (1.22.2)
  R := Dsg(['command', 'delete', 'path', Hdfm, 'component', 'Nuevo']);
  Check('X1 ...y a secas: DSGN-078 con su ruta', Abre(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and R.Contains('Marco1.Nuevo'),
    Copy(R, 1, 300));
  R := Dsg(['command', 'delete', 'path', Hdfm, 'component', 'FormHija']);
  Check('X1 el form mismo: DSGN-085', Abre(R, SR_DESIGNER_RAIZ_FMT), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm]);
  Check('X1 insert sin classname: DSGN-003', Abre(R, SR_DESIGNER_NEED_CLASS), Copy(R, 1, 300));
  R := Dsg(['command', 'delete', 'path', Vdfm]);
  Check('X1 delete sin component: DSGN-006', Abre(R, SR_DESIGNER_NEED_COMPONENT), Copy(R, 1, 300));
  R := Dsg(['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'value', 'x']);
  Check('X1 un parametro que no va con el comando: DSGN-047', Abre(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
  var Fdfm := Guarda(Fuera + '\Fuera.dfm', 'object Fuera: TFuera'#13#10'end'#13#10);
  Guarda(Fuera + '\Fuera.pas', 'unit Fuera;'#13#10'interface'#13#10'type'#13#10'  TFuera = class(TForm)'#13#10'  ' +
      'end;'#13#10'implementation'#13#10'end.'#13#10);
  Antes := BytesDe(Fdfm);
  R := Dsg(['command', 'insert', 'path', Fdfm, 'classname', 'TButton']);
  // la negativa de la JAULA, no una cualquiera (un parametro renombrado, la tabla, la unidad): revisor de baterias,
  // 18-oct-2026
  Check('X1 un form fuera de la jaula: rechazado por la jaula, y no se toca', Es(R, SR_JAIL_FMT) and (BytesDe(Fdfm) = Antes),
    Copy(R, 1, 300));
  // X1: credencial de solo lectura
  var Ro: TCliente := Arranca(['--readonly'], 300, '', '', 'designer-edit-ro');
  Antes := BytesDe(Vdfm);
  R := Ro.Call('delphi_designer', ['command', 'insert', 'path', Vdfm, 'classname', 'TButton'], 120);
  R2 := Ro.Call('delphi_designer', ['command', 'delete', 'path', Vdfm, 'component', 'Label1'], 120);
  R3 := Ro.Call('delphi_designer', ['command', 'set', 'path', Vdfm, 'component', 'Label1', 'prop', 'Caption', 'value', 'x'],
    120);
  // con SU codigo (READ-002), no un rechazado cualquiera: otro motivo de rechazo tambien pasaba (revision de la 1.17.0)
  Check('X1 en solo lectura insert, set y delete se niegan con READ-002, y el form no cambia',
    Todos([R, R2, R3], function(const X: string): Boolean
begin
  Result := Rechazado(X) and Es(X, SR_READ_ONLY_FMT);
end) and (BytesDe(Vdfm) = Antes), Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200)]));
  R := Ro.Call('delphi_designer', ['command', 'tree', 'path', Vdfm], 120);
  Check('X1 ...y leerlo si', not Fallo(R) and R.Contains('Label1'), Copy(R, 1, 200));
end;

initialization
  Apunta('designer_edit', 'designer edit', TDesignerEdit);

end.
