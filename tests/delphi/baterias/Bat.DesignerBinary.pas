unit Bat.DesignerBinary;

{ E2E battery - binary .dfm (VCL) read on the fly and converted on purpose.

  A legacy form saved in binary left an agent blind (Hermes, 2026-09-24): the
  designer refused it and delphi_search saw no text. Now Lsp.DesignerBin (the
  RTL's own ObjectResourceToText / ObjectTextToResource, what the IDE runs on
  "View as Text" and on save) reads a binary .dfm on the fly everywhere that
  reads, and delphi_designer to-text / to-binary convert it on disk, backup
  first. Editing a binary directly stays refused, pointing at to-text.

  The binary fixture is made by the server itself (to-binary of a text form),
  so the battery measures the RTL path both ways without convert.exe; the
  second to-binary must reproduce the first byte for byte. V71 (1.23.1) does
  compare with convert.exe, the IDE's own 32-bit converter: what the server
  writes and reads has to be its bytes (the server is Win64, where a float
  converted in-process lost its last digits).

  De tests\python\test_designer_binary.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TEXT = '''
    object FormLegacy: TFormLegacy
      Left = 274
      Top = 75
      Caption = 'Legacy'
      ClientHeight = 200
      ClientWidth = 300
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      TextHeight = 13
      object Label1: TLabel
        Left = 16
        Top = 16
        Width = 40
        Height = 13
        Caption = 'Nombre'
      end
      object Edit1: TEdit
        Left = 16
        Top = 40
        Width = 200
        Height = 21
        TabOrder = 0
      end
      object Button1: TButton
        Left = 16
        Top = 80
        Width = 75
        Height = 25
        Caption = 'Aceptar'
        TabOrder = 1
      end
    end

    ''';

type
  TDesignerBinary = class(TPrueba)
  strict private
    Conv: string;
    function J(const T: string): TJson;
    function Convert(const Flag: string; const Ruta: string): Boolean;
    function FormFlotantes(const Simple: string): string;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerBinary.SitioDelExe: string;
begin
  Result := '';
end;

function TDesignerBinary.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerBinary.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TDesignerBinary.Convert(const Flag: string; const Ruta: string): Boolean;
begin
  var P := Ejecuta([Conv, '-i', Flag, Ruta]);
  Result := (P.Codigo = 0);
end;

function TDesignerBinary.FormFlotantes(const Simple: string): string;
begin
  Result := Format('object FormF: TFormF'#13#10'  Left = 0'#13#10'  Exacto = 16.000000000000000000'#13#10'  Simple = ' +
      '%s'#13#10'  Tercio = 0.333333333333333333'#13#10'  Largo = 1234.567890123456789000'#13#10'end'#13#10, [Simple]);
end;

procedure TDesignerBinary.Mide;
var
  R1: string;
  R2: string;
begin
  // el conversor del IDE es el ayudante de 32 bits (V71)
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  // fixture: a small VCL form in TEXT, then the server makes the binary
  var DFM := Base + '\Legacy.dfm';
  Escribe(DFM, Crlf(TEXT));
  var R := Llama('delphi_designer', ['command', 'to-binary', 'path', DFM]);
  Check('to-binary convierte el texto', Abre(R, SN_DESIGNER_TOBINARY_FMT), Copy(R, 1, 200));
  var B1 := Crudo(DFM);
  // la cabecera de recurso entera, FF 0A 00 (DesignerShapeOf): solo $FF tambien es el BOM de un texto UTF-16 LE (la regla
  // vieja; segunda revision de la 1.17.0)
  Check('en disco: envoltorio de recurso FF 0A 00 con TPF0 dentro', (Copy(B1, 1, 3) = 'ÿ'#10#0) and
    Copy(B1, 1, 64).Contains('TPF0'), Copy(B1, 1, 24));
  // la copia de ESE fichero, por el lector de la papelera (una carpeta que existe no dice que el escritor la nombro como el
  // lector la lee: el caso v1.0.8)
  Check('copia previa en __delphi-patch', Copias(Base, ExtractFileName(DFM)) <> nil, '');
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', DFM]);
  Check('to-binary dos veces: nada que hacer', Abre(R, SN_DESIGNER_ALREADY_FMT), Copy(R, 1, 120));
  // reading the binary on the fly, everywhere that reads
  R := Llama('delphi_read', ['path', DFM, 'fromline', 1, 'toline', 3]);
  Check('delphi_read lee el binario como texto', R.Contains('1|object FormLegacy: TFormLegacy'), Copy(R, 1, 300));
  Check('delphi_read lo dice: BINARIO en disco + to-text', Es(R, SN_READ_BINARY_DESIGNER) and R.Contains('to-text'),
    Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM]);
  var JLeido := J(R);
  var Names := JLeido['root'].TextosDe(['children', 'name']);
  Check('tree del binario: los 3 hijos', Iguales(Names, ['Label1', 'Edit1', 'Button1']), Copy(R, 1, 300));
  Check('tree lleva binaryOnDiskNote', JLeido.Trae('binaryOnDiskNote'), Junta(JLeido.Textos));
  R := Llama('delphi_designer', ['command', 'get', 'path', DFM, 'component', 'Button1']);
  Check('get del binario: el bloque del boton', R.Contains('Caption = ''Aceptar'''), Copy(R, 1, 300));
  Check('get lleva la nota (texto)', Es(R, SN_DESIGNER_BINARY_VIEW) and R.Contains('to-text'), Cola(R, 200));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  Check('lint del binario contesta (no rechaza)', Abre(R, SN_DESIGNER_LINT_OK_FMT) and R.Contains('Legacy.dfm'),
    Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'layout', 'path', DFM]);
  JLeido := J(R);
  Check('layout del binario: clientWidth 300', JLeido['clientWidth'].Num = 300, Copy(R, 1, 200));
  R := Llama('delphi_search', ['path', Base, 'query', 'object Edit1']);
  Check('delphi_search encuentra texto dentro del binario', R.Replace(' ', '').Contains('"total":1') and
    R.Contains('Legacy.dfm'), Copy(R, 1, 300));
  // no projects here: just must not choke on the binary
  R := Llama('delphi_projects', ['root', Base]);
  Check('un binario no rompe a quien lista', (J(R)['total'].Num = 0) and J(R)['projects'].Vacia,
    Copy(R, 1, 120));
  // editing the binary directly stays refused, pointing at to-text
  R := Llama('delphi_edit', ['path', DFM, 'old', '  Left = 274', 'new', '  Left = 275']);
  Check('delphi_edit sobre el binario: RECHAZADO con TPF0/BINARIO', Rechazado(R) and
    Es(R, SR_EDIT_BINARIO_FIRMA_TPF0_ENVOLTORIO_FMT) and R.Contains('TPF0'), Copy(R, 1, 200));
  Check('...y apunta a to-text', R.Contains('to-text'), Copy(R, 1, 200));
  Check('el fichero no se toco', Crudo(DFM) = B1, '');
  // to-text, edit as text, to-binary reproduces the bytes
  R := Llama('delphi_designer', ['command', 'to-text', 'path', DFM]);
  Check('to-text convierte a texto', Abre(R, SN_DESIGNER_TOTEXT_FMT), Copy(R, 1, 200));
  var T := Crudo(DFM);
  Check('en disco: texto, empieza por object, CRLF', T.StartsWith('object FormLegacy') and T.Contains(#13#10) and
    (Copy(T, 1, 3) <> 'ÿ'#10#0), Copy(T, 1, 40));
  R := Llama('delphi_designer', ['command', 'to-text', 'path', DFM]);
  Check('to-text dos veces: nada que hacer', Abre(R, SN_DESIGNER_ALREADY_FMT), Copy(R, 1, 120));
  R := Llama('delphi_read', ['path', DFM, 'fromline', 1, 'toline', 2]);
  Check('delphi_read del texto: sin nota de binario', not Es(R, SN_READ_BINARY_DESIGNER) and
    R.Contains('1|object FormLegacy: TFormLegacy'), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', DFM, 'old', '  Left = 274', 'new', '  Left = 275']);
  Check('editable como cualquier .dfm tras to-text', Abre(R, SK_EDIT_ESCRITO_EN_FMT), Copy(R, 1, 120));
  R := Llama('delphi_edit', ['path', DFM, 'old', '  Left = 275', 'new', '  Left = 274']);
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', DFM]);
  var B2 := Crudo(DFM);
  Check('viaje redondo: el binario se reproduce byte a byte', B2 = B1, Format('%d vs %d bytes', [Length(B2), Length(B1)]));
  // accents: to-text writes #NNN like the IDE; to-binary reads a raw one through ANSI (what the RTL parser and the IDE expect)
  // and refuses what ANSI cannot hold. Measured 2026-09-24: feeding the parser UTF-8 turned an 'o' with an accent into
  // #195#179. 4.1 de la 1.18.0 (David, 9-oct-2026): un form de texto SIN BOM es ANSI, lo sea o no como UTF-8 - asi lo leen dcc
  // (medido en los bytes del exe: 'Configuracion' acentuado en UTF-8 sin BOM se ejecuta como ...Ã³n), el parser de forms del
  // IDE y el renderizador; el IDE lo llama 'Text Form' y escribe sus acentos en CP1252 crudo (medido por David: 0xF2). El
  // servidor lo leia como UTF-8 y su to-binary daba otra cadena que la que compila dcc.
  var Esperado := Dic(['utf8', '''Configuraci''#195#179''n''', 'utf8bom', '''Configuraci''#243''n''', 'cp1252',
    '''Configuraci''#243''n''']);
  var Filas1: TArray<TArray<string>> := [
    ['utf8', 'utf-8'],
    ['utf8bom', 'utf-8-sig'],
    ['cp1252', 'cp1252']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var Enc := Fila[1];
    var RAW := Base + '\' + Format('Raw_%s.dfm', [Nombre]);
    EscribeCrudo(RAW, Codifica('object FormR: TFormR'#13#10'  Caption = ''Configuración'''#13#10'  ClientHeight = ' +
        '10'#13#10'  ClientWidth = 10'#13#10'end'#13#10, Enc));
    R := Llama('delphi_designer', ['command', 'to-binary', 'path', RAW]);
    Check(Format('acento en crudo (%s): to-binary acepta', [Nombre]), Abre(R, SN_DESIGNER_TOBINARY_FMT), Copy(R, 1, 160));
    R := Llama('delphi_designer', ['command', 'to-text', 'path', RAW]);
    T := Crudo(RAW);
    begin
      var Titulo := Format('acento en crudo (%s): vuelve como %s (lo que compila dcc), ASCII puro', [Nombre, Esperado[Nombre].Txt]);
      var Vuelve := T.Contains(Esperado[Nombre].Txt) and EsAscii(T);
      if Nombre = 'utf8bom' then
        Check(Titulo, Vuelve, Copy(T, 1, 120))
      else
        Check1252(Titulo, Vuelve, Copy(T, 1, 120));
    end;
  end;
  // ...y se LEE como lo lee dcc, y un acento nuevo se escribe como el IDE
  var Sinbom := Base + '\SinBom.dfm';
  EscribeCrudo(Sinbom, AUtf8('object FormS: TFormS'#13#10'  Caption = ''Configuración'''#13#10'  Hint = ' +
      '''nada'''#13#10'end'#13#10));
  R := Llama('delphi_read', ['path', Sinbom]);
  Check1252('un .dfm de texto UTF-8 SIN BOM se lee en ANSI, como dcc: encoding=cp1252 y ...Ã³n',
    R.Contains('encoding=cp1252') and R.Contains('ConfiguraciÃ³n'), Copy(R, 1, 300));
  var Asciidfm := Base + '\SoloAscii.dfm';
  EscribeCrudo(Asciidfm, 'object FormA: TFormA'#13#10'  Caption = ''nada'''#13#10'end'#13#10);
  R := Llama('delphi_edit', ['path', Asciidfm, 'old', '  Caption = ''nada''', 'new', '  Caption = ''Acción''']);
  Check1252('un acento nuevo en un .dfm ASCII sin BOM va en CP1252 crudo, sin BOM, como lo guarda el IDE',
    Crudo(Asciidfm) = 'object FormA: TFormA'#13#10'  Caption = ''Acción'''#13#10'end'#13#10,
    Dice([Copy(R, 1, 200), Crudo(Asciidfm)]));
  // lo que YA esta se escribe con sus mismos bytes, tambien los que en ANSI caen en los cinco huecos de CP1252 (81 8D 8F 90
  // 9D): la A acentuada en UTF-8 es C3 81, la I C3 8D, la comilla de cierre E2 80 9D. Se leian y no se podian escribir: editar
  // OTRA linea se negaba (EDIT-078 por un U+0081 que nadie habia tecleado; revisor propio, 9-oct-2026)
  var Huecos := Base + '\Huecos.dfm';
  var HuecosB := AUtf8('object FormH: TFormH'#13#10'  Caption = ''Árbol Índice ”fin'''#13#10'  Hint = ' +
      '''nada'''#13#10'end'#13#10);
  EscribeCrudo(Huecos, HuecosB);
  R := Llama('delphi_edit', ['path', Huecos, 'old', '  Hint = ''nada''', 'new', '  Hint = ''otra''']);
  Check1252('un .dfm UTF-8 sin BOM con una A acentuada (C3 81): editar OTRA linea escribe, y lo demas byte a byte',
    Crudo(Huecos) = HuecosB.Replace('''nada''', '''otra'''), Dice([Copy(R, 1, 200), Copy(Crudo(Huecos), 1, 80)]));
  // ...y el mismo hueco en un form CP1252 de siempre (un 81 crudo): este no depende de leer los forms en ANSI, y es el que cae
  // sin el arreglo del codec (el de arriba, con la regla vieja, se leia como UTF-8 y no pasaba por el)
  var HuecoAnsi := Base + '\HuecoAnsi.dfm';
  var HuecoAnsiB := 'object FormG: TFormG'#13#10'  Caption = ''Gestión '#$0081''''#13#10'  Hint = ''nada'''#13#10'end'#13#10;
  EscribeCrudo(HuecoAnsi, HuecoAnsiB);
  R := Llama('delphi_edit', ['path', HuecoAnsi, 'old', '  Hint = ''nada''', 'new', '  Hint = ''otra''']);
  Check1252('un .dfm CP1252 con un byte 81 (de los que la pagina no define): editar OTRA linea escribe, byte a byte',
    Crudo(HuecoAnsi) = HuecoAnsiB.Replace('''nada''', '''otra'''), Dice([Copy(R, 1, 200), Copy(Crudo(HuecoAnsi), 1, 80)]));
  // (CON BOM: sin el, un form es ANSI - 4.1 de la 1.18.0 - y esos mismos bytes son 'ok âœ”', que si cabe y es lo que compila
  // dcc). M2 (punto 4 de la 1.18.2, medido contra dcc el 13-oct): CON BOM dcc lo compila ENTERO (vaUTF8String) y lint lo da
  // limpio; to-binary lo negaba porque recodificaba a ANSI. Ahora el parser lee los bytes de disco, como dcc: convierte y el
  // texto va entero
  var Fuera := Base + '\FueraAnsi.dfm';
  var FueraB := #$EF#$BB#$BF + AUtf8('object FormF: TFormF'#13#10'  Caption = ''ok ✔'''#13#10'  ClientHeight = ' +
      '10'#13#10'  ClientWidth = 10'#13#10'end'#13#10);
  EscribeCrudo(Fuera, FueraB);
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', Fuera]);
  var BinF := Crudo(Fuera);
  Check('UTF-8 con BOM con un caracter fuera de ANSI: to-binary convierte, como dcc, con el texto entero', not Fallo(R) and
    (Copy(BinF, 1, 3) = 'ÿ'#10#0) and BinF.Contains(AUtf8('ok ✔')), Dice([Copy(R, 1, 200), Copy(BinF, 1, 40)]));
  // un NOMBRE no ASCII (4.1 de la 1.18.0, medido) en un form ANSI: el parser de la RTL no lo lee (su EParserError 'Identifier
  // expected on line 3') y dcc si, en UTF-8: se dice cual, en que linea y que hacer, y no se escribe. Solo en una maquina 1252
  // (la letra tiene que caber en la ANSI)
  if EnLa1252('un nombre de componente no ASCII en un form ANSI') then
  begin
    var Noascii := Base + '\NombreNoAscii.dfm';
    var NoasciiB := AAnsi('object FormN: TFormN'#13#10'  ClientHeight = 10'#13#10'  object BotónÑ: TButton'#13#10'    ' +
        'Left = 8'#13#10'  end'#13#10'end'#13#10);
    EscribeCrudo(Noascii, NoasciiB);
    R := Llama('delphi_designer', ['command', 'to-binary', 'path', Noascii]);
    Check('un nombre de componente no ASCII en un form ANSI: to-binary DSGN-120 con el nombre y su linea, sin escribir',
      Abre(R, SR_DSGN_NOMBRE_NO_ASCII_BINARIO_FMT) and R.Contains('BotónÑ (line 3)') and (Crudo(Noascii) = NoasciiB),
      Copy(R, 1, 300));
  end;
  // ...y el mismo nombre CON BOM: el parser si lo lee, y dcc lo compila con el nombre en UTF-8 (medido el 13-oct: el TPF0 de
  // to-binary es el de dcc byte a byte). Lo negaba el camino propio de to-binary (M2)
  var NoasciiU := Base + '\NombreNoAsciiBom.dfm';
  var NoasciiUB := #$EF#$BB#$BF + AUtf8('object FormN: TFormN'#13#10'  ClientHeight = 10'#13#10'  object BotónÑ: ' +
      'TButton'#13#10'    Left = 8'#13#10'  end'#13#10'end'#13#10);
  EscribeCrudo(NoasciiU, NoasciiUB);
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', NoasciiU]);
  var BinN := Crudo(NoasciiU);
  Check('el mismo nombre no ASCII CON BOM: to-binary convierte, con el nombre en UTF-8 como dcc', not Fallo(R) and
    (Copy(BinN, 1, 3) = 'ÿ'#10#0) and BinN.Contains(AUtf8('BotónÑ')), Dice([Copy(R, 1, 200), Copy(BinN, 1, 40)]));
  // the IDE can save a TEXT form in UTF-16 (editor encoding menu): it starts with FF FE, and "starts with $FF" used to mean
  // binary. The real binary starts with the resource header FF 0A 00.
  var U16 := Base + '\Utf16.dfm';
  EscribeCrudo(U16, #$FF#$FE + AUtf16('object FormU: TFormU'#13#10'  Caption = ''u'''#13#10'  ClientHeight = 10'#13#10 +
    '  ClientWidth = 10'#13#10'end'#13#10));
  Check('fixture UTF-16 LE empieza por FF FE', Copy(Crudo(U16), 1, 2) = 'ÿþ', '');
  R := Llama('delphi_designer', ['command', 'to-text', 'path', U16]);
  // (A28 de la 1.23) el IDE no carga un form de texto en UTF-16: to-text lo deja como lo escribe el IDE, en ASCII; NO lo toma
  // por binario (no dice DSGN-044)
  Check('texto UTF-16 NO se toma por binario: to-text lo deja en el texto que escribe el IDE (DSGN-170)',
    Abre(R, SN_DESIGNER_TOTEXT_ANCHO_FMT), Copy(R, 1, 160));
  Check('...y en disco queda en ASCII, sin el BOM de UTF-16', Crudo(U16).StartsWith('object FormU: TFormU'#13#10),
    Copy(Crudo(U16), 1, 20));
  // and a UTF-16 text form is READ, EDITED and WRITTEN BACK as UTF-16 by ONE detector (Lsp.Deteccion.DetectEnc). Until 24-sep
  // two detectors lived side by side: search read UTF-16 through its own BOM branch, delphi_read did not (and its NUL-byte
  // gate took UTF-16 for a binary). LE with an accent, BE too.
  EscribeCrudo(U16, #$FF#$FE + AUtf16('object FormU: TFormU'#13#10'  Caption = ''acento: código'''#13#10'  ClientHeight = 10'#13#10'  ClientWidth = 10'#13#10'end'#13#10));
  R := Llama('delphi_read', ['path', U16]);
  Check('delphi_read lee el UTF-16 LE y lo dice', R.Contains('encoding=utf16-le') and
    R.Contains('Caption = ''acento: código'''), Copy(R, 1, 200));
  Check('...con sus CRLF y sus 2 bytes altos (medido sobre el cuerpo UTF-8; 1.13.0: limpio, "audit=clean")',
    R.Contains('eol=CRLF') and R.Contains('audit=clean accents=2'), Copy(R, 1, 200));
  R := Llama('delphi_search', ['root', U16, 'query', 'código']);
  Check('delphi_search lo encuentra con el acento', R.Contains('"total":1') and R.Contains('"line":2'), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', U16, 'old', '  ClientHeight = 10', 'new', '  ClientHeight = 11']);
  Check('delphi_edit edita el UTF-16 LE', Abre(R, SK_EDIT_ESCRITO_EN_FMT) and R.Contains('encoding=utf16-le'), Copy(R, 1, 200));
  var B := Crudo(U16);
  Check('...y en disco sigue UTF-16 LE con BOM, CRLF, acento y el cambio', (Copy(B, 1, 2) = 'ÿþ') and
    (DeUtf16(B.Substring(2)) = 'object FormU: TFormU'#13#10'  Caption = ''acento: código'''#13#10'  ClientHeight = ' +
        '11'#13#10'  ClientWidth = 10'#13#10'end'#13#10), Dice([Copy(B, 1, 400)]));
  R := Llama('delphi_designer', ['command', 'lint', 'path', U16]);
  // (A28 de la 1.23) el IDE no carga un form de texto en UTF-16 ni en UTF-32 (su disenador: "Invalid stream format", medido el
  // 24-oct-2026) y dcc no lo compila (E2161, 9-oct): lint lo niega con la salida; daba CLEAN porque lo convertia
  Check('delphi_designer lint sobre el UTF-16: DSGN-122 con la salida (command=to-text), no CLEAN',
    Abre(R, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and R.Contains('command=to-text'), Copy(R, 1, 400));
  var U32 := Base + '\FormU32.dfm';
  EscribeCrudo(U32, #0#0'þÿ' + Codifica('object FormV: TFormV'#13#10'  Caption = ''código'''#13#10'end'#13#10, 'utf-32-be'));
  R := Llama('delphi_designer', ['command', 'lint', 'path', U32]);
  Check('...lint de un form UTF-32 BE: la misma negativa, con su codificacion', Abre(R, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and
    R.Contains('utf32-be'), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'preview', 'path', U32]);
  Check('...y preview lo niega antes de buscar el renderizador (DSGN-122)', Rechazado(R) and
    Abre(R, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT), Copy(R, 1, 400));
  var FA := Base + '\FormAnsi.dfm';
  EscribeCrudo(FA, 'object FormA: TFormA'#13#10'  Caption = ''código'''#13#10'end'#13#10);
  R := Llama('delphi_designer', ['command', 'lint', 'path', FA]);
  Check('...un form ANSI no lleva la nota', Abre(R, SN_DESIGNER_LINT_OK_FMT) and not Es(R, SN_DSGN_FORM_ANCHO_FMT),
    Copy(R, 1, 400));
  var U16be := Base + '\notas_be.txt';
  EscribeCrudo(U16be, 'þÿ' + Codifica('uno'#13#10'dos: canción'#13#10'tres'#13#10, 'utf-16-be'));
  R := Llama('delphi_textedit', ['path', U16be, 'old', 'tres', 'new', 'tres (editada)']);
  Check('delphi_textedit edita un UTF-16 BE (antes: "parece BINARIO")', R.Contains('encoding=utf16-be') and not Fallo(R),
    Copy(R, 1, 200));
  B := Crudo(U16be);
  Check('...y en disco sigue UTF-16 BE con BOM y el acento', (Copy(B, 1, 2) = 'þÿ') and
    (Descodifica(Copy(B, 3, MaxInt), 'utf-16-be') = 'uno'#13#10'dos: canción'#13#10'tres (editada)'#13#10), Dice([Copy(B, 1, 400)]));
  var EXEBIN := Base + '\no_texto.bin';
  EscribeCrudo(EXEBIN, DupeString('MZ'#$0090#0#3#0#0#0, 64));
  R := Llama('delphi_read', ['path', EXEBIN]);
  Check('un binario de verdad sigue RECHAZADO por NUL (regla unica, 64 KB)', Rechazado(R) and
    Es(R, SR_EDIT_FICHERO_BINARIO_NUL_FMT), Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', EXEBIN, 'old', 'MZ', 'new', 'ZZ']);
  Check('...tambien en delphi_textedit, la misma regla', Rechazado(R) and Es(R, SR_TEXT_PARECE_BINARIO_FMT), Copy(R, 1, 200));
  // .fmx is always text; a damaged binary is refused with the reason
  var FMX := Base + '\Vista.fmx';
  Escribe(FMX, Crlf('''
    object Form1: TForm1
      Caption = 'x'
    end

    '''));
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', FMX]);
  Check('.fmx: to-binary rechazado (siempre texto)', Rechazado(R) and Es(R, SR_DESIGNER_FMX_ALWAYS_TEXT) and
    R.Contains('.fmx'), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'to-text', 'path', FMX]);
  Check('.fmx: to-text rechazado (siempre texto)', Rechazado(R) and Es(R, SR_DESIGNER_FMX_ALWAYS_TEXT) and R.Contains('.fmx'),
    Copy(R, 1, 200));
  var BAD := Base + '\Roto.dfm';
  EscribeCrudo(BAD, 'ÿ'#10#0'TROTO'#0'0'#16#16#0#0#0'TPF0basura sin sentido');
  R := Llama('delphi_designer', ['command', 'tree', 'path', BAD]);
  Check('binario danado: RECHAZADO con motivo', Abre(R, SR_DSGN_BINARIO_DANADO_FMT) and R.Contains('Stream read error'),
    Copy(R, 1, 200));
  // (revisor de baterias, 18-oct-2026) SU negativa, la del binario danado: una cualquiera (la puerta NUL de delphi_read, un
  // parametro) pasaba; e "intacto" son los bytes enteros
  var BADBytes := Crudo(BAD);
  R := Llama('delphi_read', ['path', BAD]);
  Check('delphi_read de un binario danado: RECHAZADO como binario danado (DSGN-044)', Es(R, SR_DSGN_BINARIO_DANADO_FMT),
    Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'to-text', 'path', BAD]);
  Check('to-text de un binario danado: RECHAZADO (DSGN-044), fichero intacto', Es(R, SR_DSGN_BINARIO_DANADO_FMT) and
    (Crudo(BAD) = BADBytes), Copy(R, 1, 200));
  // T7 (segunda revision de la 1.17.0): binarios escritos por el IDE, no por nuestro escritor. Todos los de arriba los escribe
  // to-binary, asi que si nuestra cabecera de recurso se desviara de la del IDE nada lo veria. Dos de la instalacion: un form
  // con su recurso (FF 0A 00, banderas 0x1030) y uno heredado (el prefijo de un inherited). to-text y to-binary tienen que
  // devolver los MISMOS bytes. Es una GUARDA (la 1.17.0 ya los devuelve iguales, medido el 9-oct): vigila que nuestro escritor
  // no se aparte del IDE.
  for var Rel in ['DUnit\Contrib\XPGen\xpmain.dfm', 'DUnit\examples\embeddable\EmbeddableGUITestRunner.dfm'] do
  begin
    var Orig := RaizDelIde(Srv) + '\source\' + Rel;
    if not TFile.Exists(Orig) then
    begin
      Writeln(Format('NOTA: %s no esta en esta instalacion; T7 saltado para el', [Rel]));
      Continue;
    end;
    var Copia := Base + '\' + 'ide-' + ExtractFileName(Rel);
    CopiaFichero(Orig, Copia);
    var Ide := Crudo(Copia);
    R1 := Llama('delphi_designer', ['command', 'to-text', 'path', Copia]);
    R2 := Llama('delphi_designer', ['command', 'to-binary', 'path', Copia]);
    Check(Format('T7 %s del IDE: to-text y to-binary devuelven sus mismos bytes', [ExtractFileName(Rel)]),
      Abre(R1, SN_DESIGNER_TOTEXT_FMT) and Abre(R2, SN_DESIGNER_TOBINARY_FMT) and (Crudo(Copia) = Ide),
      Dice([Copy(R1, 1, 120), Copy(R2, 1, 120)]));
  end;
  // la regla de ida y vuelta de los escritores tambien en to-binary (revisor propio de la 4.1, 9-oct-2026): un form ROTO -un
  // BOM de UTF-8 con el cuerpo en CP1252- se convertiria, con el lector tolerante, con U+FFFD donde estan sus acentos (la 1.17
  // reventaba: SYS-006). Se niega (EDIT-038) sin tocar un byte
  var Roto := Base + '\FRoto.dfm';
  var Roto_2 := 'ï»¿object FRoto: TForm'#13#10'  Caption = ''gestión'''#13#10'end'#13#10;
  EscribeCrudo(Roto, Roto_2);
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', Roto]);
  Check('to-binary de un form roto (BOM de UTF-8 y cuerpo CP1252): EDIT-038 y no toca un byte',
    Es(R, SR_EDIT_BYTES_NO_VUELVEN_FMT) and (Crudo(Roto) = Roto_2), Copy(R, 1, 300));
  // un BINARIO con un NOMBRE no ASCII (TPF0 a mano: to-binary no los escribe, DSGN-120): ObjectBinaryToText pone delante el
  // BOM de UTF-8, y el conversor lo dejaba en el texto - tree no leia la raiz y to-text se negaba con EDIT-122 (revisor propio
  // de la 4.1, medido). to-text lo escribe en UTF-8 CON BOM, como el IDE
  var Nomb := Base + '\FNombre.dfm';
  EscribeCrudo(Nomb, 'TPF0' + #5'TForm' + #6'BotÃ³n' + #0#0);
  R := Llama('delphi_designer', ['command', 'tree', 'path', Nomb]);
  Check('tree de un binario con un nombre no ASCII: lee su raiz (TForm)', R.Contains('TForm') and
    not R.Replace(' ', '').Contains('"class":""'), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'to-text', 'path', Nomb]);
  var BLeido := Crudo(Nomb);
  Check('to-text de un binario con un nombre no ASCII: UTF-8 CON BOM, como el IDE (era EDIT-122)',
    Abre(R, SN_DESIGNER_TOTEXT_FMT) and BLeido.StartsWith('ï»¿object BotÃ³n: TForm'),
    Dice([Copy(R, 1, 200), Copy(BLeido, 1, 40)]));
  // V71 (1.23.1): to-text, to-binary y la lectura al vuelo, como el IDE de 32 bits. El conversor (ObjectBinaryToText /
  // ObjectTextToResource) corria EN EL SERVIDOR, Win64, donde Extended es Double: to-text escribia 17 decimales y otras cifras
  // (0.40000000596046440 donde el IDE escribe 0.400000005960464500) y to-binary otros bytes (el valor redondeado a Double).
  // Medido el 27-oct con convert.exe, el conversor del propio IDE, que aqui es el oraculo: lo que escribe y lo que lee el
  // servidor tiene que ser byte a byte lo suyo.
  Conv := RaizDelIde(Srv) + '\bin\convert.exe';
  if not TFile.Exists(Conv) then
    Writeln('NOTA: sin convert.exe en esta instalacion; V71 saltado')
  else
  begin
    var V71TXT := FormFlotantes('0.400000005960464500');
    var Bin := Base + '\V71ide-bin.dfm';
    EscribeCrudo(Bin, V71TXT);
    var Ok := Convert('-b', Bin);
    var V71BIN := Crudo(Bin);
    var Txt := Base + '\V71ide-txt.dfm';
    EscribeCrudo(Txt, V71BIN);
    Ok := Convert('-t', Txt) and Ok;
    var V71IDE := Crudo(Txt);
    Check('V71 oraculo: convert.exe convierte en los dos sentidos, con 18 decimales', Ok and
      (Copy(V71BIN, 1, 3) = 'ÿ'#10#0) and V71IDE.Contains('Simple = 0.400000005960464500'),
      Dice([Ok, Copy(V71BIN, 1, 8), Copy(V71IDE, 1, 200)]));
    var P := Base + '\V71a.dfm';
    EscribeCrudo(P, V71BIN);
    R := Llama('delphi_designer', ['command', 'to-text', 'path', P]);
    Check('V71 to-text: el texto que escribe el IDE de 32 bits, byte a byte', Abre(R, SN_DESIGNER_TOTEXT_FMT) and
      (Crudo(P) = V71IDE), Dice([Copy(R, 1, 150), Copy(Crudo(P), 1, 300)]));
    P := Base + '\V71b.dfm';
    EscribeCrudo(P, V71TXT);
    R := Llama('delphi_designer', ['command', 'to-binary', 'path', P]);
    Check('V71 to-binary: los bytes que escribe el IDE de 32 bits', Abre(R, SN_DESIGNER_TOBINARY_FMT) and (Crudo(P) = V71BIN),
      Dice([Copy(R, 1, 400), Copy(P, 1, 400)]));
    // un form ANCHO (texto UTF-16) va del parser al conversor: el mismo texto
    P := Base + '\V71e.dfm';
    EscribeCrudo(P, 'ÿþ' + AUtf16(V71TXT));
    R := Llama('delphi_designer', ['command', 'to-text', 'path', P]);
    Check('V71 to-text de un form ancho (UTF-16): tambien el texto del IDE de 32 bits',
      Abre(R, SN_DESIGNER_TOTEXT_ANCHO_FMT) and (Crudo(P) = V71IDE), Dice([Copy(R, 1, 150), Copy(Crudo(P), 1, 300)]));
    // la lectura al vuelo, por EL mismo conversor: lo que ensena el IDE
    P := Base + '\V71c.dfm';
    EscribeCrudo(P, V71BIN);
    R := Llama('delphi_read', ['path', P]);
    Check('V71 delphi_read de un binario: los flotantes como los ensena el IDE',
      R.Contains('|  Simple = 0.400000005960464500') and R.Contains('|  Largo = 1234.567890123457000000'), Copy(R, 1, 500));
    R := Llama('delphi_designer', ['command', 'get', 'path', P, 'component', 'FormF']);
    Check('V71 get de un binario: los mismos', R.Contains('Simple = 0.400000005960464500'), Copy(R, 1, 400));
    // (revisor de baterias de la 1.27) por su parametro (root) y por SUS aciertos: 'V71c.dfm' in r lo cumplia tambien una nota
    // o un eco que nombrara el fichero sin haberlo encontrado
    R := Llama('delphi_search', ['root', Base, 'query', 'Simple = 0.400000005960464500']);
    Check('V71 delphi_search los encuentra dentro del binario', Alguno(Aciertos(TJson.De(R)), function(const H: TJson): Boolean
begin
  Result := H.Debe('path').Txt.ToLower.EndsWith('\v71c.dfm');
end), Copy(R, 1, 400));
    // dos binarios que solo se diferencian en un flotante (mismo tamano, misma cabecera): cada uno con el suyo. La cache del
    // texto va por sus bytes
    var P2 := Base + '\V71d.dfm';
    EscribeCrudo(P2, FormFlotantes('0.250000000000000000'));
    Convert('-b', P2);
    R1 := Llama('delphi_read', ['path', P]);
    R2 := Llama('delphi_read', ['path', P2]);
    Check('V71 dos binarios que difieren en un flotante: cada uno lee el suyo', (Length(Crudo(P2)) = Length(V71BIN)) and
      R1.Contains('|  Simple = 0.400000005960464500') and R2.Contains('|  Simple = 0.250000000000000000'),
      Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  end;
  Cierra(Srv);
  // con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
end;

initialization
  Apunta('designer_binary', 'designer-binary battery', TDesignerBinary);

end.
