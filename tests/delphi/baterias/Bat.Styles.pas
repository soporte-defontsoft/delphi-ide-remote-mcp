unit Bat.Styles;

{ E2E battery for v0.43.0-beta - delphi_styles (FMX styles by StyleName):
  view / get / set / clone / lint / build over a copy of a REAL style pipeline
  (a text .style with 200+ styles, a Tokens.ini, an .rc), plus the refusals
  and the new `pattern` of delphi_search.

  Needs DelphiStyleConvert.exe next to the server exe (built from
  src/StyleConvert/DelphiStyleConvert.dproj) for build and for the platform default names.

  De tests\python\test_styles.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Lsp.Texts;

{$TEXTBLOCK LF}

const
  STYLE = '''
    object TStyleContainer
      object TStyleDescription
        StyleName = 'Description'
        Title = 'Battery'
        Version = '1.0'
      end
      object TLayout
        StyleName = 'formheader'
        Size.Width = 200.000000000000000000
        Size.Height = 44.000000000000000000
        Visible = False
        object TRectangle
          StyleName = 'background'
          Align = Contents
          Fill.Color = xFFF6ECDB
          Stroke.Kind = None
          object TRectangle
            Align = Bottom
            Fill.Color = xFFD0BA8E
            Size.Height = 1.000000000000000000
          end
        end
        object TText
          StyleName = 'text'
          Align = Client
          TextSettings.Font.Size = 14.000000000000000000
          Text = 'cabecera'
        end
      end
      object TLayout
        StyleName = 'cardstyle'
        Size.Width = 100.000000000000000000
        object TRectangle
          StyleName = 'background'
          Fill.Gradient.Points = <
            item
              Color = xFFFFFFFF
              Offset = 0.000000000000000000
            end
            item
              Color = xFFEEEEEE
              Offset = 1.000000000000000000
            end>
          Fill.Color = xFFFFFFFF
        end
        object TPath
          StyleName = 'icon'
          Data.Path = {
            0100000000000000000000000000000000000000}
          Fill.Color = xFF000000
        end
      end
      object TLayout
        StyleName = 'duplicado'
        Visible = False
      end
      object TLayout
        StyleName = 'duplicado'
        Visible = True
      end
    end

    ''';
  MALO = '''
    object TStyleContainer
      object TLayout
        StyleName = 'capa'
        Fill.Color = xFF00AA55
      end
      object TRectangle
        StyleName = 'rect'
        Fill.Color = red
      end
      object TBorder
        StyleName = 'borde'
        object TText
          Text = 'dentro'
        end
      end
    end

    ''';

type
  TStyles = class(TPrueba)
  strict private
    function Spawn(const ExtraEnv: TArray<string> = nil): TCliente;
    function TrasEtiqueta(T: string): string;
    function Rd(const P: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStyles.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TStyles.Spawn(const ExtraEnv: TArray<string> = nil): TCliente;
begin
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Base];
  Env := Env + ExtraEnv;
  Result := Arranca(Env);
end;

{ El mensaje sin la etiqueta que lo abre: set dice CAMBIADA/ANADIDA justo detras de ella (el verbo es SF_STYLE_*, sin etiqueta propia). }
function TStyles.TrasEtiqueta(T: string): string;
begin
  Result := TRegEx.Replace(T.TrimLeft, '\A\[[A-Z]{2,6}-\d{3}(?: (?:DENIED|NOT_FOUND|INVALID_PARAM|INTERNAL))?\]', '').TrimLeft;
end;

function TStyles.Rd(const P: string): string;
begin
  Result := SinMarca(DeUtf8(Crudo(P)));
end;

procedure TStyles.Mide;
begin
  // su propia copia del servidor, y A SU LADO el conversor de estilos, que es donde lo busca (sin el, build contesta "falta
  // DelphiStyleConvert.exe")
  var STY := Base + '\Styles';
  var PRJ := Base + '\codigofuente';
  CreaCarpeta(STY);
  CreaCarpeta(PRJ);
  // a small but realistic style file (the shapes seen in a real export)
  Escribe(STY + '\Battery.style', STYLE);
  Escribe(STY + '\Battery.Tokens.ini', Crlf('''
    [clasico]
    bg=xFF000000
    accent=xFF111111

    [oscuro]
    bg=xFF222222

    '''));
  Escribe(STY + '\Battery.Estilos.rc', Crlf('BATTERY RCDATA "Battery.bin.style"'#10'OTRO RCDATA "NoExiste.bin.style"'#10));
  // un lookup con un #N (2.2 de la 1.18.0: la regex leia 'card' y lo daba por estilo que falta): es cardstyle, que existe
  // 1.20.1: un contenedor con el StyleName de un estilo (la confusion con StyleLookup, medida con Hermes) y otro con un
  // StyleName que no es de ningun estilo (el control: ese no se nombra)
  Escribe(PRJ + '\UMain.fmx', Crlf('''
    object FormMain: TFormMain
      object Panel1: TPanel
        StyleLookup = 'cardstyle'
      end
      object Button1: TButton
        StyleLookup = 'buttonstyle'
      end
      object Label1: TLabel
        StyleLookup = 'labelinventado'
      end
      object Panel2: TPanel
        StyleLookup = 'card'#115'tyle'
      end
      object Layout1: TLayout
        StyleName = 'cardstyle'
      end
      object Layout2: TLayout
        StyleName = 'minombre'
      end
    end

    '''));
  Escribe(PRJ + '\UMain.pas', Crlf('''
    unit UMain;
    interface
    implementation
    // NOTA: no usar Lbl.StyleLookup := 'comentado1' aqui
    { ni StyleLookup := 'comentado2' }
    (* StyleLookup := 'comentado3' *)
    procedure X;
    begin
      Btn.StyleLookup := 'formheader';
      Lbl.StyleLookup := 'otroinventado'; // StyleLookup := 'comentado4'
      Pnl.StyleLookup := 'form' + 'header';
    end;
    end.

    '''));
  // a binary style (signature only) to test the refusal
  EscribeCrudo(STY + '\Battery.bin.style', 'FMX_STYLE'#0#1#2 + StringOfChar(#0, 40));
  var Srv_: TCliente := Spawn;
  var S := STY + '\Battery.style';
  Writeln('== styles battery ==');
  // view
  var Sale := Llama('delphi_styles', ['path', S]);
  var D := TJson.Cargado(Sale);
  var Names := Cada(D.Debe('styles').Lista, function(const X: TJson): string
begin
  Result := X.Debe('style').Txt;
end);
  Check('view: 5 estilos de primer nivel', (D.Debe('count').Num = 5) and
    Iguales(Tajada(Names, 1, 3), ['formheader', 'cardstyle']), Junta(Names));
  Check('view: partes contadas (formheader=2)', LosQue(D.Debe('styles').Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('style').Txt = 'formheader');
end)[0].Debe('parts').Num = 2, D.Debe('styles').Txt);
  Check('view: lineas del estilo', LosQue(D.Debe('styles').Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('style').Txt = 'formheader');
end)[0].Debe('lines').Txt = '7-29', D.Debe('styles').Txt);
  Check('view: los nombres de las partes (A29 de la 1.36)',
    Iguales(LosQue(D.Debe('styles').Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('style').Txt = 'formheader');
end)[0]['partNames'].Textos, ['background', 'text']), D.Debe('styles').Txt);
  Check('view: colecciones <item> y binarios {...} no rompen el parseo',
    LosQue(D.Debe('styles').Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('style').Txt = 'cardstyle');
end)[0].Debe('parts').Num = 2, D.Debe('styles').Txt);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'view', 'filter', 'card']);
  Check('view: filter', TJson.Cargado(Sale).Debe('count').Num = 1, Copy(Sale, 1, 200));
  // get
  Sale := Llama('delphi_styles', ['path', S, 'command', 'get', 'style', 'formheader']);
  Check('get: bloque entero', Sale.StartsWith('formheader (TLayout) lines 7-29') and Sale.Contains('Text = ''cabecera'''),
    Copy(Sale, 1, 200));
  // (revision de la 1.13.0) como delphi_read: cada linea con su numero, tal cual (el gemelo del get de delphi_designer, el
  // mismo BlockText)
  Check('get: las lineas numeradas como delphi_read', TRegEx.Match(Sale, '(?m)^\s*\d+\|\s*Text = ''cabecera''').Success,
    Copy(Sale, 1, 400));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'get', 'style', 'formheader', 'child', 'background']);
  Check('get: parte por child', Sale.Contains('background (TRectangle)') and Sale.Contains('Fill.Color = xFFF6ECDB') and
    not Sale.Contains('cabecera'), Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'get', 'style', 'noexiste']);
  Check('get: estilo inexistente rechazado con pista', Rechazado(Sale) and Sale.Contains('command=view'), Sale);
  // set
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'background', 'prop',
    'Fill.Color', 'value', 'xFF112233']);
  Check('set: CAMBIADA', Abre(Sale, SN_STYLES_PROP_SET_FMT) and TrasEtiqueta(Sale).StartsWith(SF_STYLE_CAMBIADA),
    Copy(Sale, 1, 200));
  var Txt := Rd(S);
  Check('set: valor en disco con la indentacion original', Txt.Contains('      Fill.Color = xFF112233') and
    not Txt.Contains('xFFF6ECDB'), Txt);
  // lo que FMX ignoraria al cargar el estilo se niega, con SU mensaje: pasaba el parser del IDE y salia del .bin.style sin
  // ello, con ok:true (Hermes, completo de la 1.20.1). El juez es su lector (el conversor, check)
  var AntesFmx := Rd(S);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Fill.Color', 'value',
    'xFF00AA55']);
  Check('set: Fill.Color en un TLayout (no lo publica): STYLE-050 con el mensaje de FMX, sin escribir', Rechazado(Sale) and
    Abre(Sale, SR_STYLES_FMX_LO_IGNORARIA_FMT) and Sale.Contains('TLayout.Fill.Color') and (Rd(S) = AntesFmx),
    Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'background', 'prop',
    'Fill.Color', 'value', 'red']);
  Check('set: un valor que FMX no lee (Fill.Color = red): STYLE-050, sin escribir', Rechazado(Sale) and
    Abre(Sale, SR_STYLES_FMX_LO_IGNORARIA_FMT) and Sale.Contains('Invalid property value') and (Rd(S) = AntesFmx),
    Copy(Sale, 1, 300));
  // ...y uno con el que FMX ni siquiera puede CARGAR el estilo: su lector lanza (no lo ignora). TextSettings.FontColor =
  // $FFFF0000 pasaba set y lint, y solo build lo negaba con un EReadError (Hermes, test completo de la 1.21.0): STYLE-053, sin
  // escribir
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop',
    'TextSettings.FontColor', 'value', '$FFFF0000']);
  Check('set: un valor con el que FMX no puede cargar el estilo ($FFFF0000 en un color): STYLE-053, sin escribir',
    Rechazado(Sale) and Abre(Sale, SR_STYLES_FMX_NO_CARGARIA_FMT) and Sale.Contains('EReadError') and (Rd(S) = AntesFmx),
    Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop',
    'TextSettings.FontColor', 'value', 'xFFFF0000']);
  // ...y se guarda como lo escribe el escritor de FMX, el del IDE: un color con nombre, por su nombre (V141 de la 1.23.1;
  // designer set hace lo mismo, DSGN-166)
  Check('set: ...el mismo color como lo escribe el fichero (xFFFF0000) entra, guardado como el escritor de FMX (claRed)',
    not Fallo(Sale) and Rd(S).Contains('TextSettings.FontColor = claRed') and Es(Sale, SN_STYLES_GUARDADA_COMO_FMT),
    Copy(Sale, 1, 300));
  Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop',
    'TextSettings.FontColor', 'delete', True]);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Opacity', 'value',
    '0.500000000000000000']);
  Check('set: ANADIDA tras StyleName', Abre(Sale, SN_STYLES_PROP_SET_FMT) and TrasEtiqueta(Sale).StartsWith(SF_STYLE_ANADIDA),
    Copy(Sale, 1, 200));
  Txt := Rd(S);
  var I := Txt.IndexOf('StyleName = ''formheader''');
  var J := Txt.IndexOf('Opacity = 0.5');
  Check('set: la nueva propiedad va justo tras el StyleName', (0 < J - I) and (J - I < 40), Txt.Substring(I, J + 40 - (I)));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'background/text', 'prop', 'X',
    'value', '1']);
  Check('set: child inexistente rechazado', Rechazado(Sale) and Sale.Contains('has no part'), Sale);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Opacity', 'delete', True]);
  Check('set delete: QUITADA', Abre(Sale, SN_STYLES_PROP_DELETED_FMT) and not Rd(S).Contains('Opacity'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Fill Color', 'value', 'x']);
  Check('set: prop con espacios rechazada', Rechazado(Sale) and Es(Sale, SR_STYLES_PROP_CHARS_FMT), Sale);
  // E10 (2.2 de la 1.18.0): una lista o un bloque binario SIN cerrar dejaba el .style sin abrir; cerrados, entran
  var AntesE10 := Rd(S);
  var Malos := Cada(['(''a'', ''b''', '{ 0102', '''abc'], function(V: string): string
begin
  Result := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Tags', 'value', V]);
end);
  // (y una cadena sin cerrar: 7.1 de la 1.18.0, sin prueba desde la segunda revision de la 1.17.0, que paso a LA gramatica de
  // la cadena)
  Check('set: una lista, un bloque o una cadena sin cerrar se rechaza por la gramatica, sin escribir',
    Todos(Malos, function(const O: string): Boolean
begin
  Result := Rechazado(O) and Es(O, SR_STYLES_VALUE_GRAMMAR_FMT);
end) and (Rd(S) = AntesE10), Junta(Cada(Malos, function(O: string): string
begin
  Result := Copy(O, 1, 120);
end)));
  // ...y cerrada entra - como la escribe un form: SIN comas. La de comas la daba por buena la gramatica propia ("una lista
  // cerrada") y esta bateria con ella; el parser del IDE la niega ("Invalid property value"), y desde 9.B de la 1.18.0 manda
  // el (DSGN-124, sin escribir)
  var AntesComa := Rd(S);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Tags', 'value',
    '(''a'', ''b'')']);
  // (desde F11 del cierre de la 1.34 la niega en la puerta EL parser, STYLE-019, y el texto ensena la lista como la escribe un
  // form: antes decia que un .style no llevaba listas)
  Check('...una lista con comas la niega el parser del IDE (STYLE-019, con la lista sin comas) y no se escribe',
    Abre(Sale, SR_STYLES_VALUE_GRAMMAR_FMT) and Sale.Contains('without commas') and (Rd(S) = AntesComa), Copy(Sale, 1, 200));
  // ...y cerrada como la escribe un form pasa la gramatica y el parser del IDE; entraba, y un TLayout no publica Tags: FMX la
  // ignoraria (desde la 1.20.1, STYLE-050 sin escribir)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Tags', 'value',
    '(''a'' ''b'')']);
  Check('...y cerrada como la escribe un form pasa el parser, y FMX la ignoraria (TLayout no publica Tags): STYLE-050',
    Abre(Sale, SR_STYLES_FMX_LO_IGNORARIA_FMT) and Sale.Contains('Tags') and not Rd(S).Contains('Tags = (''a'' ''b'')'),
    Copy(Sale, 1, 300));
  // 1e3 es un numero de form (LA gramatica del numero, EsNumeroDeForm): no lo era
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Opacity', 'value', '5e-1']);
  Check('set: un numero con exponente (5e-1) entra, guardado como el escritor de FMX (0.5, STYLE-058)', not Fallo(Sale) and
    Rd(S).Contains('Opacity = 0.500000000000000000') and Es(Sale, SN_STYLES_GUARDADA_COMO_FMT), Copy(Sale, 1, 300));
  // ...y uno que la clase acota a su valor por defecto (Opacity = 1e3 queda en 1): el escritor no lo guarda (V141)
  Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Opacity', 'delete', True]);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Opacity', 'value', '1e3']);
  Check('set: 1e3 en Opacity queda en su valor por defecto: STYLE-059, nada escrito', not Fallo(Sale) and
    Es(Sale, SN_STYLES_NO_GUARDADA_FMT) and not Rd(S).Contains('Opacity'), Copy(Sale, 1, 300));
  Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Opacity', 'delete', True]);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'prop', 'Visible']);
  Check('set: sin value pide value (y menciona delete)', Es(Sale, SR_STYLES_NEED_VALUE) and Sale.Contains('delete=true'), Sale);
  Check('set: copia previa en __delphi-patch', TDirectory.Exists(STY + '\' + PAPELERA));
  // una cadena se escribe como el IDE, igual que en delphi_designer set: los acentos como #N y una larga en trozos de 64 en
  // las lineas de debajo; iba en crudo, y una de 4.095 caracteres en una linea que el IDE no lee (P6 de la segunda revision de
  // la 1.17.0)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop', 'Text', 'value',
    '''Acción''']);
  Check('set de una cadena con acento: como el IDE (#243)', Abre(Sale, SN_STYLES_PROP_SET_FMT) and
    Rd(S).Contains('Text = ''Acci''#243''n'''), Copy(Sale, 1, 200));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop', 'Text', 'value',
    '''' + StringOfChar('x', 200) + '''']);
  Check('set de una cadena de 200 caracteres: en trozos de 64, como el IDE', Abre(Sale, SN_STYLES_PROP_SET_FMT) and
    Rd(S).Contains('''' + StringOfChar('x', 64) + ''' +') and not Rd(S).Contains('''' + StringOfChar('x', 200) + ''''),
    Copy(Sale, 1, 200));
  // y de vuelta a una linea: la cadena en trozos se reemplaza entera (lo de abajo mide las lineas de formheader)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop', 'Text', 'value',
    '''cabecera''']);
  Check('...y de vuelta a una cadena corta: una linea, sin trozos sueltos', Rd(S).Contains('Text = ''cabecera''') and
    not Rd(S).Contains('''xxxx'), Copy(Sale, 1, 200));
  // clone
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', 'cardstyle_alt']);
  Check('clone: CLONADO', Abre(Sale, SN_STYLES_CLONED_FMT), Copy(Sale, 1, 200));
  D := TJson.Cargado(Llama('delphi_styles', ['path', S]));
  Names := Cada(D.Debe('styles').Lista, function(const X: TJson): string
begin
  Result := X.Debe('style').Txt;
end);
  Check('clone: el nuevo va justo detras del origen', IndexStr('cardstyle_alt', Names) = IndexStr('cardstyle', Names) + 1,
    Junta(Names));
  Check('clone: partes copiadas', LosQue(D.Debe('styles').Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('style').Txt = 'cardstyle_alt');
end)[0].Debe('parts').Num = 2, D.Debe('styles').Txt);
  Check('clone: el origen intacto', (Veces('StyleName = ''cardstyle''', Rd(S)) = 1) and
    (Veces('StyleName = ''cardstyle_alt''', Rd(S)) = 1), '');
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', 'cardstyle_alt']);
  Check('clone: nombre ocupado rechazado', Rechazado(Sale) and Es(Sale, SR_STYLES_NAME_TAKEN_FMT), Sale);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', 'mal nombre']);
  Check('clone: nombre invalido rechazado', Rechazado(Sale) and Es(Sale, SR_STYLES_NAME_CHARS_FMT), Sale);
  // el StyleName como lo escribe el IDE (un acento es #243), por el compositor de la casa, al clonar y al renombrar; y el
  // renombrado juzga el nombre como clone. Se escribia entre comillas a mano y el renombrado quitaba comillas a mano (revision
  // de la 1.17.0)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', 'tarjetaBotón']);
  Check('clone con acento: el StyleName como el IDE (#243)', Abre(Sale, SN_STYLES_CLONED_FMT) and
    Rd(S).Contains('StyleName = ''tarjetaBot''#243''n''') and not Rd(S).Contains('tarjetaBotón'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'tarjetaBotón', 'prop', 'StyleName', 'value',
    '''tarjeta''#243''2''']);
  D := TJson.Cargado(Llama('delphi_styles', ['path', S]));
  Check('set StyleName con el literal del IDE: se lee como texto y se escribe igual', Abre(Sale, SN_STYLES_RENAMED_FMT) and
    Rd(S).Contains('StyleName = ''tarjeta''#243''2''') and
    MatchStr('tarjetaó2', Cada(D.Debe('styles').Lista, function(const X: TJson): string
begin
  Result := X.Debe('style').Txt;
end)), Copy(Sale, 1, 200));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'tarjetaó2', 'prop', 'StyleName', 'value',
    '''mal nombre''']);
  Check('set StyleName juzga el nombre como clone', Rechazado(Sale) and Es(Sale, SR_STYLES_NAME_CHARS_FMT), Sale);
  // sin comillas y con guion: lo juzga el juez del NOMBRE, no la gramatica de un valor de form, que lo negaba (revision de la
  // 1.17.0)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'tarjetaó2', 'prop', 'StyleName', 'value',
    'tarjeta-3']);
  Check('set StyleName sin comillas con guion: renombra', Abre(Sale, SN_STYLES_RENAMED_FMT) and
    Rd(S).Contains('StyleName = ''tarjeta-3'''), Copy(Sale, 1, 300));
  // el StyleName de una PARTE (child=): renombra la parte, no el style, y lo dice; lo que choca es otra parte de ESE style
  // (informe de campo de fable, 19-dic-2026: decia "RENAMED the style" y miraba los styles)
  var Fondos := Veces('StyleName = ''background''', Rd(S));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'background', 'prop',
    'StyleName', 'value', '''fondo''']);
  Check('set StyleName de una parte: renombra la parte, el style sigue y lo dice (ROJO: "RENAMED the style")',
    Abre(Sale, SN_STYLES_PART_RENAMED_FMT) and (Veces('StyleName = ''formheader''', Rd(S)) = 1) and
    Rd(S).Contains('StyleName = ''fondo''') and (Veces('StyleName = ''background''', Rd(S)) = Fondos - 1), Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop', 'StyleName',
    'value', '''fondo''']);
  Check('set StyleName de una parte con el de otra parte del mismo style: rechazado (ROJO: lo escribia)', Rechazado(Sale) and
    Es(Sale, SR_STYLES_PART_RENAME_DUP_FMT) and (Veces('StyleName = ''fondo''', Rd(S)) = 1), Copy(Sale, 1, 300));
  // ...pero en OTRO sitio del style entra, con la nota (STYLE-089): FMX indexa por nombre y se queda la ultima, y quien
  // recorre las partes las ve todas (informe de campo de fable, 20-dic-2026: su paleta pone un TStyleTag 'roles' por parte y
  // la 1.35 y la 1.36 lo negaban)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'insert', 'style', 'formheader', 'child', 'fondo', 'classname',
    'TText', 'name', 'glyph']);
  Check('(preparacion) una parte glyph DENTRO de fondo', not Fallo(Sale) and Rd(S).Contains('StyleName = ''glyph'''),
    Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'text', 'prop', 'StyleName',
    'value', '''glyph''']);
  Check('set StyleName de una parte con el de una ANIDADA en otro sitio: renombra y lo dice (ROJO 1.36.2: STYLE-084)',
    Abre(Sale, SN_STYLES_PART_RENAMED_FMT) and Es(Sale, SN_STYLES_PARTE_HOMONIMA_FMT) and
    (Veces('StyleName = ''glyph''', Rd(S)) = 2), Copy(Sale, 1, 700));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'set', 'style', 'formheader', 'child', 'glyph', 'prop', 'StyleName',
    'value', '''text''']);
  Check('...y de vuelta a un nombre unico: sin nota', Abre(Sale, SN_STYLES_PART_RENAMED_FMT) and
    not Es(Sale, SN_STYLES_PARTE_HOMONIMA_FMT) and (Veces('StyleName = ''glyph''', Rd(S)) = 1), Copy(Sale, 1, 500));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'insert', 'style', 'formheader', 'classname', 'TText', 'name',
    'glyph']);
  Check('insert de primer nivel con el nombre de una anidada: entra y lo dice (ROJO contra la 1.36.2: STYLE-076)',
    not Fallo(Sale) and Es(Sale, SN_STYLES_PARTE_HOMONIMA_FMT) and (Veces('StyleName = ''glyph''', Rd(S)) = 2),
    Copy(Sale, 1, 700));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'insert', 'style', 'formheader', 'child', 'fondo', 'classname',
    'TText', 'name', 'glyph']);
  Check('insert AL LADO de una con ese nombre: rechazado, child= no las distinguiria', Fallo(Sale) and
    Es(Sale, SR_STYLES_PARTE_YA_ESTA_FMT) and (Veces('StyleName = ''glyph''', Rd(S)) = 2), Copy(Sale, 1, 400));
  // el caso de fable: un TStyleTag 'roles' en cada parte
  var Roles := Cada(['fondo', 'text'], function(C: string): string
begin
  Result := Llama('delphi_styles', ['path', S, 'command', 'insert', 'style', 'formheader', 'child', C, 'classname',
    'TStyleTag', 'name', 'roles', 'props', Format('TagString=''Fill.Color=%s''', [C])]);
end);
  Check('un TStyleTag roles en dos partes: entran los dos, el segundo con la nota (ROJO contra la 1.36.2)',
    not Alguno(Roles, function(const R: string): Boolean
begin
  Result := Fallo(R);
end) and not Es(Roles[0], SN_STYLES_PARTE_HOMONIMA_FMT) and Es(Roles[1], SN_STYLES_PARTE_HOMONIMA_FMT) and
  (Veces('StyleName = ''roles''', Rd(S)) = 2), Junta(Roles));
  var Antes := Rd(S);
  var Solo := Cada([Dic(['command', 'delete']), Dic(['command', 'set', 'prop', 'StyleName', 'value', '''otro'''])],
    function(const K: TJson): string
begin
  Result := Llama('delphi_styles', Con(Dic(['path', S, 'style', 'formheader', 'child', '/']), K));
end);
  Check('child="/" no nombra ninguna parte: ni borra ni renombra el estilo (ROJO contra la 1.36.2)',
    Todos(Solo, function(const R: string): Boolean
begin
  Result := Rechazado(R) or Fallo(R);
end) and (Rd(S) = Antes), Junta(Solo));
  for var C in ['fondo/roles', 'text/roles', 'glyph'] do
    Llama('delphi_styles', ['path', S, 'command', 'delete', 'style', 'formheader', 'child', C]);
  // (la parte de la preparacion se va: lo de abajo cuenta las lineas de formheader)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'delete', 'style', 'formheader', 'child', 'fondo/glyph']);
  Check('(preparacion) la parte glyph se borra y formheader vuelve a sus lineas', not Fallo(Sale) and
    not Rd(S).Contains('StyleName = ''glyph'''), Copy(Sale, 1, 300));
  // clone lee el nombre como set (NombreDeValor): el literal del IDE es su texto; lo tomaba tal cual y lo negaba por sus
  // comillas (P5 de la segunda revision de la 1.17.0)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', '''tarjeta''#243''4''']);
  D := TJson.Cargado(Llama('delphi_styles', ['path', S]));
  Check('clone con el literal del IDE: el nombre es su texto, como en set', Abre(Sale, SN_STYLES_CLONED_FMT) and
    Rd(S).Contains('StyleName = ''tarjeta''#243''4''') and
    MatchStr('tarjetaó4', Cada(D.Debe('styles').Lista, function(const X: TJson): string
begin
  Result := X.Debe('style').Txt;
end)), Copy(Sale, 1, 200));
  // la clave de un nombre de estilo es la de FMX (TStyleIndexer: ToLowerInvariant): en mayusculas, con la O acentuada tambien,
  // es el MISMO estilo. SameText solo pliega ASCII y clone lo aceptaba como nuevo (P7 de la segunda revision de la 1.17.0)
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', 'TARJETAÓ4']);
  Check('clone con el nombre en mayusculas de uno que existe (con su acento): ocupado, como lo ve FMX', Rechazado(Sale) and
    Es(Sale, SR_STYLES_NAME_TAKEN_FMT), Copy(Sale, 1, 200));
  // un nombre de mas de 64 caracteres va en trozos, como el IDE: el arbol lo lee entero (ValorEnteroDe), y clonar DESDE el era
  // un AV (revision de la 1.17.0)
  var Largo_ := 'tarjeta' + StringOfChar('x', 63);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', Largo_]);
  D := TJson.Cargado(Llama('delphi_styles', ['path', S]));
  Check('clone con un nombre de 70 caracteres: en trozos como el IDE, y la lista lo lee entero',
    Abre(Sale, SN_STYLES_CLONED_FMT) and MatchStr(Largo_, Cada(D.Debe('styles').Lista, function(const X: TJson): string
begin
  Result := X.Debe('style').Txt;
end)) and Rd(S).Contains('''' + Copy(Largo_, 1, 64) + ''' +') and not Rd(S).Contains('''' + Largo_ + ''''), Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', 'cardstyle', 'name', Largo_]);
  Check('...otra vez: nombre ocupado (el nombre en trozos se encuentra)', Rechazado(Sale) and
    Es(Sale, SR_STYLES_NAME_TAKEN_FMT), Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'clone', 'style', Largo_, 'name', 'tarjeta_corta']);
  Check('...y clonar DESDE el largo: el clon con su nombre corto', Abre(Sale, SN_STYLES_CLONED_FMT) and
    Rd(S).Contains('StyleName = ''tarjeta_corta'''), Copy(Sale, 1, 300));
  // lint
  Sale := Llama('delphi_styles', ['path', STY, 'command', 'lint', 'project', PRJ]);
  D := TJson.Cargado(Sale);
  Check('lint: parsea', (D['styleFiles'].Num = 1) and (D.Debe('styleNames').Num >= 5), Copy(Sale, 1, 300));
  Check('lint: StyleName duplicado detectado', (Length(D.Debe('duplicatedStyleNames').Lista) = 1) and
    (D.Debe('duplicatedStyleNames').Debe('[0]').Debe('style').Txt = 'duplicado'), D.Debe('duplicatedStyleNames').Txt);
  var Missing := Ordena(Cada(Aciertos(D, 'lookupsWithoutStyle'), function(const X: TJson): string
begin
  Result := X.Debe('lookup').Txt;
end));
  Check('lint: lookups sin estilo (fmx y pas), no los del proyecto', Iguales(Missing, ['labelinventado', 'otroinventado']),
    Junta(Missing));
  Check('lint: los StyleLookup en COMENTARIOS del .pas no cuentan (//, llaves, paren-star, fin de linea)',
    not Alguno(Missing, function(const M: string): Boolean
begin
  Result := M.StartsWith('comentado');
end), Junta(Missing));
  Check('lint: buttonstyle es estandar (estilo por defecto de la plataforma)', D.Debe('lookupsStandard').Num = 1, D.Txt);
  Check('lint: token ausente en un tema', (Length(D.Debe('tokensMissing').Lista) = 1) and
    (D.Debe('tokensMissing').Debe('[0]').Debe('theme').Txt = 'oscuro') and
    (D.Debe('tokensMissing').Debe('[0]').Debe('token').Txt = 'accent'), D.Debe('tokensMissing').Txt);
  Check('lint: .rc con fichero ausente', (Length(D.Debe('rcMissingFiles').Lista) = 1) and
    (D.Debe('rcMissingFiles').Debe('[0]').Debe('missing').Txt = 'NoExiste.bin.style'), D.Debe('rcMissingFiles').Txt);
  Check('lint: clean=false (era ok, el nombre de "la llamada fue bien")', D.Debe('clean').No, D['clean'].Txt);
  var Nombrados := Ordena(Cada(Aciertos(D, 'componentsNamedLikeAStyle'), function(const X: TJson): string
begin
  Result := X.Debe('styleName').Txt;
end));
  Check('lint: un componente con el StyleName de un estilo, aparte y con su nota (STYLE-049); uno con un StyleName que ' +
      'no es de ningun estilo, no (1.20.1)', Iguales(Nombrados, ['cardstyle']) and
    Es(D['componentsNamedLikeAStyleNote'].Txt, SN_STYLES_STYLENAME_DE_UN_ESTILO), Dice([Junta(Nombrados), Copy(Sale, 1, 400)]));
  Check('lint: rutas enmascaradas', D.Debe('stylesDir').Trae('srv') and D.Debe('stylesDir').Trae(':'), D.Debe('stylesDir').Txt);
  Check('lint: el estilo de la bateria no tiene nada que FMX ignore', D['ignoredByFmx'].Vacia, D['ignoredByFmx'].Txt);
  // build
  Borra(STY + '\Battery.bin.style');
  Escribe(STY + '\Battery.Estilos.rc', Crlf('BATTERY RCDATA "Battery.bin.style"'#10));
  Sale := Llama('delphi_styles', ['path', STY, 'command', 'build']);
  D := TJson.Cargado(Sale);
  Check('build: conversion OK', D.Debe('converted').Debe('[0]').Debe('ok').Si and
    (D.Debe('converted').Debe('[0]').Debe('bytes').Num > 100), Copy(Sale, 1, 300));
  Check('build: .bin.style creado con firma FMX', Copy(Crudo(STY + '\Battery.bin.style'), 1, 9) = 'FMX_STYLE', '');
  Check('build: .rc -> .res', D['rcOk'].Si and Existe(STY + '\Battery.Estilos.res'), Copy(Sale, 1, 300));
  Check('build: ok', D.Debe('ok').Si, D.Txt);
  Check('build: y nada que FMX ignore', not D.Debe('converted').Debe('[0]').Trae('ignored') and not D.Trae('ignoredNote'),
    Copy(Sale, 1, 300));
  // un .rc que brcc32 no compila es un FALLO (salia exito con rcError y la nota de recompilar el proyecto; tercera revision)
  var RC := STY + '\Battery.Estilos.rc';
  Escribe(RC, Crlf('BATTERY RCDATA "Battery.bin.style"'#10'OTRO RCDATA "falta.bin"'#10));
  Sale := Llama('delphi_styles', ['path', STY, 'command', 'build']);
  D := TJson.De(Sale);
  Check('build: un .rc que no compila es un fallo con su motivo (y sin "recompila")',
    Abre(D['error'].Txt, SR_STYLES_BUILD_RC_FMT) and not D.Trae('note'), Copy(Sale, 1, 300));
  Escribe(RC, Crlf('BATTERY RCDATA "Battery.bin.style"'#10));
  // the binary must not be editable
  Sale := Llama('delphi_styles', ['path', STY + '\Battery.bin.style', 'command', 'view']);
  Check('binario rechazado para editar/ver', Rechazado(Sale) and Es(Sale, SR_STYLES_BINARY_FMT), Sale);
  // lint again: clean except the duplicate
  Sale := Llama('delphi_styles', ['path', STY, 'command', 'lint', 'project', PRJ]);
  D := TJson.Cargado(Sale);
  Check('lint tras build: rc limpio', D.Debe('rcMissingFiles').Vacia, D.Debe('rcMissingFiles').Txt);
  // lo que FMX ignora: lint y build lo nombran (1.20.1, Hermes) un .style escrito a mano con las tres cosas que su lector se
  // traga: una propiedad que la clase no publica, un valor que no lee, una clase que no conoce (con lo de dentro). El binario
  // sale fiel a FMX: sin ellas
  var Sty2 := Base + '\Styles2';
  CreaCarpeta(Sty2);
  Escribe(Sty2 + '\Malo.style', MALO);
  // A13 de cierre-final-1-29-1 (Hermes, 10-nov-2026: 6 .style en origen\ y styleFiles 1, sin decir nada): los de las
  // subcarpetas no entran, y se dice cuantos (STYLE-070)
  CreaCarpeta(Sty2 + '\origen');
  for var N in ['Uno.style', 'Dos.style'] do
    Escribe(Sty2 + '\origen\' + N, MALO);
  Sale := Llama('delphi_styles', ['path', Sty2, 'command', 'lint', 'project', PRJ]);
  D := TJson.Cargado(Sale);
  Check('lint: los .style de las subcarpetas no entran y se dice cuantos (STYLE-070; ROJO: callaba)',
    (D['styleFiles'].Num = 1) and Abre(D['subfolderNote'].Txt, SN_STYLES_SUBCARPETAS_FMT) and
    D['subfolderNote'].Trae(TrozoDeFormato(SN_STYLES_SUBCARPETAS_FMT, 0, [IntToStr(2)])),
    DicDe(['styleFiles', 'subfolderNote'], function(K: string): string
begin
  Result := D[K].Txt;
end).Txt);
  var Ign := Dentro(D['ignoredByFmx'].Lista, 'ignored');
  Check('lint: lo que FMX ignora, por fichero y con su mensaje (propiedad, valor, clase)', (Length(Ign) = 3) and
    Alguno(Ign, function(const I: TJson): Boolean
begin
  Result := I.Trae('TLayout.Fill.Color');
end) and Alguno(Ign, function(const I: TJson): Boolean
begin
  Result := I.Trae('Invalid property value');
end) and Alguno(Ign, function(const I: TJson): Boolean
begin
  Result := I.Trae('TBorder');
end), Juntos(Ign));
  Check('lint: ...deja de estar clean, con su nota (STYLE-051)', D.Debe('clean').No and
    Es(D['ignoredByFmxNote'].Txt, SN_STYLES_FMX_IGNORA_FMT), Copy(Sale, 1, 300));
  Sale := Llama('delphi_styles', ['path', Sty2, 'command', 'build']);
  D := TJson.Cargado(Sale);
  Check('build: convierte (el binario es fiel a FMX) y nombra lo que no lleva, con su nota', D.Debe('ok').Si and
    (Length(D.Debe('converted').Debe('[0]')['ignored'].Lista) = 3) and Es(D['ignoredNote'].Txt, SN_STYLES_FMX_IGNORA_FMT),
    Copy(Sale, 1, 400));
  // un estilo que FMX NO PUEDE CARGAR (su lector lanza): lint decia clean y solo build lo negaba (Hermes, test completo de la
  // 1.21.0)
  var Sty3 := Base + '\Styles3';
  CreaCarpeta(Sty3);
  Escribe(Sty3 + '\NoCarga.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'tarjeta'
        object TText
          StyleName = 'text'
          TextSettings.FontColor = $FFFF0000
          Text = 'x'
        end
      end
    end

    ''');
  Sale := Llama('delphi_styles', ['path', Sty3, 'command', 'lint', 'project', PRJ]);
  D := TJson.Cargado(Sale);
  var Nc := D['fmxCannotLoad'];
  Check('lint: un estilo que FMX no puede cargar sale en fmxCannotLoad, con el error de su lector', (Length(Nc.Lista) = 1) and
    (Nc.Debe('[0]')['file'].Txt = 'NoCarga.style') and Nc.Debe('[0]')['error'].Trae('EReadError'), Copy(Sale, 1, 400));
  Check('lint: ...deja de estar clean, con su nota (STYLE-054)', D.Debe('clean').No and
    Es(D['fmxCannotLoadNote'].Txt, SN_STYLES_FMX_NO_CARGA), Copy(Sale, 1, 400));
  Sale := Llama('delphi_styles', ['path', Sty3, 'command', 'build']);
  Check('build: ...y no lo convierte (STYLE-039 con el error de FMX)', Rechazado(Sale) and Sale.Contains('EReadError'),
    Copy(Sale, 1, 300));
  // ...y un texto que ni es un .style (EParserError en su linea 1): el conversor sacaba de el un contenedor VACIO (31 bytes) y
  // build decia ok:true, donde lint y STYLE-055 prometen que lo niega (Haiku sobre la r9 de la 1.38). El juez va ANTES del
  // conversor (STYLE-091) y no queda ningun .bin.style
  var Sty4 := Base + '\Styles4';
  CreaCarpeta(Sty4);
  Escribe(Sty4 + '\Malo.style', Crlf('style book malo'#10'end'#10));
  Sale := Llama('delphi_styles', ['path', Sty4, 'command', 'build']);
  if Sale.TrimLeft.StartsWith('{') then
    D := TJson.Cargado(Sale)
  else
    D := TJson.De('{}');
  var E := D['converted'].Debe('[0]')['error'];
  Check('build: un texto que no es un .style no se convierte en uno vacio (STYLE-091, nada escrito)', D['ok'].No and
    E.Txt.StartsWith('[STYLE-091 DENIED]') and E.Trae('EParserError') and not Existe(Sty4 + '\Malo.bin.style'),
    Copy(Sale, 1, 400));
  // refusals
  Sale := Llama('delphi_styles', ['path', STY, 'command', 'get', 'style', 'x']);
  Check('get sobre carpeta rechazado', Rechazado(Sale) and Es(Sale, SR_STYLES_NEED_FILE), Sale);
  Sale := Llama('delphi_styles', ['command', 'view']);
  Check('sin path: pide path + reconectar', Abre(Sale, SR_SYS_MISSING_PARAM_FMT) and Sale.Contains('"path"') and
    Sale.Contains('reconnect'), Sale);
  Sale := Llama('delphi_styles', ['path', 'C:\Windows\win.ini', 'command', 'view']);
  Check('fuera de la jaula rechazado', Rechazado(Sale) and Es(Sale, SR_JAIL_FMT), Copy(Sale, 1, 200));
  // delphi_search pattern
  Sale := Llama('delphi_search', ['root', STY, 'query', 'StyleName = ''cardstyle''', 'pattern', '*.style', 'maxresults', 5]);
  D := TJson.Cargado(Sale);
  Check('search pattern=*.style: encuentra', (D.Debe('total').Num >= 1) and (D.Debe('filesScanned').Num >= 1),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_search', ['root', STY, 'query', 'cardstyle', 'maxresults', 5]);
  Check('search sin pattern: sigue sin barrer .style', TJson.Cargado(Sale).Debe('filesScanned').Num = 0, Copy(Sale, 1, 200));
  // el pattern de search es el de delphi_list desde el 24-oct-2026 (UN lector: varias mascaras separadas por ';'); se niega un
  // trozo que no es una mascara
  var SoloLeido := TJson.Cargado(Llama('delphi_search',
    ['root', STY, 'query', 'x', 'pattern', '*.style'])).Debe('filesScanned');
  Sale := Llama('delphi_search', ['root', STY, 'query', 'x', 'pattern', '*.style;*.ini']);
  // MAS que con *.style solo (en STY esta Battery.Tokens.ini): con >= pasaba aunque se ignorara el *.ini (revisor de baterias
  // de la 1.27)
  Check('search pattern compuesto (*.style;*.ini): barre los .style y los .ini, como list', not Fallo(Sale) and
    (TJson.Cargado(Sale).Debe('filesScanned').Txt > SoloLeido.Txt), Copy(Sale, 1, 200));
  Sale := Llama('delphi_search', ['root', STY, 'query', 'x', 'pattern', '*.style;..\x.ini']);
  Check('search pattern con un trozo que no es mascara: rechazado', Rechazado(Sale) and
    Es(Sale, SR_WS_PATTERN_DEBE_SER_MASCARA_FMT), Copy(Sale, 1, 200));
  // delete
  Sale := Llama('delphi_styles', ['path', S, 'command', 'delete', 'style', 'cardstyle_alt']);
  Check('delete: BORRADO con lineas y contador', Abre(Sale, SN_STYLES_DELETED_FMT), Copy(Sale, 1, 200));
  D := TJson.Cargado(Llama('delphi_styles', ['path', S]));
  Names := Cada(D.Debe('styles').Lista, function(const X: TJson): string
begin
  Result := X.Debe('style').Txt;
end);
  Check('delete: el estilo ya no esta y el origen sigue', not MatchStr('cardstyle_alt', Names) and
    MatchStr('cardstyle', Names), Junta(Names));
  Check('delete: el resto del fichero intacto (formheader 7-29)',
    LosQue(D.Debe('styles').Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('style').Txt = 'formheader');
end)[0].Debe('lines').Txt = '7-29', D.Debe('styles').Txt);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'delete', 'style', 'noexiste']);
  Check('delete: estilo inexistente rechazado', Rechazado(Sale) and Es(Sale, SR_STYLE_NINGUN_ESTILO_STYLENAME_FMT), Sale);
  Sale := Llama('delphi_styles', ['path', S, 'command', 'delete']);
  Check('delete: sin style pide style', Es(Sale, SR_STYLES_NEED_STYLE) and not Abre(Sale, SN_STYLES_DELETED_FMT), Sale);
  // 2.2 de la 1.18.0: la forma de un .style en disco la dice DesignerShapeOf. IsBinaryStyle miraba solo el $FF: un .style de
  // TEXTO guardado en UTF-16 (FF FE) se rechazaba por binario, y un flujo TPF0 a pelo pasaba por texto
  var U16 := STY + '\Utf16.style';
  EscribeCrudo(U16, 'ÿþ' + AUtf16(STYLE));
  Sale := Llama('delphi_styles', ['path', U16, 'command', 'view']);
  // (revisor de baterias, 18-oct-2026) "no es binario" pasaba con un view vacio (STYLE-048, sin outcome) o un INTERNAL: los
  // MISMOS estilos que el mismo texto en UTF-8, y alguno
  var U8 := STY + '\Utf8.style';
  EscribeCrudo(U8, AUtf8(STYLE));
  var De16 := Ordena(TJson.De(Sale).TextosDe(['styles', 'style']));
  var De8 := Ordena(TJson.De(Llama('delphi_styles', ['path', U8, 'command', 'view'])).TextosDe(['styles', 'style']));
  Check('un .style de texto en UTF-16 (FF FE) se ve: no es binario, y los mismos estilos que en UTF-8',
    not Es(Sale, SR_STYLES_BINARY_FMT) and not Fallo(Sale) and (De16 <> nil) and Iguales(De16, De8),
    Dice([Junta(De16), Junta(De8), Copy(Sale, 1, 200)]));
  var TPF := STY + '\Tpf0.style';
  EscribeCrudo(TPF, 'TPF0' + StringOfChar(#0, 40));
  Sale := Llama('delphi_styles', ['path', TPF, 'command', 'view']);
  Check('...y un flujo TPF0 a pelo si es binario', Es(Sale, SR_STYLES_BINARY_FMT), Copy(Sale, 1, 200));
  for var F in [U16, U8, TPF] do
    Borra(F);
  // S7 de la 1.32: sin project=, lint lee los forms de la carpeta de ENCIMA de la de estilos (Styles junto a codigofuente, el
  // repo de esta bateria: el valor por defecto se queda). Con un .style suelto en una carpeta de proyectos los mezclaba todos
  // sin decirlo (completo de la 1.31.0, 5-dic-2026): STYLE-072 lo dice, con cuantos
  var UNO := PRJ + '\Bat.dproj';
  Escribe(UNO, Crlf('<Project/>'));
  // su fuente principal: el proyecto compila UMain (S7d)
  var Batdpr := PRJ + '\Bat.dpr';
  Escribe(Batdpr, Crlf('''
    program Bat;

    uses
      UMain in 'UMain.pas' {FormMain};

    begin
    end.

    '''));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'lint']);
  Check('S7a lint con UN proyecto bajo projectDir: sin STYLE-072, y los forms se leen como siempre',
    not Es(Sale, SN_STYLES_VARIOS_PROYECTOS_FMT) and (TJson.De(Sale)['lookupsUsed'].Num(0) > 0), Copy(Sale, 1, 300));
  var Otro := Base + '\Otro';
  CreaCarpeta(Otro);
  Escribe(Otro + '\Otro.dproj', Crlf('<Project/>'));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'lint']);
  Check('S7b ...con DOS: STYLE-072 dice que el veredicto mezcla los forms de 2 proyectos (ROJO contra 1.31.0)',
    Es(Sale, SN_STYLES_VARIOS_PROYECTOS_FMT) and ((TJson.De(Sale)['projectsReadNote'].Txt).IndexOf('2 projects') >= 0),
    Copy(Sale, 1, 400));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'lint', 'project', UNO]);
  Check('S7c ...y con project= uno de ellos, sin la nota', not Fallo(Sale) and not Es(Sale, SN_STYLES_VARIOS_PROYECTOS_FMT),
    Copy(Sale, 1, 300));
  // S7d (revisor del paisaje de la 1.31.1): con project= un .dproj, lint lee lo que ESE proyecto compila (el in '...' de su
  // .dpr, LecturasDelIn) y sus forms, no su carpeta: otro proyecto en una subcarpeta y una unidad suelta al lado no cuentan.
  // Hasta la r3 se recorria la carpeta del .dproj entera
  var SUB := PRJ + '\sub';
  CreaCarpeta(SUB);
  Escribe(SUB + '\Sub.dproj', Crlf('<Project/>'));
  Escribe(SUB + '\USub.fmx', Crlf('''
    object FormSub: TFormSub
      object Label1: TLabel
        StyleLookup = 'desubinventado'
      end
    end

    '''));
  var Suelta := PRJ + '\USuelta.pas';
  Escribe(Suelta, Crlf('''
    unit USuelta;
    interface
    implementation
    procedure X;
    begin
      L.StyleLookup := 'sueltainventado';
    end;
    end.

    '''));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'lint', 'project', UNO]);
  var Faltan := Ordena(Cada(Aciertos(TJson.De(Sale), 'lookupsWithoutStyle'), function(const X: TJson): string
begin
  Result := X.Debe('lookup').Txt;
end));
  Check('S7d project=<un .dproj>: lo que compila y sus forms, no su carpeta (ni sub\USub.fmx ni USuelta.pas)',
    Iguales(Faltan, ['labelinventado', 'otroinventado']) and not Es(Sale, SN_STYLES_VARIOS_PROYECTOS_FMT),
    Dice([Junta(Faltan), Copy(Sale, 1, 300)]));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'lint', 'project', PRJ]);
  Faltan := Ordena(Cada(Aciertos(TJson.De(Sale), 'lookupsWithoutStyle'), function(const X: TJson): string
begin
  Result := X.Debe('lookup').Txt;
end));
  Check('S7e control: project=<su carpeta> sigue leyendola entera, y STYLE-072 dice que mezcla 2 proyectos',
    MatchStr('desubinventado', Faltan) and MatchStr('sueltainventado', Faltan) and Es(Sale, SN_STYLES_VARIOS_PROYECTOS_FMT),
    Dice([Junta(Faltan), Copy(Sale, 1, 300)]));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'lint', 'project', SUB + '\Sub.dproj']);
  Check('S7f un .dproj sin su fuente principal: la negativa de un proyecto (no se cae a su carpeta)',
    Abre(Sale, SR_UNIT_NO_DPR_FMT), Copy(Sale, 1, 300));
  // S7g (revisores de la 1.31.1): una unidad que el .dpr nombra SIN in y esta en su carpeta la encuentra dcc por su nombre
  // (V107): tambien es del proyecto. Se quedaba fuera (FmxMirados 0, STYLE-064)
  var DOS := PRJ + '\Bat2.dproj';
  Escribe(DOS, Crlf('<Project/>'));
  var Dosdpr := PRJ + '\Bat2.dpr';
  Escribe(Dosdpr, Crlf('''
    program Bat2;

    uses
      UMain;

    begin
    end.

    '''));
  Sale := Llama('delphi_styles', ['path', S, 'command', 'lint', 'project', DOS]);
  Faltan := Ordena(Cada(Aciertos(TJson.De(Sale), 'lookupsWithoutStyle'), function(const X: TJson): string
begin
  Result := X.Debe('lookup').Txt;
end));
  Check('S7g project=<un .dproj> cuyo .dpr nombra UMain sin in: la de su carpeta se lee como la lee dcc',
    Iguales(Faltan, ['labelinventado', 'otroinventado']) and not Es(Sale, SN_STYLES_SIN_FORMS_FMT),
    Dice([Junta(Faltan), Copy(Sale, 1, 300)]));
  Borra(DOS);
  Borra(Dosdpr);
  Borra(UNO);
  Borra(Batdpr);
  Borra(Suelta);
  Borra(SUB);
  Borra(Otro);
  Cierra(Srv_);
  // (read-only mode is exercised over HTTP in test_http_auth.py)
end;

initialization
  Apunta('styles', 'styles battery', TStyles);

end.
