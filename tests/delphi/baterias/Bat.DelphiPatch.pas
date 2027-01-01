unit Bat.DelphiPatch;

{ End-to-end battery for the delphi_edit / delphi_read MCP tools.

  Talks real MCP over stdio to the built server and exercises every safety
  gate against throwaway fixtures (never against real project code). Verifies
  results at BYTE level: encoding preservation is the whole point.

  De tests\python\test_delphi_patch.py. }

interface

implementation

uses
  Bat.Ide, System.IOUtils, System.DateUtils, System.SysUtils, Winapi.Windows, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_CRLF = #13#10;
  GESTORIA = 'gestoría';

type
  TDelphiPatch = class(TPrueba)
  strict private
    DIR: string;
    function Impl(const TLeido: string): string;
    function Decl(const TLeido: string): string;
    function Eco(const TLeido: string): string;
    function FechasDelOriginal(const Ruta: string; Cuando: TDateTime): Boolean;
    procedure Ascii(out ASale1: string; out ASale2: string; const NombreLeido: string);
    procedure IntactoTras(const NombreLeido: string; const Ruta: string; const OrigLeido: string; const Salida: string; const Codigo: string = SR_EDIT_BYTES_NO_VUELVEN_FMT);
    function SinPendientes(const PvLeido: string): Boolean;
    procedure Ascii2(out ASale1: string; out ASale2: string; const NombreLeido: string);
    function Final_(const B0: string): string;
    function Llaves(const NombreLeido: string): string;
  public
    procedure Mide; override;
  end;

function TDelphiPatch.Impl(const TLeido: string): string;
begin
  Result := TLeido.Substring(TLeido.IndexOf('implementation'));
end;

function TDelphiPatch.Decl(const TLeido: string): string;
begin
  Result := Copy(TLeido, 1, TLeido.IndexOf('implementation'));
end;

{ Las lineas numeradas (N|contenido) que el eco relee del disco: se sacan por su forma, no partiendo por la frase que las presenta (el dia que se tradujo, el split lo devolvia todo y los checks seguian verdes). }
function TDelphiPatch.Eco(const TLeido: string): string;
begin
  Result := string.Join(#10, Todas(TLeido, '(?m)' + '^ *\d+\|.*$'));
end;

function TDelphiPatch.FechasDelOriginal(const Ruta: string; Cuando: TDateTime): Boolean;
begin
  TFile.SetCreationTimeUtc(Ruta, Cuando);
  TFile.SetLastWriteTimeUtc(Ruta, Cuando);
  Result := TFile.GetCreationTimeUtc(Ruta) = TFile.GetLastWriteTimeUtc(Ruta);
end;

procedure TDelphiPatch.Ascii(out ASale1: string; out ASale2: string; const NombreLeido: string);
begin
  var PLeido := DIR + '\' + NombreLeido;
  var BLeido := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  Texto = ' +
      '''Accion'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10,
    [AUtf8(NombreLeido.Substring(0, Length(NombreLeido) - 4))]);
  EscribeCrudo(PLeido, BLeido);
  ASale1 := PLeido;
  ASale2 := BLeido;
end;

procedure TDelphiPatch.IntactoTras(const NombreLeido: string; const Ruta: string; const OrigLeido: string; const Salida: string; const Codigo: string = SR_EDIT_BYTES_NO_VUELVEN_FMT);
begin
  Check(Format('ida y vuelta: %s se niega (EDIT-038) y no toca un byte', [NombreLeido]), Es(Salida, Codigo) and
    (Crudo(Ruta) = OrigLeido), Dice([Copy(Salida, 1, 300), Copy(Crudo(Ruta), 1, 60)]));
end;

function TDelphiPatch.SinPendientes(const PvLeido: string): Boolean;
begin
  try
    Exit((TJson.Cargado(PvLeido)['unresolved'].Num = 0));
  except
    Exit(False);
  end;
end;

procedure TDelphiPatch.Ascii2(out ASale1: string; out ASale2: string; const NombreLeido: string);
begin
  var PLeido := DIR + '\' + NombreLeido;
  var BLeido := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ''Accion'';'#13#10'  B = ' +
      '''x'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, [AUtf8(NombreLeido.Substring(0, Length(NombreLeido) - 4))]);
  EscribeCrudo(PLeido, BLeido);
  ASale1 := PLeido;
  ASale2 := BLeido;
end;

function TDelphiPatch.Final_(const B0: string): string;
begin
  Result := 'ï»¿' + B0.Replace('''Accion''', AUtf8('''Acción''')).Replace('''x''', AUtf8('''Ω'''));
end;

function TDelphiPatch.Llaves(const NombreLeido: string): string;
begin
  var PLeido := DIR + '\' + NombreLeido;
  EscribeCrudo(PLeido, 'unit ' + AUtf8(NombreLeido.Substring(0, Length(NombreLeido) - 4)) +
    ';'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'{ Un comentario de llaves'#13#10'  de varias ' +
        'lineas: la linea del medio'#13#10'  se edita aparte. }'#13#10'procedure ' +
        'P;'#13#10'begin'#13#10'end;'#13#10#13#10'{ uno viejo {con otra} lejos }'#13#10#13#10'end.'#13#10);
  Result := PLeido;
end;

procedure TDelphiPatch.Mide;
var
  Como: string;
  Fuera: TArray<string>;
  Nom: string;
  Nombre: string;
  P: string;
  Queda: string;
  Usos: TArray<string>;
begin
  // sus fixtures son CP1252 (gestoría, el 0xF3 del IDE, lo que cabe y lo que no): en otra ANSI lo dice y no mide (r5-L4); las
  // otras paginas, LspTests.Encodings
  SoloEnLa1252;
  // su propia copia del servidor (antes corria el compilado EN SU SITIO: sus logs y su __delphi-temp caian en la carpeta de
  // build), fuera de la jaula
  DIR := Base + '\jail';
  CreaCarpeta(DIR);
  var PAS := DIR + '\Dummy.pas';
  var DFM := DIR + '\Bin.dfm';
  // The REAL on-disk binary form (IDE / convert.exe, measured 2026-08-21): a 16-bit resource wrapper - $FF, word len,
  // UPPERCASED name, NUL, size, then the TPF0 stream. TPF0 is NOT at offset 0 in this shape.
  var DFMFF := DIR + '\BinRes.dfm';
  // gestoría — CP1252 high byte
  var SRC := string.Join(LA_CRLF, ['unit Dummy;', '', 'interface', '', 'procedure Saludar;', '', 'implementation', '',
    'procedure Saludar;', 'begin', '  X := 1;', '  Writeln(''gestoría'');', 'end;', '', 'procedure Otro;', 'begin',
    '  X := 1;', 'end;', '', 'end.', '']);
  EscribeCrudo(PAS, AAnsi(SRC));
  EscribeCrudo(DFM, 'TPF0' + 'binarydata');
  EscribeCrudo(DFMFF, 'ÿ'#10#0'TFORMX'#0'0'#16#$0086#3#0#0'TPF0binarydata');
  var Orig := Crudo(PAS);
  // v0.98: sin jaula declarada = solo lectura. La jaula es SIEMPRE la de la bateria: antes un DELPHI_MCP_ROOTS de quien la
  // lanzaba ganaba (setdefault)
  Arranca(['DELPHI_MCP_ROOTS=' + DIR]);
  Exige(Srv.Inicio <> '', 'no initialize response');
  // read
  var Sale := Llama('delphi_read', ['path', PAS]);
  Check('read: detecta cp1252+CRLF', Sale.Contains('encoding=cp1252') and Sale.Contains('eol=CRLF'), Sale);
  Check('read: acentos correctos', Sale.Contains(GESTORIA), Sale);
  // edit happy path + byte-level verification
  Sale := Llama('delphi_edit', ['path', PAS, 'old', Format('  Writeln(''%s'');', [GESTORIA]), 'new',
    Format('  Writeln(''%s moderna'');', [GESTORIA])]);
  Check('edit: escribe', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT), Sale);
  var Nb := Crudo(PAS);
  Check('edit: bytes cp1252 intactos', Nb.Contains('gestoría moderna'), Copy(Nb, 1, 60));
  Check('edit: sin BOM, CRLF', not Nb.StartsWith('ï') and Copy(Nb, 1, 20).Contains(#13#10));
  // rejection gates Se afirma el CONTRATO, no la redaccion. Desde la 1.20 (EDIT-001) un ancla de VARIAS lineas en un edit
  // suelto es un BLOQUE, como en edits; este aparece DOS veces (Saludar y Otro): se niega como bloque repetido, sin escribir,
  // y dice como desempatar. El que se aplica lo mide test_ancla_bloque_120.
  var Antes := Crudo(PAS);
  Sale := Llama('delphi_edit', ['path', PAS, 'old', 'begin'#10'  X := 1;', 'new', 'x']);
  // SU negativa, la del BLOQUE ambiguo (EDIT-015): la de una linea (EDIT-077) tambien dice atline, y juzgar el bloque por su
  // primera linea seguia verde (revisor de baterias, 18-oct-2026)
  Check('gate: ancla multilinea repetida = bloque repetido, nada escrito', Es(Sale, SR_PATCH_BLOCK_AMBIGUOUS_FMT) and
    not Es(Sale, SR_PATCH_ANCHOR_MULTILINE) and (Crudo(PAS) = Antes) and
    (Sale.Contains('occurrence') or Sale.Contains('atline')), Sale);
  Sale := Llama('delphi_edit', ['path', PAS, 'old', '  Writeln(''inventada'');', 'new', 'x']);
  Check('gate: ancla inexistente', Rechazado(Sale) and Es(Sale, SR_ANCLA_NO_ESTA_FMT), Sale);
  Sale := Llama('delphi_edit', ['path', PAS, 'old', '  X := 1;', 'new', '  X := 2;']);
  Check('gate: ancla repetida lista lineas', Rechazado(Sale) and Es(Sale, SR_EDIT_ANCLA_NO_UNICA_FMT), Sale);
  // la SEGUNDA (linea 17): con atline=11, la primera, un atline ignorado -o tratado como occurrence 1- seguia verde; y se
  // miran los bytes (revisor de baterias, 18-oct-2026)
  Sale := Llama('delphi_edit', ['path', PAS, 'old', '  X := 1;', 'new', '  X := 2;', 'atline', 17]);
  var L := DeAnsi(Crudo(PAS)).Split([LA_CRLF]);
  Check('edit: atline desempata (cambia la 17 y la 11 sigue)', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT) and
    (L[16] = '  X := 2;') and (L[10] = '  X := 1;'), Dice([Sale, Junta(Tajada(L, 9, 18))]));
  Sale := Llama('delphi_edit', ['path', PAS, 'new', 'algo']);
  Check('gate: reescritura total prohibida', Rechazado(Sale) and Es(Sale, SR_EDIT_NEW_SIN_ANCLA), Sale);
  var AntesPas := Crudo(PAS);
  Sale := Llama('delphi_edit', ['path', PAS, 'old', 'procedure Otro;', 'new', 'procedure Otro; // marca ✔']);
  Check('gate: caracter fuera de cp1252 con consejo #$, y el fichero sin tocar', Rechazado(Sale) and
    Es(Sale, SR_EDIT_CARACTERES_NO_CABEN_FMT) and Sale.Contains('#$2714') and (Crudo(PAS) = AntesPas), Sale);
  Sale := Llama('delphi_edit', ['path', PAS, 'old', 'linea con '#$FFFD, 'new', 'x']);
  Check('gate: U+FFFD en un ancla que no esta: la negativa lo dice', Rechazado(Sale) and Es(Sale, SN_ANCLA_LLEVA_FFFD), Sale);
  var AntesDfm := Crudo(DFM);
  var AntesFf := Crudo(DFMFF);
  Sale := Llama('delphi_edit', ['path', DFM, 'old', 'a', 'new', 'b']);
  Check('gate: designer binario TPF0, y sus bytes sin tocar', Rechazado(Sale) and
    Es(Sale, SR_EDIT_BINARIO_FIRMA_TPF0_ENVOLTORIO_FMT) and (Crudo(DFM) = AntesDfm), Sale);
  Sale := Llama('delphi_edit', ['path', DFMFF, 'old', 'a', 'new', 'b']);
  Check('gate: designer binario con envoltorio $FF (formato real del IDE), y sus bytes sin tocar', Rechazado(Sale) and
    Es(Sale, SR_EDIT_BINARIO_FIRMA_TPF0_ENVOLTORIO_FMT) and (Crudo(DFMFF) = AntesFf), Sale);
  Sale := Llama('delphi_edit', ['path', DIR + '\__history\x.pas', 'old', 'a', 'new', 'b']);
  Check('gate: __history vetado', Rechazado(Sale) and Es(Sale, SR_GUARD_DEAD_IDE), Sale);
  // mojibake en el texto nuevo (en un CP1252 con otros acentos el fichero se sigue leyendo como CP1252 - como lo leen el IDE y
  // dcc -: se escribe, y se avisa)
  Sale := Llama('delphi_edit', ['path', PAS, 'old', 'procedure Otro;', 'new', 'procedure Otro; // gestorÃ³n']);
  Check('aviso: mojibake en texto nuevo', Es(Sale, SN_EDIT_FIRMA_MOJIBAKE_NUEVO), Sale);
  Llama('delphi_edit', ['path', PAS, 'old', 'procedure Otro; // gestorÃ³n', 'new', 'procedure Otro;']);
  // ...y en un UTF-8 tambien
  var U8N := DIR + '\MojiNuevo.pas';
  EscribeCrudo(U8N, AUtf8('unit MojiNuevo;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ' +
      '''Caña'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  Sale := Llama('delphi_edit', ['path', U8N, 'old', '  A = ''Caña'';', 'new', '  A = ''gestorÃ³n'';']);
  Check('aviso: mojibake en texto nuevo (en un UTF-8, que se sigue leyendo igual)', Es(Sale, SN_EDIT_FIRMA_MOJIBAKE_NUEVO),
    Sale);
  // ...y el de una lectura Latin-1 (la E acentuada mayuscula leida asi es U+00C3 U+0089): con el byte CP1252 del codificador
  // solo, dejo de verse (revisor propio, 9-oct-2026). En un fichero UTF-8: en uno CP1252 un U+0089 ni siquiera se escribe
  var U8M := DIR + '\MojiU8.pas';
  EscribeCrudo(U8M, AUtf8('unit MojiU8;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ' +
      '''Caña'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  Sale := Llama('delphi_edit', ['path', U8M, 'old', '  A = ''Caña'';', 'new', '  A = ''CAFÃ'#$0089''';']);
  Check('aviso: mojibake de una lectura Latin-1 (U+00C3 U+0089 por la E acentuada mayuscula)',
    Es(Sale, SN_EDIT_FIRMA_MOJIBAKE_NUEVO), Sale);
  // semantic insert
  var Code := '''
    procedure Nueva;
    begin
      Writeln('nueva');
    end;
    ''';
  Sale := Llama('delphi_edit', ['path', PAS, 'insert', 'rutina-global', 'code', Code]);
  Check('insert: rutina-global', Sale.Contains('INSERT rutina-global') and Es(Sale, SK_EDIT_ESCRITO_EN_FMT), Sale);
  var Txt := DeAnsi(Crudo(PAS));
  Check('insert: colocada antes del end.', Txt.TrimRight.EndsWith('end.') and Txt.Contains('procedure Nueva;'), Cola(Txt, 90));
  Sale := Llama('delphi_edit', ['path', PAS, 'insert', 'rutina-global', 'code', 'procedure Mala;'#10'begin'#10'end']);
  Check('gate: end sin punto y coma', Rechazado(Sale) and Es(Sale, SR_EDIT_BLOQUE_TERMINA_END_SIN), Sale);
  Sale := Llama('delphi_edit', ['path', PAS, 'insert', 'rutina-global', 'code', 'x := 1;'#10'end;']);
  Check('gate: code sin firma de rutina', Rechazado(Sale) and Es(Sale, SR_EDIT_BLOQUE_NO_EMPIEZA_FIRMA_FMT), Sale);
  Sale := Llama('delphi_edit', ['path', PAS, 'insert', 'rutina-global', 'code', '''
    procedure P;
    begin
    end;
    end.
    ''']);
  Check('gate: code con end.', Rechazado(Sale) and Es(Sale, SR_EDIT_BLOQUE_TRAE_END_SOLO), Sale);
  // insert metodo: both halves
  var Mcode := '''
    procedure Ping;
    begin
      // nada
    end;
    ''';
  Sale := Llama('delphi_edit', ['path', PAS, 'insert', 'metodo', 'code', Mcode, 'inclass', 'TCosa']);
  Check('insert metodo: clase inexistente rechaza', Rechazado(Sale) and Es(Sale, SR_EDIT_ENCUENTRO_CLASS_FMT), Sale);
  var CLS := DIR + '\ConClase.pas';
  EscribeCrudo(CLS, AAnsi(string.Join(LA_CRLF, ['unit ConClase;', '', 'interface', '', 'type', '  TCosa = class', '  private',
    '    FValor: Integer;', '  public', '    procedure Existente;', '  end;', '', 'implementation', '',
    'procedure TCosa.Existente;', 'begin', 'end;', '', 'end.', ''])));
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'code', Mcode, 'inclass', 'TCosa', 'visibility', 'public']);
  Check('insert metodo: DOS mitades', Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT), Sale);
  var Ctx := DeAnsi(Crudo(CLS));
  Check('insert metodo: declaracion en clase', Ctx.Contains('    procedure Ping;') and
    (Ctx.IndexOf('procedure Ping;') < Ctx.IndexOf('implementation')), Ctx);
  Check('insert metodo: implementacion cualificada', Ctx.Contains('procedure TCosa.Ping;') and Ctx.TrimRight.EndsWith('end.'),
    Cola(Ctx, 120));
  // la firma con su comentario DELANTE en la misma linea se cualifica igual (1.10.0: la firma se busca en la vista del codigo;
  // la clase se ponia con '^procedure' sobre el texto y se quedaba sin poner)
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'code', '{ la doc } procedure Pong;'#10'begin'#10'end;',
    'inclass', 'TCosa', 'visibility', 'public']);
  Ctx := DeAnsi(Crudo(CLS));
  Check('insert metodo: la firma con su comentario delante, cualificada',
    Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and Ctx.Contains('{ la doc } procedure TCosa.Pong;'),
    Copy(Sale, 1, 300) + ' | ' + Cola(Ctx, 200));
  // INSERT metodo: la cabecera entera (1.11.2). Se rechazaba con EDIT-070 un bloque con atributos delante ([Test], visto en la
  // VM 13.2) o un 'class procedure', y la firma se cortaba en su primer ';': 'virtual;' iba a la implementacion (E2070) y la
  // declaracion salia sin el, contestando "las dos mitades". Medido con dcc (sonda, 3-oct-2026): en la implementacion un
  // atributo compila y la RTTI NO lo ve, y la implementacion sin directivas compila con todas; lo que corre de verdad lo mide
  // test_delphi_test.
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code', '''
    [Test]
    [TestCase('a', '1,2')]
    procedure ConAtrib;
    begin
    end;
    ''']);
  Ctx := DeAnsi(Crudo(CLS));
  Check('INSERT metodo con atributos: DOS mitades, los atributos encima de la DECLARACION',
    Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    Decl(Ctx).Contains('    [Test]'#13#10'    [TestCase(''a'', ''1,2'')]'#13#10'    procedure ConAtrib;'#13#10),
    Copy(Sale, 1, 300) + ' | ' + Ctx);
  Check('INSERT metodo con atributos: la implementacion SIN ellos (alli la RTTI no los ve)',
    Impl(Ctx).Contains('procedure TCosa.ConAtrib;'#13#10'begin'#13#10'end;') and not Impl(Ctx).Contains('[Test'), Impl(Ctx));
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code',
    '[Test] procedure EnLinea;'#10'begin'#10'end;']);
  Ctx := DeAnsi(Crudo(CLS));
  Check('INSERT metodo con el atributo en la MISMA linea que la firma: cada uno a su sitio',
    Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    Decl(Ctx).Contains('    [Test]'#13#10'    procedure EnLinea;'#13#10) and
    Impl(Ctx).Contains('procedure TCosa.EnLinea;'#13#10'begin'#13#10'end;') and not Impl(Ctx).Contains('[Test]'),
    Copy(Sale, 1, 300) + ' | ' + Ctx);
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code', '''
    class function Cuenta: Integer;
    begin
      Result := 0;
    end;
    ''']);
  Ctx := DeAnsi(Crudo(CLS));
  Check('INSERT metodo: un class function entra (era EDIT-070) y se cualifica detras de function',
    Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and Decl(Ctx).Contains('    class function Cuenta: Integer;'#13#10) and
    Impl(Ctx).Contains('class function TCosa.Cuenta: Integer;'#13#10'begin'), Copy(Sale, 1, 300) + ' | ' + Ctx);
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code',
    'procedure Virt(A: Integer); virtual; overload;'#10'begin'#10'end;']);
  Ctx := DeAnsi(Crudo(CLS));
  Check('INSERT metodo con directivas: TODAS en la declaracion', Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    Decl(Ctx).Contains('    procedure Virt(A: Integer); virtual; overload;'#13#10), Copy(Sale, 1, 300) + ' | ' + Ctx);
  Check('INSERT metodo con directivas: la implementacion sin ninguna (con virtual es E2070)',
    Impl(Ctx).Contains('procedure TCosa.Virt(A: Integer);'#13#10'begin'#13#10'end;') and not Impl(Ctx).Contains('virtual'),
    Impl(Ctx));
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code', '''
    function Viejo: string;
      deprecated 'usa Nuevo; o no';
    begin
      Result := '';
    end;
    ''']);
  Ctx := DeAnsi(Crudo(CLS));
  Check('INSERT metodo: una directiva en la linea de abajo, con su cadena (y un ; dentro), entera a la declaracion',
    Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    Decl(Ctx).Contains('    function Viejo: string; deprecated ''usa Nuevo; o no'';'#13#10) and
    Impl(Ctx).Contains('function TCosa.Viejo: string;'#13#10'begin'#13#10'  Result := '''';'#13#10'end;') and
    not Impl(Ctx).Contains('deprecated'), Copy(Sale, 1, 300) + ' | ' + Ctx);
  var CAB := DIR + '\ConCabecera.pas';
  EscribeCrudo(CAB, string.Join(LA_CRLF, ['unit ConCabecera;', '', 'interface', '', 'type', '  TOtra = class', '  public',
    '    procedure SoloDecl;', '  end;', '', 'implementation', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', CAB, 'insert', 'metodo', 'inclass', 'TOtra', 'code', '''
    [Test]
    procedure SoloDecl; virtual;
    begin
    end;
    ''']);
  var SrcLeido := Crudo(CAB);
  Check('INSERT metodo con la declaracion YA puesta: solo la implementacion, sin directivas, y AVISA de lo que traia ' +
      'para la declaracion', Abre(Sale, SK_EDIT_INSERT_METODO_SOLO_IMPL_FMT) and Es(Sale, SN_EDIT_CABECERA_NO_ANADIDA_FMT) and
    Sale.Contains('|[Test] virtual;|') and Sale.Contains('line 8') and
    SrcLeido.Contains('procedure TOtra.SoloDecl;'#13#10'begin'#13#10'end;') and (Veces('procedure SoloDecl;', SrcLeido) = 1),
    Copy(Sale, 1, 500) + ' | ' + SrcLeido);
  var GLO := DIR + '\ConGlobal.pas';
  EscribeCrudo(GLO, string.Join(LA_CRLF, ['unit ConGlobal;', '', 'interface', '', 'implementation', '', 'end.', '']));
  var G0 := Crudo(GLO);
  Sale := Llama('delphi_edit', ['path', GLO, 'insert', 'rutina-global', 'code', 'class procedure Suelta;'#10'begin'#10'end;']);
  Check('INSERT rutina-global de un class procedure: RECHAZADO nombrando insert=metodo, sin escribir', Rechazado(Sale) and
    Es(Sale, SR_EDIT_RUTINA_GLOBAL_DE_CLASE_FMT) and Sale.Contains('metodo') and (Crudo(GLO) = G0), Copy(Sale, 1, 300));
  Sale := Llama('delphi_edit', ['path', GLO, 'insert', 'rutina-global', 'visible', True, 'code',
    'procedure Exporta(A: Integer); stdcall;'#10'begin'#10'end;']);
  SrcLeido := Crudo(GLO);
  Check('INSERT rutina-global visible con stdcall: la directiva en las DOS mitades (sin ella en el interface, E2037)',
    Abre(Sale, SK_EDIT_INSERT_RUTINA_ANTES_FMT) and
    SrcLeido.Contains('procedure Exporta(A: Integer); stdcall;'#13#10#13#10'implementation') and
    SrcLeido.Contains('procedure Exporta(A: Integer); stdcall;'#13#10'begin'#13#10'end;'), Copy(Sale, 1, 400) + ' | ' +
    SrcLeido);
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'inclass', 'TCosa', 'code', '[Test]'#10'begin'#10'end;']);
  Check('INSERT: atributos sin firma detras: EDIT-070 nombrando la linea que debia ser la firma', Rechazado(Sale) and
    Es(Sale, SR_EDIT_BLOQUE_NO_EMPIEZA_FIRMA_FMT) and Sale.Contains('|begin|'), Copy(Sale, 1, 300));
  Sale := Llama('delphi_edit', ['path', CLS, 'insert', 'metodo', 'inclass', 'TCosa', 'code', '''
    [Test
    procedure Roto;
    begin
    end;
    ''']);
  Check('INSERT: un corchete de atributo que no cierra: EDIT-070 nombrando el atributo', Rechazado(Sale) and
    Es(Sale, SR_EDIT_BLOQUE_NO_EMPIEZA_FIRMA_FMT) and Sale.Contains('|[Test|'), Copy(Sale, 1, 300));
  // insert metodo con un TIPO ANIDADO en la clase (medido 2026-09-22 en Lsp.Client: el primer 'end;' era el del tipo anidado y
  // la declaracion caia DENTRO de el, y la seccion 'public' pedida "no existia") ---
  var ANI := DIR + '\ConAnidado.pas';
  EscribeCrudo(ANI, AAnsi(string.Join(LA_CRLF, ['unit ConAnidado;', '', 'interface', '', 'type', '  TFuera = class',
    '  private type', '    TDentro = class', '      Valor: Integer;', '      constructor Create;', '    end;', '  private',
    '    FLista: TDentro;', '  public', '    procedure Existente;', '  end;', '', 'implementation', '',
    'constructor TFuera.TDentro.Create;', 'begin', 'end;', '', 'procedure TFuera.Existente;', 'begin', 'end;', '', 'end.',
    ''])));
  Sale := Llama('delphi_edit', ['path', ANI, 'insert', 'metodo', 'code', Mcode, 'inclass', 'TFuera', 'visibility', 'public']);
  // EDIT-105, y su segunda mitad escrita: la linea "--- Half 2: implementation '" de su formato
  Check('insert metodo con tipo anidado: DOS mitades', Es(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    Sale.Contains(TrozoDeFormato(SK_EDIT_INSERT_METODO_DOS_MITADES_FMT, 4)), Sale);
  Ctx := DeAnsi(Crudo(ANI));
  Check('insert metodo con tipo anidado: la declaracion cae en public, DESPUES del tipo anidado',
    Ctx.Contains('    procedure Ping;') and (Ctx.IndexOf('procedure Ping;') > Ctx.IndexOf('FLista: TDentro;')) and
    (Ctx.IndexOf('procedure Ping;') < Ctx.IndexOf('implementation')), Ctx);
  // una unit nueva: delphi_create (createunit salio de delphi_edit en la 1.28, B10)
  var NU := DIR + '\Naciente.pas';
  if Existe(NU) then
    Borra(NU);
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'Naciente', 'dir', DIR]);
  Check('unit suelta: crea', Abre(Sale, SN_CREATE_UNIT_SUELTA_FMT), Sale);
  var Nb2 := Crudo(NU);
  // la codificacion de un fuente NUEVO es la que pide el IDE de esta maquina (su DefaultFileFilter: el juez del servidor,
  // NewFileEncName): UTF-8 con BOM si es utf8toutf8, ANSI sin BOM si no. Era el BOM a mano
  var Utf8 := PrefiereUtf8;
  Check(Format('unit suelta: %s + CRLF + esqueleto (lo que pide el IDE)', [IfThen(Utf8, 'UTF-8 BOM', 'ANSI sin BOM')]),
    (Nb2.StartsWith('ï»¿') = Utf8) and Nb2.Contains(#13#10) and Nb2.Contains('unit Naciente;'), Copy(Nb2, 1, 40));
  // ...y la respuesta dice como nacio, con la etiqueta de delphi_read del mismo fichero (lo decia createunit)
  var R := Llama('delphi_read', ['path', NU]);
  var Enc := TRegEx.Match(R, 'encoding=(.+?)  eol=(\w+)');
  Check('unit suelta: la respuesta dice su codificacion y su salto como delphi_read', Enc.Success and
    Sale.Contains(Format('encoding %s, %s', [Enc.Groups[1].Value, Enc.Groups[2].Value])),
    Dice([Copy(Sale, 1, 300), Copy(R, 1, 120)]));
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'Naciente', 'dir', DIR]);
  Check('unit suelta: jamas sobreescribe', Rechazado(Sale) and Es(Sale, SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT), Sale);
  // eol=lf: el salto que pedia createunit, ahora de delphi_create (sin perder la funcion)
  var NL := DIR + '\NacienteLf.pas';
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'NacienteLf', 'dir', DIR, 'eol', 'lf']);
  var B: string;
  if Existe(NL) then
    B := Crudo(NL)
  else
    B := '';
  Check('unit suelta eol=lf: LF sin un CR y la respuesta lo dice', Abre(Sale, SN_CREATE_UNIT_SUELTA_FMT) and
    B.Contains(#10) and not B.Contains(#13) and Sale.Contains(', LF, '), Copy(Sale, 1, 300));
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'NacienteMac', 'dir', DIR, 'eol', 'mac']);
  Check('unit eol=mac: INVALID_PARAM y nada creado', Rechazado(Sale) and Es(Sale, SR_TEXT_EOL_FMT) and
    not Existe(DIR + '\NacienteMac.pas'), Copy(Sale, 1, 300));
  // I33 del cierre (1.28): un cliente con el esquema viejo manda createunit/content/eol a delphi_edit: EDIT-132 dice a donde
  // fue (delphi_create kind=unit con content y eol), no el SYS-015 generico que solo listaba los parametros que hay (Hermes,
  // las tres rondas del dirigido, con su cache de esquemas del 4-nov). ROJA contra acdd456
  var Vieja := DIR + '\Vieja.pas';
  for var Args in [Dic(['createunit', True, 'content', '''
    unit Vieja;

    interface

    implementation

    end.

    ''']), Dic(['createunit', True]), Dic(['eol', 'lf'])] do
  begin
    Sale := Llama('delphi_edit', Con(Dic(['path', Vieja]), Args));
    Check(Format('I33 delphi_edit con %s: EDIT-132 manda a delphi_create y no crea nada', [string.Join('+', Args.Textos)]),
      Rechazado(Sale) and Es(Sale, SR_EDIT_CREATEUNIT_RETIRADO) and Sale.Contains('delphi_create') and not Existe(Vieja),
      Copy(Sale, 1, 300));
  end;
  // I34 del cierre (1.28): el eco de un bloque escrito LARGO no repite todo lo escrito: su cabeza, la nota con cuantas faltan
  // y el delphi_read que las ensena, y su cola (una sustitucion de 323 lineas devolvia 457, 16.798 caracteres: informe de
  // fable, 6-nov). ROJA contra acdd456. Las dos puertas: delphi_edit (old + toline) y delphi_textedit
  var Nuevas := string.Join(#10, CadaNumero(0, 79, function(I: Integer): string
begin
  Result := Format('// nueva %d', [I]);
end));
  Llama('delphi_create', ['kind', 'unit', 'name', 'Larga', 'dir', DIR, 'content', '''
    unit Larga;

    interface

    implementation


    ''' + string.Join('', CadaNumero(0, 99, function(I: Integer): string
begin
  Result := Format('// linea %d'#10, [I]);
end)) + #10'end.'#10]);
  Sale := Llama('delphi_edit', ['path', DIR + '\Larga.pas', 'old', '// linea 0', 'toline', 106, 'new', Nuevas]);
  Check('I34 delphi_edit de 100 lineas por 80: eco recortado (cabeza, nota con delphi_read, cola) y no las 80',
    Abre(Sale, SN_RANGE_REPLACED_FMT) and Sale.Contains('are not repeated') and Sale.Contains('delphi_read path=') and
    Sale.Contains('// nueva 0') and Sale.Contains('// nueva 79') and not Sale.Contains('// nueva 40') and
    (Veces(#10, Sale) < 50), Dice([Veces(#10, Sale), Copy(Sale, 1, 600)]));
  // la ruta de la nota la compone la tool: va enmascarada (delphi_edit esta exento del filtro de salida por su eco; salia la
  // letra real, medido en vivo el 6-nov)
  var Nota := LosQue(Lineas(Sale), function(const LLeido: string): Boolean
begin
  Result := LLeido.Contains('are not repeated');
end);
  Check('I34 la ruta del delphi_read de la nota va con su unidad virtual, no con la letra real', (Nota <> nil) and
    Nota[0].Contains('path=srv') and not Nota[0].Contains(Copy(Larga(DIR), 1, 3)), Junta(Nota));
  Sale := Llama('delphi_edit', ['path', DIR + '\Larga.pas', 'old', '// nueva 40', 'new', '// nueva 40'#10'// otra']);
  Check('I34 control: una edicion corta se ve entera, sin nota', not Fallo(Sale) and not Sale.Contains('are not repeated') and
    Sale.Contains('// otra'), Copy(Sale, 1, 400));
  var LargoTXT := DIR + '\Larga.txt';
  // (una linea fuera por cada lado: el fichero entero es EDIT-019, que no se reescribe)
  Llama('delphi_textedit', ['path', LargoTXT, 'create', True, 'content', 'cabeza'#10 +
    string.Join('', CadaNumero(0, 99, function(I: Integer): string
begin
  Result := Format('linea %d'#10, [I]);
end)) + 'cola'#10]);
  Sale := Llama('delphi_textedit', ['path', LargoTXT, 'old', 'linea 0', 'toline', 101, 'new',
    string.Join(#10, CadaNumero(0, 79, function(I: Integer): string
begin
  Result := Format('nueva %d', [I]);
end))]);
  Check('I34 delphi_textedit de 100 lineas por 80: eco recortado igual (la misma regla)',
    Sale.Contains('are not repeated') and Sale.Contains('delphi_read path=') and Sale.Contains('nueva 0') and
    Sale.Contains('nueva 79') and not Sale.Contains('nueva 40') and (Veces(#10, Sale) < 50),
    Dice([Veces(#10, Sale), Copy(Sale, 1, 600)]));
  // designer lint: known cross-framework property mistakes warn at edit time (field, Fase 3: they crash the app at form-load,
  // silently on Android; the build only checks the text grammar and packages them without a word) --- Las tablas del
  // disenador, listas ANTES: una edicion no las espera (lo escribe y dice DSGN-052, sin validar) y estos checks miden los
  // avisos de la validacion. Solo pasaban si otra bateria habia dejado la cache caliente: al subir GENERACION_TABLAS
  // (4-oct-2026) los tres de abajo salieron rojos
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    // (un INTERNAL -DSGN-050/053/054, el fallo recordado del generador- o un timeout tampoco es "lista": mc.fallo los cuenta,
    // rechazado no)
    Check(Format('tablas del disenador listas antes del lint (%s)', [Fw]), TablaLista(R), Copy(R, 1, 300));
  end;
  var FMX := DIR + '\Lint.fmx';
  EscribeCrudo(FMX, 'object FormMain: TFormMain'#13#10'  Caption = ''FormMain'''#13#10'  object Lbl: TLabel'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'  end'#13#10'end'#13#10);
  Sale := Llama('delphi_edit', ['path', FMX, 'old', '    Position.X = 10.000000000000000000', 'new',
    '    Position.X = 10.000000000000000000'#13#10'    Size.X = 100.000000'#13#10'    Font.Size = 24.000000'#13#10'    ' +
        'TextSettings.HorzAlignment = Center'#13#10'    TextSettings.HorzAlign = taCenter']);
  Check('lint fmx: defectos resueltos contra las tablas GENERADAS del framework',
    Es(Sale, SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT) and Sale.Contains('TControlSize') and Sale.Contains('Width') and
    Sale.Contains('TextSettings') and Sale.Contains('HorzAlign') and Sale.Contains('Leading'), Cola(Sale, 900));
  Sale := Llama('delphi_edit', ['path', FMX, 'old', '    Size.X = 100.000000', 'new',
    '    Size.Width = 100.000000000000000000']);
  Check('lint fmx: cubre el fichero ENTERO (los defectos restantes siguen avisando)',
    Es(Sale, SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT) and Sale.Contains('"HorzAlignment" does not exist'), Cola(Sale, 600));
  // (Font.Size en un TLabel de FMX ya no avisa: FMX lo sigue cargando por TTextPropLoader, un DefineProperties que la tabla
  // generada conoce; lo que prueba el fichero ENTERO es el aviso de la linea 7, que esta edicion no toca)
  var Fmx2 := DIR + '\Limpio.fmx';
  EscribeCrudo(Fmx2, 'object FormMain: TFormMain'#13#10'  Caption = ''FormMain'''#13#10'  object Btn: TButton'#13#10'   ' +
      ' Position.X = 20.000000000000000000'#13#10'    Text = ''Salir'''#13#10'  end'#13#10'end'#13#10);
  Sale := Llama('delphi_edit', ['path', Fmx2, 'old', '    Text = ''Salir''', 'new', '    Text = ''Cerrar''']);
  // y SI se valido: sin tabla la edicion dice DSGN-052 y tampoco avisa
  Check('lint fmx: un designer LIMPIO no genera aviso', Es(Sale, SK_EDIT_ESCRITO_EN_FMT) and
    not Es(Sale, SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT) and not Es(Sale, SN_DESIGNER_BINDING_LINT_HEADER) and
    not Es(Sale, SN_DESIGNER_LINT_SIN_TABLA_FMT), Cola(Sale, 300));
  var Vdfm := DIR + '\LintV.dfm';
  EscribeCrudo(Vdfm, 'object Form1: TForm1'#13#10'  Caption = ''Form1'''#13#10'  object Boton1: TButton'#13#10'    Left ' +
      '= 8'#13#10'  end'#13#10'end'#13#10);
  Sale := Llama('delphi_edit', ['path', Vdfm, 'old', '    Left = 8', 'new',
    '    Left = 8'#13#10'    Position.X = 20.000000'#13#10'    Align = Client']);
  Check('lint dfm: FMX-ismos avisados en el sentido inverso', Es(Sale, SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT) and
    Sale.Contains('does not exist in TButton') and Sale.Contains('alClient'), Cola(Sale, 600));
  // la verificacion ensena LA region editada, no otra igual El eco buscaba la primera linea del texto nuevo DESDE ARRIBA, asi
  // que si esa linea era de las que se repiten (un "begin", un "var") el agente comprobaba su edicion mirando un trozo de
  // fichero que no era el suyo. Medido el 2026-09-20: edicion en la linea 19, eco de la 7.
  var ECO_2 := DIR + '\UEco.pas';
  EscribeCrudo(ECO_2, 'unit UEco;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'procedure ' +
      'Uno;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Dos;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure ' +
      'Tres;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_edit', ['path', ECO_2, 'old', 'procedure Tres;', 'new',
    'begin'#13#10'end;'#13#10#13#10'procedure Marcador;'#13#10'procedure Tres;']);
  var EcoLeido := Eco(Sale);
  Check('eco: la verificacion ensena la region EDITADA, no el primer "begin"', EcoLeido.Contains('Marcador') and
    not EcoLeido.Contains('procedure Uno'), IfThen(Copy(EcoLeido, 1, 200) <> '', Copy(EcoLeido, 1, 200), Copy(Sale, 1, 300)));
  var Nums := LosQue(Lineas(EcoLeido.Trim), function(const LLeido: string): Boolean
begin
  Result := LLeido.Contains('|');
end);
  Check('eco: y esas lineas son las de verdad (>= 14, no las de arriba)', (Nums <> nil) and Todos(Nums, function(const LLeido: string): Boolean
begin
  Result := StrToInt(LLeido.Split(['|'])[0].Trim) >= 14;
end),
    Junta(Nums));
  Sale := Llama('delphi_edit', ['path', ECO_2, 'old', 'procedure Dos;', 'new',
    'procedure A;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure B;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Dos;']);
  EcoLeido := Eco(Sale);
  Check('eco: la ventana cubre TODO lo escrito, no solo las dos primeras lineas', EcoLeido.Contains('procedure A;') and
    EcoLeido.Contains('procedure B;') and EcoLeido.Contains('procedure Dos;'),
    IfThen(Copy(EcoLeido, 1, 300) <> '', Copy(EcoLeido, 1, 300), Copy(Sale, 1, 300)));
  // adduses: la unit entra en el uses de la seccion, la clausula la escribe el motor
  var Addu := DIR + '\ConUses.pas';
  EscribeCrudo(Addu, AAnsi(string.Join(LA_CRLF, ['unit ConUses;', '', 'interface', '', 'uses', '  System.Classes;', '', 'type',
    '  TX = class end; // gestión', '', 'implementation', '', '{$R *.res} // uses (en comentario, no cuenta)', '', 'end.',
    ''])));
  Sale := Llama('delphi_edit', ['path', Addu, 'adduses', 'System.SysUtils; Modules.API']);
  Check('adduses: implementation sin uses -> se crea', Abre(Sale, SN_ADDUSES_ADDED_FMT) and Es(Sale, SN_ADDUSES_CREATED_FMT),
    Copy(Sale, 1, 300));
  SrcLeido := DeAnsi(Crudo(Addu));
  Check('adduses: clausula nueva bajo implementation, con puntos en los nombres',
    SrcLeido.Contains('implementation'#13#10#13#10'uses'#13#10'  System.SysUtils, Modules.API;'#13#10#13#10'{$R'), SrcLeido);
  Check('adduses: la de interface no se toca', SrcLeido.Contains('interface'#13#10#13#10'uses'#13#10'  System.Classes;'#13#10),
    SrcLeido);
  Sale := Llama('delphi_edit', ['path', Addu, 'adduses', 'UOtra', 'section', 'implementation']);
  SrcLeido := DeAnsi(Crudo(Addu));
  // la clausula que escribio el motor es COMPACTA (dos en una linea): se respeta su forma (3.13 de la 1.18.0; antes se rehacia
  // una por linea)
  Check('adduses: anade al final de la clausula existente', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    SrcLeido.Contains('System.SysUtils, Modules.API, UOtra;'), Copy(Sale, 1, 300));
  // la clausula releida: su forma, no la frase que la presenta
  var Cl := TRegEx.Match(Sale, '^uses\s.*?;', [roMultiLine, roSingleLine]);
  Check('adduses: el eco trae la clausula releida', Cl.Success and Cl.Value.Contains('UOtra;'), Copy(Sale, 1, 300));
  Sale := Llama('delphi_edit', ['path', Addu, 'adduses', 'System.Classes', 'section', 'interface']);
  Check('adduses: idempotente (ya estaba)', Abre(Sale, SN_ADDUSES_PRESENT_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Addu, 'adduses', 'UInterfaz;System.Classes', 'section', 'interface']);
  SrcLeido := DeAnsi(Crudo(Addu));
  Check('adduses: interface con uses -> anade la que falta y dice cual estaba', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    Es(Sale, SN_ADDUSES_SOME_PRESENT_FMT) and Sale.Contains('Already there: System.Classes.') and
    SrcLeido.Contains('System.Classes,'#13#10'  UInterfaz;'), Copy(Sale, 1, 300));
  var AntesLeido := Crudo(Addu);
  Sale := Llama('delphi_edit', ['path', Addu, 'adduses', 'System.Classes']);
  Check('adduses: ya esta en la OTRA seccion -> no la repite (E2004) y lo dice', Abre(Sale, SN_ADDUSES_PRESENT_OTHER_FMT) and
    Sale.Contains('interface') and (Crudo(Addu) = AntesLeido), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Addu, 'adduses', '2Mal']);
  Check('adduses: nombre invalido rechazado', Rechazado(Sale) and Es(Sale, SR_ADDUSES_BAD_NAME_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Addu, 'adduses', 'X', 'section', 'initialization']);
  Check('adduses: seccion invalida rechazada', Rechazado(Sale) and Es(Sale, SR_ADDUSES_BAD_SECTION_FMT), Copy(Sale, 1, 200));
  var Dprx := DIR + '\Prog.dpr';
  EscribeCrudo(Dprx, 'program Prog;'#13#10'begin'#13#10'end.'#13#10);
  // en un .dpr, unidades de BIBLIOTECA (11.6, David 10-oct-2026: el muro de SondaOrdenFmx - FMX.Edit al uses de un .dpr no
  // tenia tool)
  Sale := Llama('delphi_edit', ['path', Dprx, 'adduses', 'System.SysUtils']);
  SrcLeido := Crudo(Dprx);
  // con la separacion que la cabecera ya tenia, delante y detras (EstrenaClausula, 1.22.1): un .dpr compacto sigue compacto, y
  // removeuses la quita dejando los mismos bytes
  Check('adduses en un .dpr sin uses: lo estrena tras la cabecera', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    Es(Sale, SN_ADDUSES_CREADA_PROGRAMA) and (SrcLeido = 'program Prog;'#13#10'uses'#13#10'  ' +
        'System.SysUtils;'#13#10'begin'#13#10'end.'#13#10), Copy(Sale, 1, 300) + ' | ' + SrcLeido);
  Sale := Llama('delphi_edit', ['path', Dprx, 'adduses', 'System.Classes;System.SysUtils']);
  SrcLeido := Crudo(Dprx);
  Check('adduses en un .dpr con uses: entra la que falta y dice la que ya estaba', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    Es(Sale, SN_ADDUSES_SOME_PRESENT_FMT) and SrcLeido.Contains('uses'#13#10'  System.SysUtils,'#13#10'  ' +
        'System.Classes;'#13#10), Copy(Sale, 1, 300) + ' | ' + SrcLeido);
  EscribeCrudo(DIR + '\UDelProg.pas', 'unit UDelProg;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  AntesLeido := Crudo(Dprx);
  Sale := Llama('delphi_edit', ['path', Dprx, 'adduses', 'UDelProg']);
  Check('adduses en un .dpr: una unidad DEL PROYECTO (su .pas al lado) remite a add-unit y no escribe', Rechazado(Sale) and
    Es(Sale, SR_ADDUSES_UNIDAD_DEL_PROYECTO_FMT) and Sale.Contains('add-unit') and (Crudo(Dprx) = AntesLeido),
    Copy(Sale, 1, 300));
  // ...y una en una SUBCARPETA del proyecto tambien (solo se miraba la de al lado: entraba como unidad de biblioteca, sin su
  // ruta; punto 8 de la 1.18.2)
  CreaCarpeta(DIR + '\Dom');
  EscribeCrudo(DIR + '\Dom\UDomProg.pas', 'unit UDomProg;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  Sale := Llama('delphi_edit', ['path', Dprx, 'adduses', 'UDomProg']);
  Check('adduses en un .dpr: una unidad del proyecto en una SUBCARPETA remite a add-unit, dice donde, y no escribe',
    Rechazado(Sale) and Es(Sale, SR_ADDUSES_UNIDAD_DEL_PROYECTO_FMT) and Sale.Contains('Dom\UDomProg.pas') and
    (Crudo(Dprx) = AntesLeido), Copy(Sale, 1, 300));
  var Dpkx := DIR + '\Paq.dpk';
  EscribeCrudo(Dpkx, 'package Paq;'#13#10'requires'#13#10'  rtl;'#13#10'end.'#13#10);
  Sale := Llama('delphi_edit', ['path', Dpkx, 'adduses', 'System.SysUtils']);
  Check('adduses en un .dpk: remite a add-unit / add-requires', Rechazado(Sale) and Es(Sale, SR_ADDUSES_NOT_PAS_FMT) and
    Sale.Contains('add-requires'), Copy(Sale, 1, 200));
  // P2 del revisor del paisaje de la 1.35 (medido en la 1.34.0): un .dpr que empieza por package es un PAQUETE - lo dice la
  // cabecera, no la extension -: adduses metia la unidad en su contains y el insert de una rutina la dejaba detras
  var Dprp := DIR + '\PaqDpr.dpr';
  var Paq := 'package PaqDpr;'#13#10#13#10'requires'#13#10'  rtl;'#13#10#13#10'contains'#13#10'  UPaq in ' +
      '''UPaq.pas'';'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Dprp, Paq);
  Sale := Llama('delphi_edit', ['path', Dprp, 'adduses', 'System.SysUtils']);
  var Out2 := Llama('delphi_edit', ['path', Dprp, 'insert', 'rutina-global', 'code', 'procedure Hola;'#10'begin'#10'end;']);
  Check('P2 adduses y el insert de una rutina en un .dpr que empieza por package: lo de un .dpk, sin escribir (ROJA ' +
      'contra 78a0b9d2: la unidad en su contains y la rutina detras)', Rechazado(Sale) and
    Es(Sale, SR_ADDUSES_NOT_PAS_FMT) and Rechazado(Out2) and (Crudo(Dprp) = Paq),
    Dice([Copy(Sale, 1, 200), Copy(Out2, 1, 200)]));
  // (revisor de baterias, 18-oct-2026) ConUses.pas lleva un acento en CP1252: era ASCII, y CP1252 y UTF-8 sin BOM son entonces
  // los mismos bytes - la pagina no se media, solo el BOM y los saltos
  var Bytes := Crudo(Addu);
  Check('adduses: la pagina (CP1252, gesti\xf3n), sin BOM y CRLF intactos', Bytes.Contains('gestión') and
    not Bytes.Contains('gestiÃ³n') and not Bytes.StartsWith('ï»¿') and not Bytes.Replace(#13#10, '').Contains(#10),
    Copy(Bytes, 1, 200));
  // una clausula COMPACTA se edita en su sitio (3.13 de la 1.18.0): adduses y removeuses la rehacian una por linea, un diff de
  // cuarenta lineas por una unit (medido el 9-oct-2026 en UTrayMain) ---
  var Comp := DIR + '\Compacta.pas';
  EscribeCrudo(Comp, string.Join(LA_CRLF, ['unit Compacta;', '', 'interface', '', 'uses',
    '  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes,', '  System.StrUtils, System.JSON,',
    '  Vcl.Forms, Vcl.Dialogs;', '', 'implementation', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Comp, 'removeuses', 'System.Classes;Vcl.Forms', 'section', 'interface']);
  SrcLeido := Crudo(Comp);
  Check('removeuses en una clausula compacta: sale solo lo suyo, el resto en su sitio',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('uses'#13#10'  Winapi.Windows, Winapi.Messages, ' +
        'System.SysUtils,'#13#10'  System.StrUtils, System.JSON,'#13#10'  Vcl.Dialogs;'#13#10), SrcLeido);
  Sale := Llama('delphi_edit', ['path', Comp, 'adduses', 'System.IOUtils', 'section', 'interface']);
  SrcLeido := Crudo(Comp);
  Check('adduses en una clausula compacta: entra detras de la ultima, en su linea', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    SrcLeido.Contains(#13#10'  Vcl.Dialogs, System.IOUtils;'#13#10), SrcLeido);
  Sale := Llama('delphi_edit', ['path', Comp, 'adduses', 'Una.Unidad.Con.Un.Nombre.Muy.Largo.Para.Pasar.De.Ochenta', 'section',
    'interface']);
  SrcLeido := Crudo(Comp);
  Check('...y la que no cabe en 80 columnas, en una linea nueva con su sangria',
    SrcLeido.Contains('Vcl.Dialogs, System.IOUtils,'#13#10'  Una.Unidad.Con.Un.Nombre.Muy.Largo.Para.Pasar.De.Ochenta;'#13#10),
    SrcLeido);
  Sale := Llama('delphi_edit', ['path', Comp, 'removeuses', 'System.StrUtils;System.JSON', 'section', 'interface']);
  SrcLeido := Crudo(Comp);
  Check('removeuses: la linea que se queda vacia se va con ellas', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    SrcLeido.Contains('System.SysUtils,'#13#10'  Vcl.Dialogs, System.IOUtils,'#13#10), SrcLeido);
  // removeuses: la inversa
  Sale := Llama('delphi_edit', ['path', Addu, 'removeuses', 'UOtra']);
  SrcLeido := DeAnsi(Crudo(Addu));
  Check('removeuses: quita de implementation y la clausula sigue bien cerrada', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    not SrcLeido.Contains('UOtra') and SrcLeido.Contains('System.SysUtils, Modules.API;'#13#10), Copy(Sale, 1, 300));
  Sale := Llama('delphi_edit', ['path', Addu, 'removeuses', 'UOtra']);
  Check('removeuses: la que no esta -> nada que escribir', Abre(Sale, SN_REMOVEUSES_ABSENT_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Addu, 'removeuses', 'System.Classes;UInterfaz;UNoEsta', 'section', 'interface']);
  SrcLeido := DeAnsi(Crudo(Addu));
  Check('removeuses: la clausula vacia se va entera y lo dice', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    Es(Sale, SN_REMOVEUSES_SOME_ABSENT_FMT) and Sale.Contains('Not there: UNoEsta.') and Es(Sale, SN_REMOVEUSES_GONE_FMT) and
    SrcLeido.Contains('interface'#13#10#13#10'type'#13#10) and (Veces(#13#10'uses'#13#10, SrcLeido) = 1), SrcLeido);
  Sale := Llama('delphi_edit', ['path', Addu, 'removeuses', 'X', 'section', 'interface']);
  Check('removeuses: seccion sin uses lo dice', Es(Sale, SN_REMOVEUSES_NO_CLAUSE_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Dprx, 'removeuses', 'X']);
  // 1.20.1 (D8): removeuses en un .dpr ya no remite a remove-unit - entra al uses del programa, como adduses
  // (test_auditoria_1201 mide el resto, .dpk incluido)
  Check('removeuses: en un .dpr entra al uses del programa; X no esta: USES-017', Abre(Sale, SN_REMOVEUSES_ABSENT_FMT) and
    Sale.Contains('program uses'), Copy(Sale, 1, 200));
  // un // detras de la coma es de la entrada de ANTES: quitar la ULTIMA no mete el ; en el comentario (medido 27-sep: la
  // clausula quedaba sin cerrar), y quitar una del medio no baja el comentario a una linea suya
  var CMT := DIR + '\ConComentario.pas';
  EscribeCrudo(CMT, string.Join(LA_CRLF, ['unit ConComentario;', '', 'interface', '', 'implementation', '', 'uses',
    '  UA,   // la de antes, con su nota', '  UB,', '  UC,   // otra nota', '  UD;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', CMT, 'removeuses', 'UD']);
  SrcLeido := Crudo(CMT);
  Check('removeuses: quitar la ULTIMA deja el ; delante del // de la anterior', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    SrcLeido.Contains('  UC;   // otra nota'#13#10), SrcLeido);
  Sale := Llama('delphi_edit', ['path', CMT, 'removeuses', 'UB']);
  SrcLeido := Crudo(CMT);
  Check('removeuses: quitar una del medio deja el // en SU linea', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    SrcLeido.Contains('uses'#13#10'  UA,   // la de antes, con su nota'#13#10'  UC;   // otra nota'#13#10), SrcLeido);
  // el // que va DETRAS del ; final es de la ultima entrada (1.10.0): anadir otra detras no se lo lleva (salia 'Lsp.Texts; //
  // PrefijoSinBarra', medido el 2-oct-2026), y quitar la suya no lo pega a la que queda (salia '// de UA // de UB' en una
  // linea): se queda en una linea suya
  var FIN := DIR + '\ConColaFinal.pas';
  EscribeCrudo(FIN, string.Join(LA_CRLF, ['unit ConColaFinal;', '', 'interface', '', 'implementation', '', 'uses',
    '  UA,  // de UA', '  UB;  // de UB', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', FIN, 'adduses', 'UC']);
  SrcLeido := Crudo(FIN);
  Check('adduses: el // del ; final se queda con SU entrada, la nueva va detras', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    SrcLeido.Contains('uses'#13#10'  UA,  // de UA'#13#10'  UB,  // de UB'#13#10'  UC;'#13#10#13#10'end.'), SrcLeido);
  Sale := Llama('delphi_edit', ['path', FIN, 'removeuses', 'UC']);
  SrcLeido := Crudo(FIN);
  Check('removeuses: quitar la nueva devuelve el ; a su sitio, delante del //', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    SrcLeido.Contains('uses'#13#10'  UA,  // de UA'#13#10'  UB;  // de UB'#13#10#13#10'end.'), SrcLeido);
  // adduses + removeuses es la INVERSA tambien en una unit compacta ('interface' con el codigo justo debajo, sin linea en
  // blanco): la clausula nueva lleva la separacion que la palabra ya tenia (Lsp.ClausulaUses.EstrenaClausula). Con dos saltos
  // fijos delante ganaba una linea en blanco (test completo de Opus de la 1.22.0, en ANSI); la de la forma del IDE es el
  // control
  var LosNombre1: TArray<string> := ['Compacta', 'ConHuecos'];
  var LosLineas_1: TArray<TArray<string>> := [['unit Compacta;', 'interface', 'const S = ''cancion'';', 'implementation',
    'end.', ''], ['unit ConHuecos;', '', 'interface', '', 'const S = ''cancion'';', '', 'implementation', '', 'end.', '']];
  for var N1 := 0 to 1 do
  begin
    Nombre := LosNombre1[N1];
    var Lineas_ := LosLineas_1[N1];
    P := DIR + '\' + Nombre + '.pas';
    AntesLeido := AAnsi(string.Join(LA_CRLF, Lineas_).Replace('cancion', 'canci' + #243 + 'n'));
    EscribeCrudo(P, AntesLeido);
    Llama('delphi_edit', ['path', P, 'adduses', 'System.SysUtils', 'section', 'interface']);
    var Medio := Crudo(P);
    Sale := Llama('delphi_edit', ['path', P, 'removeuses', 'System.SysUtils', 'section', 'interface']);
    Check(Format('adduses + removeuses en la unit %s (ANSI): vuelven los mismos bytes', [Nombre]),
      Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and (Crudo(P) = AntesLeido), Dice([Medio, Crudo(P)]));
  end;
  Sale := Llama('delphi_edit', ['path', FIN, 'removeuses', 'UB']);
  SrcLeido := Crudo(FIN);
  Check('removeuses: quitar la del // final se lo lleva (11.3) y no lo pega a la que queda',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('uses'#13#10'  UA;  // de UA'#13#10#13#10'end.') and
    not SrcLeido.Contains('// de UB'), SrcLeido);
  // ...y quitar una del MEDIO no mueve el // final de la ultima: su duena se busca por el NOMBRE, porque el texto de una
  // entrada lleva delante el // de la de antes (medido el 2-oct-2026: el '// de UC' bajaba a una linea suya)
  var MED := DIR + '\ConColaMedio.pas';
  EscribeCrudo(MED, string.Join(LA_CRLF, ['unit ConColaMedio;', '', 'interface', '', 'implementation', '', 'uses',
    '  UA, // de UA', '  UB, // de UB', '  UC; // de UC', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', MED, 'removeuses', 'UB']);
  SrcLeido := Crudo(MED);
  Check('removeuses: quitar una del medio deja el // final con la ultima', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    SrcLeido.Contains('  UC; // de UC'#13#10), SrcLeido);
  // ...y el // de la quitada, que iba detras de SU coma, se va con ella (11.3, David 10-oct-2026); antes se quedaba en una
  // linea suya, huerfano dentro del uses, y antes aun se pegaba a la de antes ('UA, // de UB', 2-oct-2026)
  Check('removeuses: el // de la quitada del medio se va con ella (11.3)',
    SrcLeido.Contains('uses'#13#10'  UA, // de UA'#13#10'  UC; // de UC'#13#10) and not SrcLeido.Contains('// de UB'),
    SrcLeido);
  // ...y sin comentario en la de antes: ese de arriba pasaba igual con el arreglo quitado (el // de UA se colaba primero y
  // tapaba el caso; lo vio la mutacion de la 1.10.0)
  var Med2 := DIR + '\ConColaMedio2.pas';
  EscribeCrudo(Med2, string.Join(LA_CRLF, ['unit ConColaMedio2;', '', 'interface', '', 'implementation', '', 'uses', '  UA,',
    '  UB, // de UB', '  UC;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Med2, 'removeuses', 'UB']);
  SrcLeido := Crudo(Med2);
  Check('removeuses: el // de la quitada se va con ella tambien sin comentario en la de antes (11.3)',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('uses'#13#10'  UA,'#13#10'  UC;'#13#10) and
    not SrcLeido.Contains('// de UB'), SrcLeido);
  // (guarda) el de una linea PROPIA encima de la quitada se queda: no es de su linea
  var Prop := DIR + '\ConNotaPropia.pas';
  EscribeCrudo(Prop, string.Join(LA_CRLF, ['unit ConNotaPropia;', '', 'interface', '', 'implementation', '', 'uses', '  UA,',
    '  // nota propia', '  UB,', '  UC;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Prop, 'removeuses', 'UB']);
  SrcLeido := Crudo(Prop);
  Check('removeuses: (guarda) el // de una linea propia encima de la quitada se queda',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('// nota propia') and not SrcLeido.Contains('UB'), SrcLeido);
  // y con las dos cosas en la quitada: su nota de linea propia (que viaja pegada a la siguiente, EntriesWithout) se queda y el
  // // de su linea se va
  var DOS := DIR + '\ConDosNotas.pas';
  EscribeCrudo(DOS, string.Join(LA_CRLF, ['unit ConDosNotas;', '', 'interface', '', 'implementation', '', 'uses', '  UA,',
    '  // nota propia', '  UB, // de UB', '  UC;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', DOS, 'removeuses', 'UB']);
  SrcLeido := Crudo(DOS);
  Check('removeuses: la nota de linea propia de la quitada se queda y el // de su linea se va (11.3)',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('// nota propia') and SrcLeido.Contains('UC;') and
    not SrcLeido.Contains('// de UB') and not SrcLeido.Contains('UB,'), SrcLeido);
  // una nota de linea PROPIA con el mismo texto que el // que va detras de OTRA coma: se queda. El 11.3 miraba si ese texto
  // iba detras de CUALQUIER coma, y el '// TODO' de debajo de UB se iba con ella (revisor de version de la 1.18.0)
  var Todo := DIR + '\ConTodoRepetido.pas';
  EscribeCrudo(Todo, string.Join(LA_CRLF, ['unit ConTodoRepetido;', '', 'interface', '', 'implementation', '', 'uses',
    '  UA, // TODO', '  UB,', '  // TODO', '  UC;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Todo, 'removeuses', 'UB']);
  SrcLeido := Crudo(Todo);
  Check('removeuses: la nota de linea propia con el texto de otro // se queda (11.3, por SU coma)',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and (Veces('// TODO', SrcLeido) = 2) and not SrcLeido.Contains('UB'), SrcLeido);
  // VARIAS quitadas SEGUIDAS en una llamada: el // de cada una se va con ella (11.3). Solo se limpiaba el de la inmediatamente
  // anterior a la que se queda; el de las de delante viajaba pegado a la siguiente (EntriesWithout) y quedaba huerfano dentro
  // del uses, o detras del ; si eran las ultimas (B16 de la 1.28, medido el 5-nov-2026 al quitar Winapi.ActiveX y Winapi.msxml
  // de Lsp.Patch). La de delante conserva el suyo (control)
  var LosNombre2: TArray<string> := ['SeguidasMedio', 'SeguidasTres', 'SeguidasFinalSinPropio', 'SeguidasFinal'];
  var LosUsos2: TArray<TArray<string>> := [['  UA, // de UA', '  UB, // de UB', '  UC, // de UC', '  UD;'],
    ['  UA,', '  UB, // de UB', '  UC, // de UC', '  UD, // de UD', '  UE;'], ['  UA,', '  UB,', '  UC, // de UC', '  UD;'],
    ['  UA,', '  UB, // de UB', '  UC, // de UC', '  UD; // de UD']];
  var LosQuita2: TArray<string> := ['UB;UC', 'UB;UC;UD', 'UC;UD', 'UC;UD'];
  var LosQueda2: TArray<string> := ['uses'#13#10'  UA, // de UA'#13#10'  UD;'#13#10, 'uses'#13#10'  UA,'#13#10'  UE;'#13#10,
    'uses'#13#10'  UA,'#13#10'  UB;'#13#10#13#10'end.', 'uses'#13#10'  UA,'#13#10'  UB; // de UB'#13#10#13#10'end.'];
  var LosFuera2: TArray<TArray<string>> := [['// de UB', '// de UC'], ['// de UB', '// de UC', '// de UD'], ['// de UC'],
    ['// de UC', '// de UD']];
  for var N2 := 0 to 3 do
  begin
    Nombre := LosNombre2[N2];
    Usos := LosUsos2[N2];
    var Quita := LosQuita2[N2];
    Queda := LosQueda2[N2];
    Fuera := LosFuera2[N2];
    // las ultimas, y la que queda sin // propio: el de la primera quitada viajaba hasta su linea (PegaALaAnterior pega ahi la
    // primera que arrastra) - 'UB; // de UC'
    P := DIR + '\' + Nombre + '.pas';
    EscribeCrudo(P, string.Join(LA_CRLF, TArray<string>.Create(Format('unit %s;', [Nombre]), '', 'interface', '', 'implementation', '', 'uses') +
      Usos + ['', 'end.', '']));
    Sale := Llama('delphi_edit', ['path', P, 'removeuses', Quita]);
    SrcLeido := Crudo(P);
    Check(Format('removeuses de varias seguidas (%s): el // de cada quitada se va con ella (11.3, B16)', [Nombre]),
      Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains(Queda) and not TraeAlguna(SrcLeido, Fuera), SrcLeido);
  end;
  // ...y el eco de la clausula dice lo que quedo en el disco: el // de la nueva ultima, que va detras del ;, no salia en la
  // respuesta (la copia acababa en el ;) y parecia perdido
  Check('removeuses: el eco ensena el // que la ultima lleva detras del ; (B16)', Sale.Contains('UB; // de UB'), Sale);
  // la nota de LINEA PROPIA encima de la quitada se queda (11.3)... tambien si la quitada es la ULTIMA, y en SU linea: subia
  // detras del ; de la nueva ultima y parecia suya ('UA; // nota de UB'; visto al quitar Lsp.JuecesDeArgumentos de Lsp.Guard,
  // B6 de la 1.28, 6-nov-2026). El // que iba detras de la coma de la anterior si vuelve a su linea (control), en un .pas y en
  // un .dpr
  var LosNombre3: TArray<string> := ['NotaPropiaFinal.pas', 'NotaPropiaFinalControl.pas', 'NotaPropiaFinalPrograma.dpr'];
  var LosCabLeido3: TArray<TArray<string>> := [['unit NotaPropiaFinal;', '', 'interface', '', 'implementation', '', 'uses'],
    ['unit NotaPropiaFinalControl;', '', 'interface', '', 'implementation', '', 'uses'],
    ['program NotaPropiaFinalPrograma;', '', 'uses']];
  var LosUsos3: TArray<TArray<string>> := [['  UA,', '  // nota de UB', '  UB;', '', 'end.'],
    ['  UA, // de UA', '  // nota de UB', '  UB;', '', 'end.'],
    ['  System.SysUtils,', '  // nota de Classes', '  System.Classes;', '', 'begin', 'end.']];
  var LosQueda3: TArray<string> := ['uses'#13#10'  UA;'#13#10'  // nota de UB'#13#10,
    'uses'#13#10'  UA; // de UA'#13#10'  // nota de UB'#13#10,
    'uses'#13#10'  System.SysUtils;'#13#10'  // nota de Classes'#13#10];
  var LosFuera3: TArray<TArray<string>> := [['UA; // nota'], ['// de UA // nota'], ['SysUtils; // nota']];
  for var N3 := 0 to 2 do
  begin
    Nombre := LosNombre3[N3];
    var CabLeido := LosCabLeido3[N3];
    Usos := LosUsos3[N3];
    Queda := LosQueda3[N3];
    Fuera := LosFuera3[N3];
    P := DIR + '\' + Nombre;
    EscribeCrudo(P, string.Join(LA_CRLF, CabLeido + Usos + ['']));
    Sale := Llama('delphi_edit', ['path', P, 'removeuses', IfThen(Nombre.EndsWith('.pas'), 'UB', 'System.Classes')]);
    SrcLeido := Crudo(P);
    Check(Format('removeuses de la ULTIMA con una nota de linea propia encima: se queda en SU linea (%s)', [Nombre]),
      Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains(Queda) and not TraeAlguna(SrcLeido, Fuera), SrcLeido);
  end;
  // y en un .dpr, por su propio camino (RemoveUsesFromProgram), lo mismo
  P := DIR + '\SeguidasPrograma.dpr';
  EscribeCrudo(P, string.Join(LA_CRLF, ['program SeguidasPrograma;', '', 'uses', '  System.SysUtils,', '  Winapi.Windows,',
    '  Winapi.ActiveX, // de ActiveX', '  Winapi.msxml, // de msxml', '  System.Classes;', '', 'begin', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', P, 'removeuses', 'Winapi.ActiveX;Winapi.msxml']);
  SrcLeido := Crudo(P);
  Check('removeuses de varias seguidas en un .dpr: el // de cada quitada se va con ella (11.3, B16)',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('uses'#13#10'  System.SysUtils,'#13#10'  ' +
        'Winapi.Windows,'#13#10'  System.Classes;'#13#10) and not SrcLeido.Contains('// de ActiveX') and
    not SrcLeido.Contains('// de msxml'), SrcLeido);
  // una clausula COMPACTA con un // detras del ;: es de la ULTIMA entrada (11.3). Editada en su sitio, el // quedaba tras la
  // nueva ('UB, UC; // de UB') o con la que quedaba si se quitaba la suya (revisor de version de la 1.18.0, medido)
  Comp := DIR + '\ConCompactaComentada.pas';
  EscribeCrudo(Comp, string.Join(LA_CRLF, ['unit ConCompactaComentada;', '', 'interface', '', 'implementation', '',
    'uses UA, UB; // de UB', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Comp, 'adduses', 'UC']);
  SrcLeido := Crudo(Comp);
  Check('adduses: en una compacta el // del ; se queda con SU entrada, no tras la nueva (11.3)',
    Abre(Sale, SN_ADDUSES_ADDED_FMT) and SrcLeido.Contains('UB, // de UB') and SrcLeido.Contains('UC;') and
    not SrcLeido.Contains('UC; // de UB'), SrcLeido);
  EscribeCrudo(Comp, string.Join(LA_CRLF, ['unit ConCompactaComentada;', '', 'interface', '', 'implementation', '',
    'uses UA, UB; // de UB', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Comp, 'removeuses', 'UB']);
  SrcLeido := Crudo(Comp);
  Check('removeuses: en una compacta el // del ; se va con SU entrada (11.3)', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    not SrcLeido.Contains('// de UB') and SrcLeido.Contains('UA;'), SrcLeido);
  // ...pero una DIRECTIVA detras del ; no es de ninguna entrada: se queda detras del ; de la clausula, como estaba
  var Dir2 := DIR + '\ConDirectivaFinal.pas';
  EscribeCrudo(Dir2, string.Join(LA_CRLF, ['unit ConDirectivaFinal;', '', 'interface', '', 'implementation', '', 'uses',
    '  UA; {$WARNINGS ON}', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Dir2, 'adduses', 'UB']);
  SrcLeido := Crudo(Dir2);
  Check('adduses: una directiva detras del ; final se queda detras del ; nuevo', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    SrcLeido.Contains('  UA,'#13#10'  UB; {$WARNINGS ON}'#13#10), SrcLeido);
  // la vecina de una entrada envuelta en directiva: la directiva se queda y la vecina conserva UNA sangria (medido en vivo:
  // salia con dos)
  var IFD := DIR + '\ConIfdef.pas';
  EscribeCrudo(IFD, AAnsi(string.Join(LA_CRLF, ['unit ConIfdef;', '', 'interface', '', 'uses', '  System.Classes,',
    '  {$IFDEF MSWINDOWS}', '  Winapi.Windows,', '  {$ENDIF}', '  System.SysUtils;', '', 'implementation', '', 'end.', ''])));
  Sale := Llama('delphi_edit', ['path', IFD, 'removeuses', 'Winapi.Windows', 'section', 'interface']);
  SrcLeido := DeAnsi(Crudo(IFD));
  Check('removeuses: la directiva se queda y la vecina con una sola sangria', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    SrcLeido.Contains('  {$IFDEF MSWINDOWS}'#13#10'  {$ENDIF}'#13#10'  System.SysUtils;'), SrcLeido);
  // la directiva de cierre que va DETRAS de la entrada quitada se queda con la de apertura (1.10.0, revisor: se iba el
  // {$ENDIF} con DebugU y el {$IFDEF} quedaba abierto hasta el final de la unidad)
  var Dir3 := DIR + '\ConCierreDetras.pas';
  EscribeCrudo(Dir3, string.Join(LA_CRLF, ['unit ConCierreDetras;', '', 'interface', '', 'implementation', '', 'uses', '  A',
    '  {$IFDEF DEBUG}, DebugU{$ENDIF};', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Dir3, 'removeuses', 'DebugU']);
  SrcLeido := Crudo(Dir3);
  Check('removeuses: el {$ENDIF} de detras se queda con su {$IFDEF}', Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and
    SrcLeido.Contains('uses'#13#10'  A'#13#10'  {$IFDEF DEBUG}'#13#10'  {$ENDIF};'#13#10), SrcLeido);
  // quitar la ULTIMA cuando la de antes va envuelta: la coma de la envuelta se queda DENTRO del condicional y el ; detras del
  // {$ENDIF} (1.10.0, revisor: el ; caia dentro, en 'DebugU;', y sin DEBUG la clausula quedaba en 'A,' sin cerrar)
  var Dir4 := DIR + '\ConEnvueltaDelante.pas';
  EscribeCrudo(Dir4, string.Join(LA_CRLF, ['unit ConEnvueltaDelante;', '', 'interface', '', 'implementation', '', 'uses',
    '  A,', '  {$IFDEF DEBUG}', '  DebugU,', '  {$ENDIF}', '  C;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Dir4, 'removeuses', 'C']);
  SrcLeido := Crudo(Dir4);
  Check('removeuses: quitar la ultima tras una envuelta deja la coma dentro del condicional',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('uses'#13#10'  A'#13#10'  {$IFDEF DEBUG}'#13#10'  , ' +
        'DebugU'#13#10'  {$ENDIF};'#13#10), SrcLeido);
  // un condicional que ABRE detras de la entrada quitada, con la coma de detras dentro: se va la coma de DELANTE y el {$IFDEF}
  // se queda con la anterior. Se quedaba 'System.SysUtils,' fuera y sin NOEXISTE no compilaba: E2029 (revisor de version de la
  // 1.18.0, medido con dcc)
  var Dir5 := DIR + '\ConAperturaDetras.pas';
  EscribeCrudo(Dir5, string.Join(LA_CRLF, ['unit ConAperturaDetras;', '', 'interface', '', 'implementation', '', 'uses',
    '  System.SysUtils, System.Classes {$IFDEF NOEXISTE}, Foo{$ENDIF};', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Dir5, 'removeuses', 'System.Classes']);
  SrcLeido := Crudo(Dir5);
  Check('removeuses: la apertura de detras se queda con la anterior y la coma dentro (USES-020)',
    Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains('uses'#13#10'  System.SysUtils'#13#10'  {$IFDEF ' +
        'NOEXISTE},'#13#10'  Foo{$ENDIF};'#13#10), Dice([Copy(Sale, 1, 200), SrcLeido]));
  // ...y cuando NINGUNA coma vecina es de la region de la entrada (la de delante dentro de un condicional y ninguna detras),
  // no hay forma segura: USES-023 y nada escrito, en vez de 'System.SysUtils, {$IFDEF NOEXISTE} Foo{$ENDIF};'
  var Dir6 := DIR + '\ConComaDentroDelante.pas';
  EscribeCrudo(Dir6, string.Join(LA_CRLF, ['unit ConComaDentroDelante;', '', 'interface', '', 'implementation', '', 'uses',
    '  System.SysUtils, {$IFDEF NOEXISTE} Foo, {$ENDIF}', '  System.Classes;', '', 'end.', '']));
  var Antes6 := Crudo(Dir6);
  Sale := Llama('delphi_edit', ['path', Dir6, 'removeuses', 'System.Classes']);
  Check('removeuses: una coma que quedaria fuera de su condicional se niega (USES-023), nada escrito', Rechazado(Sale) and
    Es(Sale, SR_USES_RAMA_SIN_LISTA_FMT) and (Crudo(Dir6) = Antes6), Copy(Sale, 1, 300));
  // EL lexico (Lsp.Pascal, 1.10.0): cada caso, medido antes con la sonda del lexico el 2-oct-2026 contra el exe de entonces
  // --- un // dentro de una llave no es un comentario de linea: la coma caia dentro de la llave y adduses acababa en SYS-006
  // 'Index out of bounds (1)'
  var LLA := DIR + '\ConLlaveUrl.pas';
  EscribeCrudo(LLA, string.Join(LA_CRLF, ['unit ConLlaveUrl;', '', 'interface', '', 'implementation', '', 'uses',
    '  UA {ver https://docwiki};', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', LLA, 'adduses', 'UB']);
  SrcLeido := Crudo(LLA);
  Check('adduses: un // dentro de una llave no se lleva la coma', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    SrcLeido.Contains('uses'#13#10'  UA {ver https://docwiki},'#13#10'  UB;'#13#10), Copy(Sale, 1, 200) + ' | ' + SrcLeido);
  // INSERT: el // de una cadena no corta la firma (EDIT-071 falso)...
  var FIR := DIR + '\ConFirmaUrl.pas';
  EscribeCrudo(FIR, string.Join(LA_CRLF, ['unit ConFirmaUrl;', '', 'interface', '', 'implementation', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', FIR, 'insert', 'rutina-global', 'code',
    'procedure Abre(const U: string = ''http://x'');'#10'begin'#10'end;']);
  SrcLeido := Crudo(FIR);
  Check('insert: una firma con // en una cadena se cierra en su ;', Abre(Sale, SK_EDIT_INSERT_RUTINA_ANTES_FMT) and
    SrcLeido.Contains('procedure Abre(const U: string = ''http://x'');'#13#10'begin'#13#10'end;'#13#10#13#10'end.'),
    Copy(Sale, 1, 200));
  // ...ni un parentesis dentro de un comentario descuadra la cuenta
  var Fir2 := DIR + '\ConFirmaNota.pas';
  EscribeCrudo(Fir2, string.Join(LA_CRLF, ['unit ConFirmaNota;', '', 'interface', '', 'implementation', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Fir2, 'insert', 'rutina-global', 'code',
    'procedure Cuenta(N: Integer { (sic });'#10'begin'#10'end;']);
  SrcLeido := Crudo(Fir2);
  Check('insert: un parentesis dentro de un comentario de la firma no la deja abierta',
    Abre(Sale, SK_EDIT_INSERT_RUTINA_ANTES_FMT) and
    SrcLeido.Contains('procedure Cuenta(N: Integer { (sic });'#13#10'begin'#13#10'end;'#13#10#13#10'end.'),
    Copy(Sale, 1, 200) + ' | ' + SrcLeido);
  // un end. comentado no es la frontera (EDIT-049 falso): la rutina va delante del de verdad y el comentario se queda como
  // estaba
  var Fin2 := DIR + '\ConFinComentado.pas';
  EscribeCrudo(Fin2, string.Join(LA_CRLF, TArray<string>.Create('unit ConFinComentado;', '', 'interface', '', 'implementation', '',
    '{ lo de antes:', 'end.', '}', '', 'end.', '')));
  Sale := Llama('delphi_edit', ['path', Fin2, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  SrcLeido := Crudo(Fin2);
  Check('insert: un end. comentado no es la frontera de la unit', Abre(Sale, SK_EDIT_INSERT_RUTINA_ANTES_FMT) and
    SrcLeido.Contains('{ lo de antes:'#13#10'end.'#13#10'}'#13#10#13#10'procedure ' +
        'P;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10), Copy(Sale, 1, 200) + ' | ' + SrcLeido);
  // .dpr: un 'uses ...;' dentro de un comentario no es la clausula: la rutina caia DENTRO del comentario y la respuesta decia
  // que estaba colocada
  var Dpru := DIR + '\ConUsesComentado.dpr';
  EscribeCrudo(Dpru, string.Join(LA_CRLF, TArray<string>.Create('program ConUsesComentado;', '', '{$APPTYPE CONSOLE}', '', '{',
    'uses antiguos: ninguno;', '}', '', 'uses', '  System.SysUtils;', '', 'begin', 'end.', '')));
  Sale := Llama('delphi_edit', ['path', Dpru, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  SrcLeido := Crudo(Dpru);
  Check('insert en un .dpr: detras del uses de verdad, no dentro del comentado', Abre(Sale, SK_EDIT_INSERT_RUTINA_DPR_FMT) and
    SrcLeido.Contains('{'#13#10'uses antiguos: ninguno;'#13#10'}'#13#10) and
    SrcLeido.Contains('uses'#13#10'  System.SysUtils;'#13#10#13#10'procedure P;'), Copy(Sale, 1, 200) + ' | ' + SrcLeido);
  // .dpr con el uses partido en ramas: la rutina detras de la clausula ENTERA, por EL lector (FindUses); caia dentro de la
  // primera rama y con la otra no existia (V220)
  var Dprr := DIR + '\ConRamas.dpr';
  EscribeCrudo(Dprr, string.Join(LA_CRLF, ['program ConRamas;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  {$IFDEF WIN64}',
    '  System.SysUtils;', '  {$ELSE}', '  System.Classes;', '  {$ENDIF}', '', 'begin', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Dprr, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  SrcLeido := Crudo(Dprr);
  Check('insert en un .dpr con el uses en ramas: detras del {$ENDIF}, fuera de las ramas',
    Abre(Sale, SK_EDIT_INSERT_RUTINA_DPR_FMT) and (SrcLeido.IndexOf('{$ENDIF}') < SrcLeido.IndexOf('procedure P;')) and
    (SrcLeido.IndexOf('procedure P;') < SrcLeido.IndexOf('begin'#13#10'end.')), Copy(Sale, 1, 200) + ' | ' + SrcLeido);
  // ...y con codigo detras del {$ENDIF} en esa linea, negado: caeria dentro del programa
  var Dpre := DIR + '\RamasEnLinea.dpr';
  EscribeCrudo(Dpre, string.Join(LA_CRLF, ['program RamasEnLinea;', 'uses', '  {$IFDEF WIN64}', '  System.SysUtils;',
    '  {$ELSE}', '  System.Classes;', '  {$ENDIF} begin', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Dpre, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  Check('insert en un .dpr con begin detras del {$ENDIF}: negado, sin escribir', Rechazado(Sale) and
    Es(Sale, SR_EDIT_ENCUENTRO_FINAL_CABECERA_USES) and not Crudo(Dpre).Contains('procedure P'), Copy(Sale, 1, 200));
  // ...y un 'uses A; begin end.' de una linea se niega: la rutina caeria tras el end.
  var Dprl := DIR + '\UsesEnLinea.dpr';
  EscribeCrudo(Dprl, string.Join(LA_CRLF, ['program UsesEnLinea;', 'uses System.SysUtils; begin end.', '']));
  Sale := Llama('delphi_edit', ['path', Dprl, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  Check('insert en un .dpr con uses y begin en la misma linea: negado, sin escribir', Rechazado(Sale) and
    Es(Sale, SR_EDIT_ENCUENTRO_FINAL_CABECERA_USES) and not Crudo(Dprl).Contains('procedure P'), Copy(Sale, 1, 200));
  // .dpr SIN uses y con la cabecera partida en dos lineas: EL lector de la cabecera (Lsp.Pascal.CabeceraDeFuente) la
  // encuentra; la regla de antes la queria en una sola linea acabada en ';' y negaba (inventario del 10-oct-2026)
  var Dprc := DIR + '\CabeceraPartida.dpr';
  EscribeCrudo(Dprc, string.Join(LA_CRLF, ['program', '  CabeceraPartida;', '', '{$APPTYPE CONSOLE}', '', 'begin', 'end.',
    '']));
  Sale := Llama('delphi_edit', ['path', Dprc, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  SrcLeido := Crudo(Dprc);
  Check('insert en un .dpr sin uses y con la cabecera en dos lineas: detras de la cabecera',
    Abre(Sale, SK_EDIT_INSERT_RUTINA_DPR_FMT) and
    (SrcLeido.IndexOf('  CabeceraPartida;') < SrcLeido.IndexOf('procedure P;')) and
    (SrcLeido.IndexOf('procedure P;') < SrcLeido.IndexOf('begin'#13#10'end.')), Copy(Sale, 1, 200) + ' | ' + SrcLeido);
  // y el de UNA linea ('program P; begin end.') se sigue negando: detras de la linea de la cabecera la rutina caeria tras el
  // end. (revision del diff propio)
  Dprl := DIR + '\UnaLinea.dpr';
  EscribeCrudo(Dprl, 'program UnaLinea; begin end.'#13#10);
  Sale := Llama('delphi_edit', ['path', Dprl, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  Check('insert en un .dpr de una sola linea: se niega y no escribe', Abre(Sale, SR_EDIT_ENCUENTRO_FINAL_CABECERA_USES) and
    (Crudo(Dprl) = 'program UnaLinea; begin end.'#13#10), Copy(Sale, 1, 200));
  // EL end. (Lsp.Pascal.EndsConPunto), como lo lee dcc: la palabra, blancos (tambien saltos) y el punto. Contado "solo en su
  // linea", una edicion que dejaba 'begin end.' en una linea - y compila - salia con EDIT-085 BROKEN STRUCTURE y la orden de
  // deshacer (sonda en vivo del 10-oct-2026)
  Dpre := DIR + '\EndJunto.dpr';
  EscribeCrudo(Dpre, 'program EndJunto;'#13#10#13#10'begin'#13#10'end.'#13#10);
  Sale := Llama('delphi_edit', ['path', Dpre, 'old', 'end.', 'new', 'Writeln(''x''); end.']);
  Check('end.: una sentencia delante del end. en su linea no es BROKEN STRUCTURE', not Fallo(Sale) and
    not Es(Sale, SN_EDIT_ESTRUCTURA_ROTA_END_FMT) and not Es(Sale, SN_EDIT_ESTRUCTURA_ROTA_ULTIMA) and
    (Crudo(Dpre) = 'program EndJunto;'#13#10#13#10'begin'#13#10'Writeln(''x''); end.'#13#10), Copy(Sale, 1, 300));
  // y una tanda de BLOQUE que se lleva el end. NO se escribe (EDIT-133, Hermes, dirigido de la 1.29: se escribia y lo decia
  // despues EDIT-085, con la orden de deshacer). El bloque no preguntaba por la estructura y la tanda solo la juzgaba si una
  // entrada de una linea habia avisado. ROJO contra 0b408580
  var Dprb := DIR + '\EndBloque.dpr';
  var Endb := 'program EndBloque;'#13#10#13#10'begin'#13#10'end.'#13#10;
  EscribeCrudo(Dprb, Endb);
  Sale := Llama('delphi_edit', ['path', Dprb, 'edits', Lista([Obj(['old', 'begin'#10'end.', 'new', 'begin'])])]);
  Check('end.: una tanda de bloque que quita el end. se niega (EDIT-133) y el fichero queda como estaba', Rechazado(Sale) and
    Es(Sale, SR_EDIT_SIN_END_FINAL_FMT) and (Crudo(Dprb) = Endb), Copy(Sale, 1, 300));
  // ...la edicion suelta que lo quita (old sin new, el caso de Hermes), tambien antes de escribir
  Sale := Llama('delphi_edit', ['path', Dprb, 'old', 'end.', 'delete', True]);
  Check('end.: una edicion suelta que borra el end. se niega (EDIT-133) y no escribe', Rechazado(Sale) and
    Es(Sale, SR_EDIT_SIN_END_FINAL_FMT) and (Crudo(Dprb) = Endb), Copy(Sale, 1, 300));
  // ...y un changeset que lo quita deshace el lote entero, sobre lo que queda
  var Cs := Llama('delphi_changeset', ['command', 'begin']);
  var M := TRegEx.Match(Cs, 'CHANGESET (\S+) opened');
  var Cid: string;
  if M.Success then
    Cid := M.Groups[1].Value
  else
    Cid := '';
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Dprb, 'old', 'end.', 'new', '']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  Sale := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('end.: un changeset que deja el fuente sin end. se deshace entero (EDIT-133)', Es(Sale, SR_EDIT_SIN_END_FINAL_FMT) and
    (Crudo(Dprb) = Endb), Dice([Copy(Cs, 1, 120), Copy(Sale, 1, 300)]));
  // ...pero una tanda que lo quita en una entrada y lo pone en otra se escribe: se juzga lo que queda
  Sale := Llama('delphi_edit', ['path', Dprb, 'edits',
    Lista([Obj(['old', 'end.', 'new', 'end']), Obj(['old', 'begin', 'new', 'begin'#10'  Writeln(''x'');']),
    Obj(['old', 'end', 'new', 'end.'])])]);
  Check('end.: una tanda que lo quita y lo vuelve a poner se escribe (se juzga el fichero final)',
    Abre(Sale, SN_PATCH_EDITS_OK_FMT) and Crudo(Dprb).EndsWith('end.'#13#10), Copy(Sale, 1, 300));
  // la frontera del insert en una unit: un 'end' con su '.' en la linea de abajo compila (medido con delphi_build), y la
  // rutina va delante del end; se negaba
  var Pase := DIR + '\UEndPartido.pas';
  EscribeCrudo(Pase, string.Join(LA_CRLF, TArray<string>.Create('unit UEndPartido;', '', 'interface', '', 'implementation', '', 'end', '.', '')));
  Sale := Llama('delphi_edit', ['path', Pase, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  SrcLeido := Crudo(Pase);
  Check('end.: insert en una unit con el punto del end en la linea de abajo: delante del end',
    Sale.Contains('INSERT rutina-global') and Es(Sale, SK_EDIT_ESCRITO_EN_FMT) and
    not Es(Sale, SN_EDIT_ESTRUCTURA_ROTA_END_FMT) and
    (SrcLeido.IndexOf('implementation') < SrcLeido.IndexOf('procedure P;')) and
    (SrcLeido.IndexOf('procedure P;') < SrcLeido.LastIndexOf('end'#13#10'.')), Copy(Sale, 1, 300) + ' | ' + SrcLeido);
  // ...y con codigo delante del end. en su linea ('end; end.') se sigue negando: delante de esa linea la rutina caeria dentro
  // de la de arriba
  var Pasp := DIR + '\UEndPegado.pas';
  var Pegado := string.Join(LA_CRLF, ['unit UEndPegado;', '', 'interface', '', 'implementation', '', 'procedure A;', 'begin',
    'end; end.', '']);
  EscribeCrudo(Pasp, Pegado);
  Sale := Llama('delphi_edit', ['path', Pasp, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  Check('end.: insert con codigo delante del end. en su linea: se niega y no escribe',
    Es(Sale, SR_EDIT_ENCUENTRO_FRONTERA_FINAL_UNIT) and (Crudo(Pasp) = Pegado), Copy(Sale, 1, 200));
  // y un bloque que trae un end. que NO va solo en su linea se niega: pasaba, y el fichero quedaba con dos sin que la
  // auditoria lo viese
  var Pasb := DIR + '\UBloqueEnd.pas';
  var Bloque := string.Join(LA_CRLF, ['unit UBloqueEnd;', '', 'interface', '', 'implementation', '', 'end.', '']);
  EscribeCrudo(Pasb, Bloque);
  Sale := Llama('delphi_edit', ['path', Pasb, 'insert', 'rutina-global', 'code', '''
    procedure Q;
    begin
      if True then Exit; end.
    end;
    ''']);
  Check('end.: un bloque con un end. a media linea se niega y no escribe', Rechazado(Sale) and
    Es(Sale, SR_EDIT_BLOQUE_TRAE_END_SOLO) and (Crudo(Pasb) = Bloque), Copy(Sale, 1, 200));
  // la auditoria es RELATIVA (revisor 8, M1): lo que ya estaba detras del end. final (notas sin comentar, que el compilador no
  // lee) no avisa mientras no cambie; daba EDIT-086 "Restore ... and STOP" en cada edicion y en una tanda que no escribia nada
  // (y restore devuelve la primera copia del dia)
  var Pasn := DIR + '\UNotas.pas';
  var Notas := string.Join(LA_CRLF, ['unit UNotas;', '', 'interface', '', 'implementation', '', 'end.', 'Historial: v1', '']);
  EscribeCrudo(Pasn, Notas);
  Sale := Llama('delphi_edit', ['path', Pasn, 'edits', Lista([Obj(['old', 'interface', 'new', 'interface'])])]);
  // (revisor de baterias de la 1.27) los dos "no avisa" pasaban con cualquier error: la tanda contesto, y con su UNCHANGED
  // (EDIT-114)
  Check('end.: una tanda que no escribe nada en un fichero con notas tras el end. no avisa',
    Abre(Sale, SN_PATCH_EDITS_SIN_CAMBIOS_FMT) and not Es(Sale, SN_EDIT_ESTRUCTURA_ROTA_ULTIMA) and
    not Es(Sale, SN_EDIT_ESTRUCTURA_ROTA_END_FMT) and (Crudo(Pasn) = Notas), Copy(Sale, 1, 300));
  Sale := Llama('delphi_edit', ['path', Pasn, 'old', 'interface', 'new', 'interface'#10'// una nota']);
  Check('end.: ...ni una edicion de otra parte del fichero', Sale.Contains('WRITTEN') and
    not Es(Sale, SN_EDIT_ESTRUCTURA_ROTA_ULTIMA), Copy(Sale, 1, 300));
  Sale := Llama('delphi_edit', ['path', Pasn, 'old', 'Historial: v1', 'new', 'Historial: v1'#10'procedure Perdida;']);
  Check('end.: (guarda) lo que se escribe DETRAS del end. si avisa (EDIT-086)', Es(Sale, SN_EDIT_ESTRUCTURA_ROTA_ULTIMA),
    Copy(Sale, 1, 300));
  // la frontera del insert en una unit con 'begin ... end.' como inicializacion es su begin, por EL lector (TLectorPas: donde
  // acaban las declaraciones); la rutina caia DENTRO del bloque (revisor 8, M2; medido: E2070)
  var Pasi := DIR + '\UIniBegin.pas';
  EscribeCrudo(Pasi, string.Join(LA_CRLF, ['unit UIniBegin;', '', 'interface', '', 'implementation', '', 'var',
    '  X: Integer;', '', 'begin', '  X := 1;', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Pasi, 'insert', 'rutina-global', 'code', '''
    procedure Nueva;
    begin
      X := 2;
    end;
    ''']);
  SrcLeido := Crudo(Pasi);
  var SuCampo := SrcLeido.IndexOf('X: Integer;');
  var LaNueva := SrcLeido.IndexOf('procedure Nueva;');
  var SuBegin := SrcLeido.IndexOf('begin'#13#10'  X := 1;'#13#10'end.');
  Check('insert en una unit con begin..end. de inicializacion: delante de su begin', Es(Sale, SK_EDIT_ESCRITO_EN_FMT) and
    (0 <= SuCampo) and (SuCampo < LaNueva) and (LaNueva < SuBegin), Copy(Sale, 1, 300) +
    ' | ' + SrcLeido);
  // 'unit A . B;' compila y es A.B (medido con dcc): el nombre de la cabecera sin los blancos de alrededor del punto; create
  // lo negaba (CREATE-019). Move la reescribia entera hasta V19 (1.23); ahora mueve el fichero como el operador y no la toca
  var Pasd := DIR + '\UPunto.Dos.pas';
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UPunto.Dos', 'dir', DIR, 'content', '''
    unit UPunto . Dos;

    interface

    implementation

    end.

    ''']);
  Check('cabecera "unit UPunto . Dos;": create la toma (es UPunto.Dos, como la lee dcc)', Existe(Pasd) and
    Abre(Sale, SN_CREATE_UNIT_SUELTA_FMT), Copy(Sale, 1, 300));
  if Existe(Pasd) then
  begin
    Sale := Llama('delphi_move', ['path', Pasd, 'dest', DIR + '\UTres.pas']);
    if Existe(DIR + '\UTres.pas') then
      SrcLeido := SinMarca(DeUtf8(Crudo(DIR + '\UTres.pas')))
    else
      SrcLeido := '';
    Check('...y move NO la reescribe (V19, como el operador): UTres.pas sigue diciendo "unit UPunto . Dos;"',
      Abre(Sale, SK_MOVE_MOVIDO_FMT) and SrcLeido.StartsWith('unit UPunto . Dos;'), Copy(Sale, 1, 300) + ' | ' +
      Copy(SrcLeido, 1, 80));
  end;
  // lo que encontro el revisor de codigo de la 1.10.0, cada caso medido antes con una sonda contra el exe de entonces ---
  // escribir "detras de una linea" es detras de donde ACABA: un comentario que se abre en ella se llevaba dentro la rutina del
  // .dpr...
  var Dprn := DIR + '\ConUsesNota.dpr';
  EscribeCrudo(Dprn, string.Join(LA_CRLF, ['program ConUsesNota;', '', '{$APPTYPE CONSOLE}', '', 'uses',
    '  System.SysUtils; { las units', '  de arriba }', '', 'begin', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Dprn, 'insert', 'rutina-global', 'code', 'procedure P;'#10'begin'#10'end;']);
  SrcLeido := Crudo(Dprn);
  Check('insert en un .dpr: detras del comentario que se abre en la linea del uses, no dentro',
    Abre(Sale, SK_EDIT_INSERT_RUTINA_DPR_FMT) and
    SrcLeido.Contains('  System.SysUtils; { las units'#13#10'  de arriba }'#13#10#13#10'procedure P;'), Copy(Sale, 1, 200) +
    ' | ' + SrcLeido);
  // ...y el uses que adduses crea debajo de 'interface { la parte'
  var Intn := DIR + '\ConInterfazNota.pas';
  EscribeCrudo(Intn, string.Join(LA_CRLF, ['unit ConInterfazNota;', '', 'interface { la parte', '  publica }', '',
    'implementation', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', Intn, 'adduses', 'System.Classes', 'section', 'interface']);
  SrcLeido := Crudo(Intn);
  Check('adduses: la clausula nueva va debajo del comentario de la linea de interface, no dentro',
    Abre(Sale, SN_ADDUSES_ADDED_FMT) and SrcLeido.Contains('interface { la parte'#13#10'  publica ' +
        '}'#13#10#13#10'uses'#13#10'  System.Classes;'#13#10#13#10'implementation'), Copy(Sale, 1, 200) + ' | ' + SrcLeido);
  // INSERT metodo con un 'end.' dentro de un comentario: la segunda escritura iba sin su linea, el ancla salia doble y se
  // deshacian las dos mitades
  var MFC := DIR + '\ConMetFinComentado.pas';
  EscribeCrudo(MFC, string.Join(LA_CRLF, TArray<string>.Create('unit ConMetFinComentado;', '', 'interface', '', 'type', '  TCosa = class',
    '  public', '    procedure Uno;', '  end;', '', 'implementation', '', '{', 'end.', '}', '', 'procedure TCosa.Uno;',
    'begin', 'end;', '', 'end.', '')));
  Sale := Llama('delphi_edit', ['path', MFC, 'insert', 'metodo', 'inclass', 'TCosa', 'code',
    'procedure Dos;'#10'begin'#10'end;']);
  SrcLeido := Crudo(MFC);
  Check('insert metodo: un end. comentado no deshace las dos mitades', Abre(Sale, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    SrcLeido.Contains('    procedure Dos;') and SrcLeido.Contains('{'#13#10'end.'#13#10'}'#13#10) and
    SrcLeido.Contains('procedure TCosa.Dos;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'), Copy(Sale, 1, 300) + ' | ' +
    SrcLeido);
  // la cola envuelta, leida por EL lector de directivas: la forma parentesis-asterisco y un // detras de la directiva dejaban
  // 'UA, ;' sin DEBUG
  var Filas4: TArray<TArray<string>> := [
    ['ConEnvueltaParen', '(*$IFDEF DEBUG*)', '(*$ENDIF*)'],
    ['ConEnvueltaNota', '{$IFDEF DEBUG} // solo en depuracion', '{$ENDIF}']];
  for var Fila in Filas4 do
  begin
    var N := Fila[0];
    var Abre_ := Fila[1];
    var Cierra_ := Fila[2];
    P := DIR + '\' + N + '.pas';
    EscribeCrudo(P, string.Join(LA_CRLF, [Format('unit %s;', [N]), '', 'interface', '', 'implementation', '', 'uses', '  A,',
      '  ' + Abre_, '  DebugU,', '  ' + Cierra_, '  C;', '', 'end.', '']));
    Sale := Llama('delphi_edit', ['path', P, 'removeuses', 'C']);
    SrcLeido := Crudo(P);
    Check(Format('removeuses: tras una envuelta en %s, la coma dentro del condicional', [Abre_]),
      Abre(Sale, SN_REMOVEUSES_REMOVED_FMT) and SrcLeido.Contains(Format('uses'#13#10'  A'#13#10'  %s'#13#10'  , ' +
          'DebugU'#13#10'  %s;'#13#10, [Abre_, Cierra_])), SrcLeido);
  end;
  // dos comentarios IGUALES detras de dos comas: cada uno con su duena (el segundo se daba a la del primero y bajaba a una
  // linea suya)
  var DUP := DIR + '\ConTodosIguales.pas';
  EscribeCrudo(DUP, string.Join(LA_CRLF, ['unit ConTodosIguales;', '', 'interface', '', 'implementation', '', 'uses',
    '  UA, // TODO', '  UB, // TODO', '  UC;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', DUP, 'adduses', 'UD']);
  SrcLeido := Crudo(DUP);
  Check('adduses: dos // iguales detras de dos comas, cada uno en su linea', Abre(Sale, SN_ADDUSES_ADDED_FMT) and
    SrcLeido.Contains('uses'#13#10'  UA, // TODO'#13#10'  UB, // TODO'#13#10'  UC,'#13#10'  UD;'#13#10), SrcLeido);
  // el aviso de "posible metodo dentro de otro" mira el CODIGO: una firma dentro de un comentario, con una asignacion
  // comentada encima, avisaba
  var AVI := DIR + '\ConAvisoComentado.pas';
  EscribeCrudo(AVI, string.Join(LA_CRLF, ['unit ConAvisoComentado;', '', 'interface', '', 'implementation', '',
    'procedure Haz;', 'var', '  X, Y: Integer;', 'begin', '  X := 0;', 'end;', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', AVI, 'old', '  X := 0;', 'new', '''
      X := 1;
      {
      Y := 2;
    procedure Vieja;
      }
    ''']);
  Check('edit: una firma dentro de un comentario no avisa de un metodo partido', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT) and
    not Es(Sale, SN_EDIT_POSIBLE_INSERCION_METODO_FMT), Sale);
  Sale := Llama('delphi_edit', ['path', AVI, 'old', '  X := 1;', 'new', '  X := 2;'#10'procedure Suelta;']);
  Check('edit: ...y una de verdad detras de una asignacion SI avisa (control)', Es(Sale, SN_EDIT_POSIBLE_INSERCION_METODO_FMT),
    Cola(Sale, 300));
  // donde cayo lo dice EL lector de rutinas (dentro del cuerpo de otra, o detras de las declaraciones), no la linea de encima:
  // dos declaraciones seguidas en un interface (la de arriba acaba en ');') avisaban, y una firma detras de initialization no
  // (18-oct-2026)
  DOS := DIR + '\ConDosDeclaraciones.pas';
  EscribeCrudo(DOS, string.Join(LA_CRLF, ['unit ConDosDeclaraciones;', '', 'interface', '', 'procedure Uno(A: Integer);', '',
    'implementation', '', 'procedure Uno(A: Integer);', 'begin', 'end;', '', 'initialization', '', 'end.', '']));
  Sale := Llama('delphi_edit', ['path', DOS, 'old', 'procedure Uno(A: Integer);', 'atline', 5, 'new',
    'procedure Uno(A: Integer);'#10'procedure Dos(B: Integer);']);
  Check('edit: dos declaraciones seguidas en el interface no avisan de un metodo partido',
    Abre(Sale, SK_EDIT_ESCRITO_EN_FMT) and not Es(Sale, SN_EDIT_POSIBLE_INSERCION_METODO_FMT), Cola(Sale, 400));
  Sale := Llama('delphi_edit', ['path', DOS, 'old', 'initialization', 'new', 'initialization'#10'procedure Tarde;']);
  Check('edit: ...y una firma detras de initialization SI avisa (alli no se declara)',
    Es(Sale, SN_EDIT_POSIBLE_INSERCION_METODO_FMT), Cola(Sale, 400));
  // restore: two steps, byte-identical
  Sale := Llama('delphi_edit', ['path', PAS, 'restore', True]);
  // ...y NO restaura: el fichero sigue editado (si el paso 1 escribiera y avisara, el byte a byte de despues del paso 2 seguia
  // verde; revisor de baterias)
  Check('restore: paso 1 solo avisa, y no toca el fichero', Es(Sale, SN_EDIT_RESTAURAR_NADA_HECHO_FMT) and
    (Crudo(PAS) <> Orig), Sale);
  // cuando se hizo la copia: hoy, aunque el original sea viejo (el completo de Hermes de la 1.38: en el NAS decia "104 days
  // ago" de una copia de esa tarde, porque ese disco no guarda la fecha de creacion y da la de modificacion, que se hereda).
  // Aqui se le pone a la copia lo que alli da el disco
  var Copia := Ordena(Ficheros(DIR + '\__delphi-patch\2*',
    ExtractFileName(PAS)))[High(Ordena(Ficheros(DIR + '\__delphi-patch\2*', ExtractFileName(PAS))))];
  var Dia := TRegEx.Replace(ExtractFileName(ExtractFileDir(Copia)), '^(\d{4})(\d\d)(\d\d)$', '$1-$2-$3');
  Check('restore: dice la hora de la copia y hace cuanto',
    TRegEx.Match(Sale, Format('taken on %s \d\d:\d\d \(.+ ago\)', [Dia])).Success, Copy(Sale, 1, 400));
  Check('fixture: la copia, con la creacion igual que la modificacion, vieja',
    FechasDelOriginal(Copia, EncodeDateTime(2026, 3, 6, 12, 0, 0, 0)) and (TFile.GetLastWriteTime(Copia) < Now - 1));
  Sale := Llama('delphi_edit', ['path', PAS, 'restore', True]);
  Check('restore: ...y donde el disco no la guarda, el dia de su carpeta y no la fecha del original (ROJO)',
    Sale.Contains(Format('taken on %s (its disk', [Dia])) and not Sale.Contains('2026-03-06'), Copy(Sale, 1, 400));
  Sale := Llama('delphi_edit', ['path', PAS, 'restore', True, 'confirm', True]);
  Check('restore: paso 2 ejecuta', Abre(Sale, SK_EDIT_RESTAURADO_DESDE_FMT), Sale);
  Check('restore: bytes identicos al original', Crudo(PAS) = Orig);
  Writeln;
  // occurrence inside a batch counts on the file BEFORE the batch: two entries resolving to the same line are refused at the
  // gate (2026-09-24, found using the server as an agent: "occurrence 1" twice, expecting the second to be the next one, died
  // mid-batch with a message that explained nothing). Bottom-up numbering (2 then 1) and top-down (1 then 2) both work.
  var Occ := DIR + '\UOcc.pas';
  // newline='': el texto ya lleva CRLF, sin traducir
  Escribe(Occ, 'unit UOcc;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      'Hazlo;'#13#10#13#10'implementation'#13#10#13#10'procedure Hazlo;'#13#10'begin'#13#10'  Writeln(''x'');'#13#10'  ' +
      'Writeln(''x'');'#13#10'  Writeln(''x'');'#13#10'end;'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_edit', ['path', Occ, 'edits',
    EnJson(Lista([Obj(['old', '  Writeln(''x'');', 'new', '  Writeln(''A'');', 'occurrence', 1]),
    Obj(['old', '  Writeln(''x'');', 'new', '  Writeln(''B'');', 'occurrence', 1])]))]);
  Check('tanda: dos entradas a la MISMA linea (occurrence 1 y 1) -> RECHAZADO en la puerta', Rechazado(Sale) and
    Es(Sale, SR_PATCH_OCCURRENCE_DUP_FMT), Copy(Sale, 1, 220));
  Check('tanda rechazada: el fichero no se toco', Veces('Writeln(''x'')', TextoUtf8(Occ)) = 3, '');
  Sale := Llama('delphi_edit', ['path', Occ, 'edits',
    EnJson(Lista([Obj(['old', '  Writeln(''x'');', 'new', '  Writeln(''B'');', 'occurrence', 2]),
    Obj(['old', '  Writeln(''x'');', 'new', '  Writeln(''A'');', 'occurrence', 1])]))]);
  var T := DeUtf8(Crudo(Occ));
  Check('tanda de abajo arriba (occurrence 2, luego 1): aplicada en su sitio', Abre(Sale, SN_PATCH_EDITS_OK_FMT) and
    T.Contains('Writeln(''A'');'#13#10'  Writeln(''B'');'#13#10'  Writeln(''x'');'), Copy(Sale, 1, 900) + ' | ' + Cola(T, 120));
  Sale := Llama('delphi_edit', ['path', Occ, 'edits',
    EnJson(Lista([Obj(['old', '  Writeln(''A'');', 'new', '  Writeln(''A'');'#13#10'  Writeln(''A2'');']),
    Obj(['old', '  Writeln(''x'');', 'new', '  Writeln(''C'');', 'occurrence', 1])]))]);
  T := DeUtf8(Crudo(Occ));
  Check('tanda: una entrada anade lineas y la siguiente occurrence se arrastra bien', Abre(Sale, SN_PATCH_EDITS_OK_FMT) and
    T.Contains('Writeln(''A2'');'#13#10'  Writeln(''B'');'#13#10'  Writeln(''C'');'), Copy(Sale, 1, 900) + ' | ' +
    Cola(T, 140));
  // 2026-09-25 (hermes): a client that sends "edits" as a REAL JSON array (the description says "array", the schema says
  // string) got '' from the vendor serializer and the batch was silently ignored; one that encodes it twice got "no es array"
  // with nothing about what arrived. Both work now, and garbage is refused naming its length and start.
  Sale := Llama('delphi_edit', ['path', Occ, 'edits', Lista([Obj(['old', '  Writeln(''C'');', 'new', '  Writeln(''D'');'])])]);
  T := TextoUtf8(Occ);
  Check('tanda: "edits" como ARRAY JSON real (no cadena) se aplica', Abre(Sale, SN_PATCH_EDITS_OK_FMT) and
    T.Contains('Writeln(''D'');'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Occ, 'edits',
    EnJson(Lista([Obj(['old', '  Writeln(''D'');', 'new', '  Writeln(''E'');'])]))]);
  T := TextoUtf8(Occ);
  Check('tanda: "edits" codificado dos veces (cadena JSON dentro de cadena) se desenvuelve',
    Abre(Sale, SN_PATCH_EDITS_OK_FMT) and T.Contains('Writeln(''E'');'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_edit', ['path', Occ, 'edits', '{"old": "x", "new": "y"}']);
  Check('tanda: "edits" que no es array -> RECHAZADO diciendo cuantos caracteres llegaron y como empieza', Rechazado(Sale) and
    Es(Sale, SR_PATCH_EDITS_JSON_FMT) and Sale.Contains('24 characters arrived') and Sale.Contains('{"old": "x"'),
    Copy(Sale, 1, 300));
  // 2026-10-06 (revision): LA sangria que el ancla deja fuera, una regla para las dos tools (Lsp.Lineas.SangraComoLaLinea).
  // delphi_edit la ponia delante de la PRIMERA linea de new SIEMPRE: con new ya sangrado salia doble (medido: 4 + 4 = 8
  // espacios), y las demas lineas de new se quedaban sin ella.
  var San := DIR + '\Sangria.pas';
  Escribe(San, string.Join(LA_CRLF, ['unit Sangria;', '', 'interface', '', 'implementation', '', 'procedure P;', 'begin',
    '    Foo := 1;', 'end;', '', 'end.', '']));
  Llama('delphi_edit', ['path', San, 'old', 'Foo := 1;', 'new', '    Foo := 2;']);
  T := DeUtf8(Crudo(San));
  Check('sangria: ancla sin ella y new YA sangrado -> se respeta, no se duplica', T.Contains(#13#10'    Foo := 2;'#13#10),
    Cola(T, 60));
  Llama('delphi_edit', ['path', San, 'old', 'Foo := 2;', 'new', 'Foo := 3;']);
  T := DeUtf8(Crudo(San));
  Check('sangria: ancla y new sin ella -> new toma la de la linea', T.Contains(#13#10'    Foo := 3;'#13#10), Cola(T, 60));
  Llama('delphi_edit', ['path', San, 'old', 'Foo := 3;', 'new', 'Foo := 4;'#10'Bar := 5;']);
  T := DeUtf8(Crudo(San));
  Check('sangria: new de varias lineas sin ella -> TODAS toman la de la linea, no solo la primera',
    T.Contains(#13#10'    Foo := 4;'#13#10'    Bar := 5;'#13#10), Cola(T, 60));
  // la gemela, con la MISMA regla, en una linea sangrada de un .txt
  var TxtLeido := DIR + '\sangria.txt';
  Escribe(TxtLeido, 'lista'#13#10'    - uno'#13#10'fin'#13#10);
  Llama('delphi_textedit', ['path', TxtLeido, 'old', '- uno', 'new', '    - dos']);
  Llama('delphi_textedit', ['path', TxtLeido, 'old', '- dos', 'new', '- tres'#10'- cuatro']);
  T := DeUtf8(Crudo(TxtLeido));
  Check('sangria: delphi_textedit sigue la misma regla (no duplica, y en todas las lineas)',
    T = 'lista'#13#10'    - tres'#13#10'    - cuatro'#13#10'fin'#13#10, T);
  // 4.1 de la 1.18.0 (David, 9-oct-2026): un fuente SOLO ASCII no tiene codificacion que respetar: el primer caracter no ASCII
  // elige la que dcc lee bien - CP1252 si cabe, si no UTF-8 CON BOM -, como el IDE al guardar (medido por David: 'Accion'
  // acentuado -> 0xF3 sin BOM, sin preguntar; Omega con su letra griega -> pregunta y, con si, EF BB BF + CE A9). Se escribia
  // UTF-8 SIN BOM, y dcc lo compila como ANSI (AcciÃ³n).
  // todo el fichero byte a byte: lo no tocado sigue igual y el BOM, solo si toca
  var A1: string;
  var O: string;
  Ascii(A1, O, 'UAscii1.pas');
  Llama('delphi_edit', ['path', A1, 'old', '  Texto = ''Accion'';', 'new', '  Texto = ''Acción'';']);
  B := Crudo(A1);
  Check('ASCII + un acento que cabe en CP1252: CP1252 crudo y sin BOM, como el IDE (0xF3)',
    B = O.Replace('''Accion''', '''Acción'''), Copy(B, 1, 80));
  var A2: string;
  Ascii(A2, O, 'UAscii2.pas');
  var Out_ := Llama('delphi_edit', ['path', A2, 'old', '  Texto = ''Accion'';', 'new', '  Texto = ''OmegaΩ'';']);
  B := Crudo(A2);
  Check('ASCII + un caracter que NO cabe en CP1252: UTF-8 CON BOM, como el IDE (EF BB BF + CE A9)', B = 'ï»¿' +
    O.Replace('''Accion''', '''OmegaÎ©'''), Copy(B, 1, 80));
  Check('...y lo dice: EDIT-080 nombra la codificacion que ha escrito (utf8-bom)', Es(Out_, SN_EDIT_ERA_ASCII_PURO_FMT) and
    Out_.Contains('utf8-bom'), Cola(Out_, 600));
  // la regla vive en los DOS escritores (DoEdit y PatchSaveText): un bloque va por el segundo, y un insert y un changeset por
  // el primero
  var A3: string;
  Ascii(A3, O, 'UAscii3.pas');
  Llama('delphi_edit', ['path', A3, 'edits', EnJson(Lista([Obj(['old', 'const'#10'  Texto = ''Accion'';', 'new',
    'const'#10'  Texto = ''OmegaΩ'';'])]))]);
  B := Crudo(A3);
  Check('...un ancla de BLOQUE (PatchSaveText): UTF-8 con BOM igual', B = 'ï»¿' + O.Replace('''Accion''', '''OmegaÎ©'''),
    Copy(B, 1, 80));
  var A4: string;
  Ascii(A4, O, 'UAscii4.pas');
  Llama('delphi_edit', ['path', A4, 'insert', 'rutina-global', 'code', '''
    procedure Hola;
    begin
      Writeln('Acción');
    end;
    ''']);
  B := Crudo(A4);
  Check('...un insert con un acento que cabe: CP1252 sin BOM', not B.StartsWith('ï»¿') and
    B.Contains('Writeln(''Acción'');') and not B.Contains('Ã'), Cola(B, 120));
  var A5: string;
  Ascii(A5, O, 'UAscii5.pas');
  R := Llama('delphi_changeset', ['command', 'begin']);
  Cid := IdDeChangeset(R);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', A5, 'old', '  Texto = ''Accion'';', 'new',
    '  Texto = ''OmegaΩ'';']);
  // el commit pide un preview limpio
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  B := Crudo(A5);
  Check('...un changeset: UTF-8 con BOM igual', B = 'ï»¿' + O.Replace('''Accion''', '''OmegaÎ©'''),
    Dice([Copy(R, 1, 200), Copy(B, 1, 80)]));
  // un texto cuyos bytes CP1252 se leerian como UTF-8 (una A con tilde y un superindice tres; una E acentuada y una comilla
  // tipografica): el IDE y el detector leerian el fichero como UTF-8, con otros caracteres. Un fuente sin codificacion va
  // entonces en UTF-8 con BOM, que no es ambiguo (revisor propio de la 4.1); antes salia CP1252 y se releia distinto
  var Filas5: TArray<TArray<string>> := [
    ['UAscii6.pas', 'AcciÃ³n', 'mojibake (A tilde + superindice tres)'],
    ['UAscii7.pas', 'CAFÉ”', 'una E acentuada y una comilla tipografica']];
  for var Fila in Filas5 do
  begin
    Nom := Fila[0];
    var ElTexto := Fila[1];
    Como := Fila[2];
    Ascii(P, O, Nom);
    Out_ := Llama('delphi_edit', ['path', P, 'old', '  Texto = ''Accion'';', 'new', Format('  Texto = ''%s'';', [ElTexto])]);
    Check(Format('...un ASCII con %s, cuyos bytes CP1252 se leerian como UTF-8: UTF-8 con BOM', [Como]), Crudo(P) = 'ï»¿' +
      O.Replace('''Accion''', AUtf8(Format('''%s''', [ElTexto]))), Dice([Copy(Out_, 1, 300), Copy(Crudo(P), 1, 60)]));
  end;
  // una tanda que pone una Omega y la quita: el fichero era ASCII al empezar y lo es al acabar; heredaba el BOM de en medio
  // (revisor propio de la 4.1, medido)
  var A9: string;
  Ascii(A9, O, 'UAscii9.pas');
  Out_ := Llama('delphi_edit', ['path', A9, 'edits',
    EnJson(Lista([Obj(['old', '  Texto = ''Accion'';', 'new', '  Texto = ''Ω'';']),
    Obj(['old', '  Texto = ''Ω'';', 'new', '  Texto = ''y'';'])]))]);
  Check('...una tanda que pone una Omega y la quita deja el fichero ASCII sin BOM (heredaba el de en medio)',
    Crudo(A9) = O.Replace('''Accion''', '''y'''), Dice([Copy(Out_, 1, 300), Copy(Crudo(A9), 1, 40)]));
  var A8: string;
  Ascii(A8, O, 'UAscii8.pas');
  Llama('delphi_edit', ['path', A8, 'old', '  Texto = ''Accion'';', 'new', '  Texto = ''“CAFÉ”'';']);
  Check('...con la comilla de apertura ya no es UTF-8 valido: CP1252, como el IDE',
    Crudo(A8) = O.Replace('''Accion''', ''''#$0093'CAFÉ'#$0094''''), Copy(Crudo(A8), 1, 80));
  var U8 := DIR + '\UYaUtf8.pas';
  EscribeCrudo(U8, AUtf8('unit UYaUtf8;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ''Caña'';'#13#10'  B = ' +
      '''x'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  Llama('delphi_edit', ['path', U8, 'old', '  B = ''x'';', 'new', '  B = ''Acción'';']);
  B := Crudo(U8);
  Check('...uno que YA tiene su codificacion (UTF-8 sin BOM con acentos) la conserva: ni BOM ni CP1252',
    B.StartsWith('unit') and B.Contains(AUtf8('B = ''Acción'';')), Copy(B, 1, 120));
  var Md := DIR + '\leeme_ascii.md';
  EscribeCrudo(Md, '# titulo'#13#10'nada'#13#10);
  Out_ := Llama('delphi_textedit', ['path', Md, 'old', 'nada', 'new', 'OmegaΩ']);
  // lo que no lee dcc sigue la preferencia del IDE para un ASCII: con UTF-8 se escribe UTF-8 SIN BOM; con ANSI la Omega no
  // cabe y se niega - y entonces esto no mide la regla (un fichero sin tocar tampoco tiene BOM)
  var IDEPrefiereUtf8 := not Fallo(Out_);
  // NOTA solo si la negativa es la de la pagina (EDIT-078): cualquier otra (un parametro, otra puerta) dejaba la regla sin
  // medir y en verde (revisor de baterias, 18-oct-2026)
  if Abre(Out_, SR_EDIT_CARACTERES_NO_CABEN_FMT) then
    Writeln('NOTA: la regla del .md no se mide: el IDE de esta maquina prefiere ANSI y la Omega se niega')
  else if Fallo(Out_) then
    Check('...la Omega en un .md se escribe, o se niega por la pagina (EDIT-078): nada mas', False, Copy(Out_, 1, 300))
  else
    Check('...y un fichero que no lee dcc (un .md) no entra en la regla: UTF-8 sin BOM, sin ganar uno',
      Crudo(Md) = '# titulo'#13#10'OmegaÎ©'#13#10, Copy(Crudo(Md), 1, 40));
  // UTF-32 (4.1 de la 1.18.0): el IDE lo ofrece al guardar un .pas (LE y BE) y el motor lo leia como UTF-16 LE (FF FE 00 00
  // empieza por FF FE) y el BE como binario. dcc no lo compila (F2438, medido), pero un fichero asi se lee y se edita con SUS
  // bytes: lo no tocado igual byte a byte, y el BOM con el.
  var LosBe6: TArray<Boolean> := [False, True];
  var LosNom6: TArray<string> := ['U32LE.pas', 'U32BE.pas'];
  var LosEnc6: TArray<string> := ['utf32-le', 'utf32-be'];
  var LosCodec6: TArray<string> := ['utf-32-le', 'utf-32-be'];
  var LosBom6: TArray<string> := ['ÿþ'#0#0, #0#0'þÿ'];
  for var N6 := 0 to 1 do
  begin
    var Be := LosBe6[N6];
    Nom := LosNom6[N6];
    var Enc32 := LosEnc6[N6];
    var Codec := LosCodec6[N6];
    var Bom := LosBom6[N6];
    P := DIR + '\' + Nom;
    var S := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ''Caña '#$D83D#$DE00''';'#13#10'  ' +
        'B = ''x'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, [Nom.Substring(0, Length(Nom) - 4)]);
    EscribeCrudo(P, Bom + Codifica(S, Codec));
    Out_ := Llama('delphi_read', ['path', P]);
    Check(Format('%s: delphi_read la reconoce por su BOM (encoding=%s, eol=CRLF) y la decodifica, fuera del plano ' +
        'basico tambien', [Enc32, Enc32]), Out_.Contains(Format('encoding=%s', [Enc32])) and Out_.Contains('eol=CRLF') and
      Out_.Contains('A = ''Caña '#$D83D#$DE00''';'), Copy(Out_, 1, 300));
    Out_ := Llama('delphi_search', ['root', P, 'query', 'Caña']);
    // (revisor de baterias de la 1.27) '"total":1' casaba tambien con 10..19: el total leido
    Check(Format('%s: delphi_search la lee (no es binario)', [Enc32]), TJson.De(Out_)['total'].Num = 1, Copy(Out_, 1, 300));
    Out_ := Llama('delphi_edit', ['path', P, 'old', '  B = ''x'';', 'new', '  B = ''Acción'';']);
    B := Crudo(P);
    Check(Format('%s: delphi_edit escribe con SU codificacion, BOM incluido, y lo no tocado byte a byte', [Enc32]), B = Bom +
      Codifica(S.Replace('B = ''x''', 'B = ''Acción'''), Codec), Dice([Copy(Out_, 1, 300), Copy(B, 1, 40)]));
  end;
  var T32 := DIR + '\notas32.txt';
  EscribeCrudo(T32, 'ÿþ'#0#0 + Codifica('uno'#13#10'dos ñ'#13#10, 'utf-32-le'));
  Out_ := Llama('delphi_textedit', ['path', T32, 'old', 'uno', 'new', 'tres']);
  Check('utf32-le: delphi_textedit tambien (la misma pareja detector/escritor)', Crudo(T32) = 'ÿþ'#0#0 +
    Codifica('tres'#13#10'dos ñ'#13#10, 'utf-32-le'), Copy(Out_, 1, 300));
  // ...y un .inc tambien: dcc lee cada uno con SU BOM, aunque lo incluya un .pas sin BOM (medido en Sonda32 el 9-oct-2026)
  var Inc := DIR + '\UAscii.inc';
  EscribeCrudo(Inc, 'Texto = ''Accion'';'#13#10);
  Llama('delphi_edit', ['path', Inc, 'old', 'Texto = ''Accion'';', 'new', 'Texto = ''OmegaΩ'';']);
  Check('...un .inc ASCII con un caracter que no cabe en CP1252: UTF-8 con BOM, como un .pas',
    Crudo(Inc) = 'ï»¿Texto = ''OmegaÎ©'';'#13#10, Crudo(Inc));
  // LA REGLA DE IDA Y VUELTA (David, 9-oct-2026), en los DOS escritores: lo que no vuelve igual por su codificacion no se
  // reescribe - cambiaria bytes que nadie toco. Se lee (avisando, READ-007) y NINGUN escritor lo toca: delphi_edit,
  // delphi_textedit, delphi_changeset (EDIT-038 era solo de la entrada de delphi_edit, y ninguna bateria lo miraba)
  // (1) BOM de UTF-8 y el cuerpo en CP1252: la lectura REVENTABA (SYS-006) y la busqueda tambien (medido en produccion)
  var Roto := DIR + '\UBomRoto.pas';
  var Roto_2 := 'ï»¿unit UBomRoto;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  S = ''gestión'';'#13#10'  T = ' +
      '1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Roto, Roto_2);
  Out_ := Llama('delphi_read', ['path', Roto]);
  Check('ida y vuelta: un BOM de UTF-8 con el cuerpo roto se LEE (no SYS-006) y lo dice (READ-007)',
    Es(Out_, SN_READ_BYTES_NO_VUELVEN_FMT) and Out_.Contains('T = 1;') and not Fallo(Out_), Copy(Out_, 1, 300));
  Out_ := Llama('delphi_search', ['root', Roto, 'query', 'T = 1']);
  Check('ida y vuelta: ...y se BUSCA (no SYS-006)', TJson.De(Out_)['total'].Num = 1, Copy(Out_, 1, 300));
  IntactoTras('delphi_edit en un BOM de UTF-8 con el cuerpo roto', Roto, Roto_2,
    Llama('delphi_edit', ['path', Roto, 'old', '  T = 1;', 'new', '  T = 2;']));
  var Rotot := DIR + '\roto.txt';
  var Rotot_2 := 'ï»¿uno'#13#10'gestión'#13#10;
  EscribeCrudo(Rotot, Rotot_2);
  IntactoTras('delphi_textedit en un BOM de UTF-8 con el cuerpo roto', Rotot, Rotot_2,
    Llama('delphi_textedit', ['path', Rotot, 'old', 'uno', 'new', 'dos']));
  R := Llama('delphi_changeset', ['command', 'begin']);
  Cid := IdDeChangeset(R);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Roto, 'old', '  T = 1;', 'new',
    '  T = 3;']);
  // (el ensayo del preview pasa por el escritor: la negativa sale YA en el preview, y el commit queda bloqueado)
  IntactoTras('delphi_changeset (su preview) en un BOM de UTF-8 con el cuerpo roto', Roto, Roto_2,
    Llama('delphi_changeset', ['command', 'preview', 'id', Cid]));
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  // lo que lo para es el bloqueo del preview no limpio (CHSET-016), no la regla del escritor: se dice asi (revisor de
  // baterias, 18-oct-2026)
  Check('ida y vuelta: ...y su commit queda bloqueado (CHSET-016) sin tocar un byte', Abre(R, SR_CHANGESET_NOT_PREVIEWED) and
    (Crudo(Roto) = Roto_2), Copy(R, 1, 300));
  // (2) un UTF-32 mal formado (le sobran dos bytes al final)
  var U32m := DIR + '\U32Mal.pas';
  var U32m_2 := 'ÿþ'#0#0 + Codifica('unit U32Mal;'#13#10'  T = 1;'#13#10'end.'#13#10, 'utf-32-le') + 'A'#0;
  EscribeCrudo(U32m, U32m_2);
  Out_ := Llama('delphi_read', ['path', U32m]);
  Check('ida y vuelta: un UTF-32 mal formado se lee y lo dice (READ-007)', Es(Out_, SN_READ_BYTES_NO_VUELVEN_FMT) and
    Out_.Contains('encoding=utf32-le'), Copy(Out_, 1, 300));
  IntactoTras('delphi_edit en un UTF-32 mal formado', U32m, U32m_2,
    Llama('delphi_edit', ['path', U32m, 'old', '  T = 1;', 'new', '  T = 2;']));
  // (3) un CP1252 cuyos UNICOS bytes altos parecen una forma larga de UTF-8 (E0 80 80, prohibida por RFC 3629): se detectaba
  // UTF-8 y su lectura reventaba
  var Larga_ := DIR + '\ULarga.pas';
  var Larga__2 := 'unit ULarga;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  S = ''à'#$0080#$0080''';'#13#10'  T ' +
      '= 1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Larga_, Larga__2);
  Out_ := Llama('delphi_read', ['path', Larga_]);
  Check('UTF-8 estricto: E0 80 80 no es UTF-8 (RFC 3629): se lee como cp1252', Out_.Contains('encoding=cp1252') and
    Out_.Contains('S = ''à€€'';'), Copy(Out_, 1, 300));
  Llama('delphi_edit', ['path', Larga_, 'old', '  T = 1;', 'new', '  T = 2;']);
  Check('...y se edita con sus mismos bytes', Crudo(Larga_) = Larga__2.Replace('T = 1;', 'T = 2;'), Copy(Crudo(Larga_), 1, 80));
  // (4) el OTRO escritor (PatchSaveText: un ancla de bloque) sobre el fichero roto
  IntactoTras('un ancla de BLOQUE en un BOM de UTF-8 con el cuerpo roto', Roto, Roto_2,
    Llama('delphi_edit', ['path', Roto, 'edits', EnJson(Lista([Obj(['old', '  T = 1;'#10#10'implementation', 'new',
    '  T = 2;'#10#10'implementation'])]))]));
  // (5) ...y lo que lo cura: restore copia BYTES, y su vista previa lee el fichero roto sin reventar
  var Cura := DIR + '\UCura.pas';
  var Bueno := 'unit UCura;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  S = ''gestión'';'#13#10'  T = ' +
      '1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Cura, Bueno);
  // su copia del dia: la buena
  Llama('delphi_edit', ['path', Cura, 'old', '  T = 1;', 'new', '  T = 2;']);
  // alguien le pone un BOM de UTF-8: cuerpo roto
  EscribeCrudo(Cura, 'ï»¿' + Bueno);
  Out_ := Llama('delphi_edit', ['path', Cura, 'restore', True]);
  var Out2Leido := Llama('delphi_edit', ['path', Cura, 'restore', True, 'confirm', True]);
  Check('ida y vuelta: restore, que copia bytes, cura un fichero roto (y su vista previa no revienta)', not Fallo(Out_) and
    not Fallo(Out2Leido) and (Crudo(Cura) = Bueno), Dice([Copy(Out_, 1, 200), Copy(Out2Leido, 1, 200)]));
  // (6) un U+FFFD que esta DE VERDAD en el fichero (EF BF BD en un UTF-8 valido) no es un byte roto: vuelve igual y se edita
  var Fffd := DIR + '\UFffd.pas';
  var FF := 'ï»¿' + AUtf8('unit UFffd;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  S = ''a'#$FFFD'b ñ'';'#13#10' ' +
      ' T = 1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  EscribeCrudo(Fffd, FF);
  Out_ := Llama('delphi_edit', ['path', Fffd, 'old', '  T = 1;', 'new', '  T = 2;']);
  Check('ida y vuelta: un U+FFFD legitimo (EF BF BD en un UTF-8 valido) vuelve igual: se edita, byte a byte',
    Crudo(Fffd) = FF.Replace('T = 1;', 'T = 2;'), Dice([Copy(Out_, 1, 300), Copy(Crudo(Fffd), 1, 60)]));
  // (7) READ-007 nombra la primera linea que no cuadra y, en un UTF-8, como seria en la otra lectura: el agente ve las dos y
  // lo arregla en el IDE (David)
  Out_ := Llama('delphi_read', ['path', Roto]);
  Check('ida y vuelta: READ-007 nombra la primera linea que no cuadra y como se leeria en cp1252 (gestión)',
    Out_.Contains(TrozoDeFormato(SF_READ_PRIMERA_NO_CUADRA_FMT, 0)) and
    Out_.Contains(Format(SF_READ_OTRA_LECTURA_FMT, ['cp1252', '']).TrimRight) and Out_.Contains('S = ''gestión'';'),
    Copy(Out_, 1, 600));
  // (8) acentos UTF-8 validos y una secuencia prohibida (un sustituto en CESU-8) no son UTF-8: el juez de la RTL dice que no,
  // y el IDE y dcc lo leen en ANSI. El servidor tambien (David: "si hay juez lo seguimos"; una regla propia de "UTF-8 danado"
  // dejaba sin editar un CP1252 legitimo con comillas tipograficas)
  var Dan := DIR + '\UDanado.pas';
  var DAN_2 := 'unit UDanado;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  S = ''gestiÃ³n'';'#13#10'  R = ' +
      '''í ½í¸'#$0080''';'#13#10'  T = 1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Dan, DAN_2);
  Out_ := Llama('delphi_read', ['path', Dan]);
  Check('UTF-8 mezclado con una secuencia prohibida: se lee como cp1252, como el IDE y dcc',
    Out_.Contains('encoding=cp1252') and not Es(Out_, SN_READ_BYTES_NO_VUELVEN_FMT), Copy(Out_, 1, 400));
  Llama('delphi_edit', ['path', Dan, 'old', '  T = 1;', 'new', '  T = ''Acción'';']);
  Check('...y se edita en cp1252, con sus mismos bytes', Crudo(Dan) = DAN_2.Replace('T = 1;', 'T = ''Acción'';'),
    Copy(Crudo(Dan), 1, 80));
  // (9) un UTF-16 con un byte suelto al final: delphi_edit lo reescribia SIN el byte (la RTL lo dejaba fuera callado). Se lee
  // con U+FFFD y nadie lo reescribe
  var U16 := DIR + '\U16Impar.pas';
  var U16_2 := 'ÿþ' + AUtf16('unit U16Impar;'#13#10'  T = 1;'#13#10'end.'#13#10) + 'A';
  EscribeCrudo(U16, U16_2);
  Out_ := Llama('delphi_read', ['path', U16]);
  Check('UTF-16 con un byte suelto al final: se lee, el byte sale U+FFFD y READ-007 lo dice',
    Es(Out_, SN_READ_BYTES_NO_VUELVEN_FMT) and Out_.Contains(#$FFFD), Copy(Out_, 1, 300));
  IntactoTras('delphi_edit en un UTF-16 con un byte suelto (lo reescribia sin el)', U16, U16_2,
    Llama('delphi_edit', ['path', U16, 'old', '  T = 1;', 'new', '  T = 2;']));
  // (10) un changeset que BORRA un fichero roto y lo CREA de nuevo: el ensayo del create miraba el viejo (EDIT-038 falso en el
  // preview, que bloqueaba el commit)
  var X := DIR + '\URecrea.pas';
  EscribeCrudo(X, Roto_2.Replace('UBomRoto', 'URecrea'));
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', X]);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'create', 'path', X, 'content',
    'unit URecrea;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10]);
  var Pv := Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  B := Crudo(X);
  Check('ida y vuelta: delete + create de un fichero roto: el preview no niega el create (es NUEVO) y el commit lo deja nuevo',
    SinPendientes(Pv) and B.Contains('unit URecrea;') and not B.Contains('gesti'),
    Dice([Copy(Pv, 1, 300), Copy(R, 1, 300), Copy(B, 1, 60)]));
  // el origen de la llamada se ancla de nuevo si la ruta cambia de contenido por otro camino (revisor propio de la 4.1,
  // medido): un changeset que editaba P, lo borraba, movia a P un fichero en UTF-8 con BOM y lo editaba otra vez dejaba P en
  // CP1252 - transcodificaba un fichero que SI tenia codificacion. Desde la B de la 1.19.2 una unidad no se mueve por
  // changeset (CHSET-033: el move suelto le dejaba la cabecera, el form y los proyectos mal)... (revisor de baterias de la
  // 1.27) y con .txt el check no media nada: EncAlEscribir (Lsp.Puertas) sale antes de OrigenDeLaLlamada para lo que no es un
  // FUENTE. Desde la 1.23 (V19, CHSET-033 retirado) una unidad se mueve por changeset como el operador: vuelven a ser .pas
  var Pm := DIR + '\movp.pas';
  var QmLeido := DIR + '\movq.pas';
  EscribeCrudo(Pm, 'unit movp;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  X = 1;'#13#10'  T = ' +
      '1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  var QM := 'ï»¿' + AUtf8('unit movq;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  S = ''gestión'';'#13#10'  T = ' +
      '1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  EscribeCrudo(QmLeido, QM);
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Pm, 'old', '  X = 1;', 'new', '  X = 2;']);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', Pm]);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', QmLeido, 'dest', Pm]);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Pm, 'old', '  T = 1;', 'new', '  T = 2;']);
  Pv := Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('origen: edit P / delete P / move Q->P / edit P deja en P la codificacion de Q (UTF-8 con BOM), no CP1252',
    Crudo(Pm) = QM.Replace('T = 1;', 'T = 2;'), Dice([Copy(Pv, 1, 200), Copy(R, 1, 300), Copy(Crudo(Pm), 1, 60)]));
  // ...y conserva CUAL tenia: una tanda que quita el unico acento de un CP1252 y pone otro lo dejaba en UTF-8 sin BOM (la
  // preferencia del IDE para lo que ya parecia ASCII) segun el orden (revisor propio de la 4.1, medido; tambien 1.17)
  var Ua := DIR + '\UUnAcento.pas';
  var UA_2 := 'unit UUnAcento;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ''é'';'#13#10'  B = ' +
      '''x'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Ua, UA_2);
  Out_ := Llama('delphi_edit', ['path', Ua, 'edits',
    EnJson(Lista([Obj(['old', '  A = ''é'';', 'new', '  A = ''e'';']),
    Obj(['old', '  B = ''x'';', 'new', '  B = ''Descripción'';'])]))]);
  if not IDEPrefiereUtf8 then
    Writeln('NOTA: el check del unico acento no distingue aqui: con el IDE en ANSI el codigo viejo tambien daba CP1252 ' +
        '(lo mide LspTests.Encodings.EncAlEscribirConservaLaCodificacionDelOrigen)');
  // (revisor de baterias de la 1.27) GUARDA: sin el origen de la llamada tambien sale CP1252 (AnsiSinAmbiguedad elige la ANSI
  // para un ASCII que pasa a tener una o con tilde). Lo que lo distingue es el gemelo de abajo
  Check('origen: una tanda que quita el unico acento y pone otro deja el fichero en CP1252 (acababa en UTF-8 sin BOM)',
    Crudo(Ua) = UA_2.Replace('''é''', '''e''').Replace('''x''', '''Descripción'''),
    Dice([Copy(Out_, 1, 300), Copy(Crudo(Ua), 1, 80)]));
  // ...el gemelo que SI mide el origen: el mismo en UTF-8 SIN BOM. Sin recordar lo de antes de la llamada, la segunda entrada
  // lo ve ASCII y AnsiSinAmbiguedad lo pasa a CP1252; con el origen, se queda en UTF-8 sin BOM
  var U8a := DIR + '\UUnAcentoU8.pas';
  var U8A_2 := UA_2.Replace('UUnAcento', 'UUnAcentoU8').Replace('''é''', AUtf8('''é'''));
  EscribeCrudo(U8a, U8A_2);
  Out_ := Llama('delphi_edit', ['path', U8a, 'edits',
    EnJson(Lista([Obj(['old', '  A = ''é'';', 'new', '  A = ''e'';']),
    Obj(['old', '  B = ''x'';', 'new', '  B = ''Descripción'';'])]))]);
  Check('origen: ...y en un UTF-8 sin BOM, la misma tanda lo deja en UTF-8 sin BOM (no en la ANSI que elige un ASCII)',
    Crudo(U8a) = U8A_2.Replace(AUtf8('''é'''), '''e''').Replace('''x''', AUtf8('''Descripción''')),
    Dice([Copy(Out_, 1, 300), Copy(Crudo(U8a), 1, 80)]));
  // EDIT-080 solo cuando el fichero NO tenia codificacion: un UTF-8 con BOM y solo ASCII ya tiene una (Measure no cuenta el
  // BOM y decia "era ASCII puro")
  var Bomasc := DIR + '\UBomAscii.pas';
  var BA := 'ï»¿unit UBomAscii;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  T = ' +
      '''x'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Bomasc, BA);
  Out_ := Llama('delphi_edit', ['path', Bomasc, 'old', '  T = ''x'';', 'new', '  T = ''Acción'';']);
  Check('EDIT-080: un UTF-8 con BOM y solo ASCII ya tenia codificacion: la conserva y no dice "era ASCII puro"',
    not Es(Out_, SN_EDIT_ERA_ASCII_PURO_FMT) and (Crudo(Bomasc) = BA.Replace('''x''', AUtf8('''Acción'''))), Cola(Out_, 400));
  // el primer caracter no ASCII lo decide la LLAMADA, no cada escritura (revisor propio de la 4.1, medido el 9-oct-2026): una
  // tanda con la vocal acentuada y luego la Omega se negaba -la primera entrada fijaba CP1252- y al reves salia en UTF-8 con
  // BOM; el preview de un changeset decia que si y su commit que no
  var EA := Dic(['old', '  A = ''Accion'';', 'new', '  A = ''Acción'';']);
  var EO := Dic(['old', '  B = ''x'';', 'new', '  B = ''Ω'';']);
  var LosNom7: TArray<string> := ['UOrdAO.pas', 'UOrdOA.pas'];
  var LosEds7: TArray<TArray<string>> := [[EA.Txt, EO.Txt], [EO.Txt, EA.Txt]];
  var LosComo7: TArray<string> := ['la vocal y luego la Omega', 'la Omega y luego la vocal'];
  for var N7 := 0 to 1 do
  begin
    Nom := LosNom7[N7];
    var Eds := LosEds7[N7];
    Como := LosComo7[N7];
    Ascii2(P, O, Nom);
    Out_ := Llama('delphi_edit', ['path', P, 'edits', EnJson(ListaJson(Eds))]);
    Check(Format('el primer caracter no ASCII lo decide la LLAMADA: una tanda con %s acaba en UTF-8 con BOM', [Como]),
      Crudo(P) = Final_(O), Dice([Copy(Out_, 1, 300), Copy(Crudo(P), 1, 60)]));
    Check(Format('...sin la falsa alarma de acentos (EDIT-081) cuando la tanda pasa de CP1252 a UTF-8 con BOM (%s)', [Como]),
      not Es(Out_, SN_EDIT_ACENTOS_FUERA_CUADRO_FMT), Cola(Out_, 500));
    Ascii2(P, O, 'Cs' + Nom);
    Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
    for var E in Eds do
      Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', P, 'old', TJson.De(E)['old'].Txt,
        'new', TJson.De(E)['new'].Txt]);
    Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
    R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
    Check(Format('...y un changeset con %s: el commit hace lo que dijo su preview (UTF-8 con BOM)', [Como]),
      Crudo(P) = Final_(O), Dice([Copy(R, 1, 300), Copy(Crudo(P), 1, 60)]));
  end;
  // A41 de la 1.23: la ETIQUETA de un fuente solo ASCII y sin BOM. El detector lo lee en la preferencia del IDE para los
  // ficheros nuevos y READ-005 decia encoding=utf8 de una unit que el IDE abre como ANSI (David, 24-oct); las dos lo leen
  // igual, y se dice asi en toda tool (EtiquetaDeCodificacion). Con su primer acento, la del escritor
  var ETQ := 'encoding=' + SF_TEXT_ASCII_COMPATIBLES + '  ';
  var Pa := DIR + '\UEtiqAscii.pas';
  EscribeCrudo(Pa, 'unit UEtiqAscii;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ' +
      '''Cana'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Out_ := Llama('delphi_read', ['path', Pa]);
  Check('A41 delphi_read de un fuente ASCII sin BOM: encoding=ascii (utf8/ansi compatible), no utf8 (ROJO contra r1222bz)',
    Out_.Contains(ETQ), Copy(Out_, 1, 200));
  Out_ := Llama('delphi_edit', ['path', Pa, 'old', '  A = ''Cana'';', 'new', '  A = ''Canas'';']);
  Check('A41 ...una edicion que lo deja ASCII lo dice igual en el eco de delphi_edit', Out_.Contains(ETQ), Copy(Out_, 1, 300));
  Out_ := Llama('delphi_edit', ['path', Pa, 'old', '  A = ''Canas'';', 'new', '  A = ''Cañas'';']);
  B := Crudo(Pa);
  Check('A41 ...y con su primer acento, la del escritor (ANSI sin BOM, como el IDE al guardar), no la etiqueta ASCII',
    not Out_.Contains(ETQ) and B.Contains('ñ') and not B.StartsWith('ï»¿'), Dice([Copy(Out_, 1, 300), Copy(B, 1, 80)]));
  var Ta := DIR + '\etiq_ascii.md';
  EscribeCrudo(Ta, '# titulo'#13#10'linea uno'#13#10);
  Out_ := Llama('delphi_textedit', ['path', Ta, 'old', 'linea uno', 'new', 'linea dos']);
  Check('A41 ...y delphi_textedit, al editar un texto que sigue ASCII (era solo su create)', Out_.Contains(ETQ),
    Copy(Out_, 1, 300));
  // (r5 de la 1.18.0, regla 5 de David) un FUENTE en UTF-8 sin BOM con acentos se lee y se escribe como UTF-8 (sus bytes), y
  // al LEERLO READ-008 dice que dcc lo compilara como ANSI y que la salida es guardarlo en el IDE (le pone el BOM). Con BOM,
  // solo ASCII, o un form (que sin BOM se lee en ANSI, como dcc), no
  Out_ := Llama('delphi_read', ['path', U8]);
  Check('READ-008: un fuente UTF-8 sin BOM con acentos lo dice al leerlo (dcc lo compila como ANSI)',
    Es(Out_, SN_READ_UTF8_SIN_BOM_FMT) and Out_.Contains('encoding=utf8 '), Copy(Out_, 1, 500));
  // ...tambien con el acento SOLO en la ruta de una directiva: dcc la lee en ANSI (revisor de la tanda rapida, TR-B1: la vista
  // sin directivas no lo veia)
  var Dir8 := DIR + '\UDirect8.pas';
  EscribeCrudo(Dir8, AUtf8('unit UDirect8;'#13#10#13#10'interface'#13#10#13#10'{$I ' +
      '..\Café\x.inc}'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  Out_ := Llama('delphi_read', ['path', Dir8]);
  Check('...y con el acento solo en la ruta de un {$I} (dcc lee la directiva en ANSI)', Es(Out_, SN_READ_UTF8_SIN_BOM_FMT),
    Copy(Out_, 1, 300));
  Out_ := Llama('delphi_edit', ['path', U8, 'old', '  A = ''Caña'';', 'new', '  A = ''Cañas'';']);
  Check('...y escribirlo no le toca la codificacion (sigue UTF-8 sin BOM)', Crudo(U8).StartsWith('unit') and
    Crudo(U8).Contains(AUtf8('A = ''Cañas'';')), Cola(Out_, 600));
  // los acentos SOLO en comentarios: dcc no los mete en el programa (r5-L8)
  var R8 := Dic(['UConBom8.pas', 'ï»¿' + AUtf8('unit UConBom8;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  A = ' +
      '''Caña'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10), 'UAsciiR8.pas',
    'unit UAsciiR8;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, 'FUtf8Sin.dfm',
    AUtf8('object F: TForm'#13#10'  Caption = ''Caña'''#13#10'end'#13#10), 'UComent8.pas',
    AUtf8('unit UComent8;'#13#10#13#10'// Año con eñe'#13#10'{ y aquí ' +
        '}'#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10)]);
  for Nom in R8.Textos do
  begin
    Bytes := R8.Debe(Nom).Txt;
    EscribeCrudo(DIR + '\' + Nom, Bytes);
    Out_ := Llama('delphi_read', ['path', DIR + '\' + Nom]);
    // (lo leyo: un INTERNAL tampoco traia READ-008)
    Check(Format('...READ-008 no sale en %s (con BOM, solo ASCII, acentos solo en comentarios o un form)', [Nom]),
      not Fallo(Out_) and Out_.Contains('encoding=') and not Es(Out_, SN_READ_UTF8_SIN_BOM_FMT), Copy(Out_, 1, 300));
  end;
  // P3-L9 de la 1.18.0: borrar una linea EN BLANCO. No tiene texto que copiar como ancla (EDIT-056 pedia "old" con la linea, y
  // una vacia no se puede dar: el rodeo era un bloque de tres lineas). delete + atline SIN old la borra si ESA linea esta en
  // blanco - lo que casa con un ancla vacia, la regla del motor -; si tiene texto, EDIT-123 citandola, y EDIT-124 si no
  // existe. Igual en la tanda y en delphi_textedit, la gemela. Contra el binario de antes: EDIT-056/TEXT-003.
  var Bl := DIR + '\UBlanca.pas';
  var Blsrc := 'unit UBlanca;'#13#10#13#10'interface'#13#10#13#10' '#9#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(Bl, Blsrc);
  Out_ := Llama('delphi_edit', ['path', Bl, 'delete', True, 'atline', 5]);
  Check('P3-L9: delete + atline sin old borra la linea EN BLANCO (blancos y tabuladores cuentan como blanca)',
    Crudo(Bl) = 'unit UBlanca;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, Copy(Out_, 1, 400));
  AntesLeido := Crudo(Bl);
  Out_ := Llama('delphi_edit', ['path', Bl, 'delete', True, 'atline', 3]);
  Check('...una linea CON texto no se borra sin old: EDIT-123 la cita y no se escribe nada',
    Abre(Out_, SR_EDIT_LINEA_NO_EN_BLANCO_FMT) and Out_.Contains('interface') and (Crudo(Bl) = AntesLeido), Copy(Out_, 1, 400));
  Out_ := Llama('delphi_edit', ['path', Bl, 'delete', True, 'atline', 40]);
  Check('...una linea que no existe: EDIT-124', Abre(Out_, SR_EDIT_LINEA_EN_BLANCO_NO_EXISTE_FMT) and (Crudo(Bl) = AntesLeido),
    Copy(Out_, 1, 300));
  Out_ := Llama('delphi_edit', ['path', Bl, 'delete', True]);
  Check('...sin old y sin atline sigue siendo EDIT-056 (que linea, no se adivina)',
    Abre(Out_, SR_EDIT_DELETE_TRUE_NECESITA_OLD) and (Crudo(Bl) = AntesLeido), Copy(Out_, 1, 300));
  Out_ := Llama('delphi_edit', ['path', Bl, 'edits', EnJson(Lista([Obj(['delete', True, 'atline', 2])]))]);
  Check('...y en una tanda (la entrada sin old con delete y atline)',
    Crudo(Bl) = 'unit UBlanca;'#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, Copy(Out_, 1, 400));
  // 8.11: "edits" se publica como ARRAY de objetos (el cliente que valida contra el esquema rechazaba el array antes de
  // llamar, Hermes 8-oct) y un array REAL se aplica; el texto con el JSON dentro se sigue aceptando (arriba, json.dumps)
  Out_ := Llama('delphi_edit', ['path', Bl, 'edits', Lista([Obj(['delete', True, 'atline', 3])])]);
  // (GUARDA: el binder acepta un array desde el 25-sep; lo que 8.11 cambia - el esquema - lo miden los dos checks de abajo)
  Check('8.11: edits como array JSON real se aplica (guarda)',
    Crudo(Bl) = 'unit UBlanca;'#13#10'interface'#13#10'implementation'#13#10#13#10'end.'#13#10, Copy(Out_, 1, 400));
  var Tl := TJson.De(Srv.Entera('tools/list', Obj([]))).Debe('result').Debe('tools');
  for var UnaTool in ['delphi_edit', 'delphi_textedit'] do
  begin
    var Props := ElPrimero(Tl.Lista, function(const XLeido: TJson): Boolean
begin
  Result := (XLeido.Debe('name').Txt = UnaTool);
end).Debe('inputSchema').Debe('properties');
    Check(Format('8.11: %s.edits se publica como array de objetos', [UnaTool]), (Props.Debe('edits')['type'].Txt = 'array') and
      (Props.Debe('edits')['items']['type'].Txt = 'object'), Props.Debe('edits').Txt);
    Check('...y su "new" sigue siendo texto (solo lo marcado con [JsonComoTexto])', Props.Debe('new')['type'].Txt = 'string',
      Props.Debe('new').Txt);
  end;
  var Tx := DIR + '\blanca.txt';
  EscribeCrudo(Tx, 'uno'#13#10#13#10'dos'#13#10);
  Out_ := Llama('delphi_textedit', ['path', Tx, 'delete', True, 'atline', 2]);
  Check('P3-L9 en delphi_textedit: delete + atline sin old borra la linea en blanco', Crudo(Tx) = 'uno'#13#10'dos'#13#10,
    Copy(Out_, 1, 300));
  EscribeCrudo(Tx, 'uno'#13#10#13#10'dos'#13#10);
  Out_ := Llama('delphi_textedit', ['path', Tx, 'delete', True, 'atline', 1]);
  Check('...y una con texto: EDIT-123, la misma negativa que delphi_edit', Abre(Out_, SR_EDIT_LINEA_NO_EN_BLANCO_FMT) and
    (Crudo(Tx) = 'uno'#13#10#13#10'dos'#13#10), Copy(Out_, 1, 300));
  Out_ := Llama('delphi_textedit', ['path', Tx, 'delete', True]);
  Check('...sin old ni atline: EDIT-056, la regla de las dos (era TEXT-003, el mismo hecho con otro codigo)',
    Abre(Out_, SR_EDIT_DELETE_TRUE_NECESITA_OLD), Copy(Out_, 1, 300));
  Out_ := Llama('delphi_textedit', ['path', Tx, 'old', '   ', 'new', 'x']);
  Check('...y un ancla de solo blancos es EDIT-060, como en delphi_edit (casaba con la linea en blanco y la reescribia)',
    Abre(Out_, SR_EDIT_ANCLA_ESTA_VACIA_SOLO) and (Crudo(Tx) = 'uno'#13#10#13#10'dos'#13#10), Copy(Out_, 1, 300));
  Out_ := Llama('delphi_textedit', ['path', Tx, 'edits', EnJson(Lista([Obj(['delete', True, 'atline', 2])]))]);
  Check('...y en una tanda de delphi_textedit', Crudo(Tx) = 'uno'#13#10'dos'#13#10, Copy(Out_, 1, 300));
  // EDIT-091 mira lo que TOCA lo escrito en el fichero que queda, no solo el texto nuevo: una linea escrita en MEDIO de un
  // comentario de llaves de varias lineas con un {$I} citado (o una llave) no avisaba - la llave que lo abre estaba en otra
  // linea (medido el 9-oct-2026 en la suelta y en la tanda; dcc dio E2029). Un comentario anidado LEJOS de lo escrito no avisa
  // (sin ruido).
  P := Llaves('ULlaves1.pas');
  Out_ := Llama('delphi_edit', ['path', P, 'old', '  de varias lineas: la linea del medio', 'new',
    '  de varias lineas: la ruta de un {$I x.inc} del medio']);
  Check('EDIT-091: una linea escrita en medio de un comentario de llaves de varias lineas, con un {$I} dentro',
    Es(Out_, SN_AVISO_LLAVE_ANIDADA_FMT) and Out_.Contains('line 7 ') and not Out_.Contains('line 14 '), Cola(Out_, 700));
  P := Llaves('ULlaves2.pas');
  Out_ := Llama('delphi_edit', ['path', P, 'edits',
    EnJson(Lista([Obj(['old', '  se edita aparte. }', 'new', '  se edita {aparte} en tanda. }'])]))]);
  Check('...y en una tanda, con una llave dentro', Es(Out_, SN_AVISO_LLAVE_ANIDADA_FMT) and Out_.Contains('line 7 ') and
    not Out_.Contains('line 14 '), Cola(Out_, 700));
  P := Llaves('ULlaves3.pas');
  Out_ := Llama('delphi_edit', ['path', P, 'old', '  de varias lineas: la linea del medio', 'new',
    '  de varias lineas: sin llaves aqui']);
  Check('...sin llave nueva no avisa, ni del anidado de lejos', not Fallo(Out_) and not Es(Out_, SN_AVISO_LLAVE_ANIDADA_FMT),
    Cola(Out_, 500));
  var P4 := DIR + '\ULlaves4.pas';
  EscribeCrudo(P4, 'unit ULlaves4;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'{ primero'#13#10'  ' +
      'sigue }'#13#10'{ segundo }'#13#10#13#10'end.'#13#10);
  Out_ := Llama('delphi_edit', ['path', P4, 'old', '  sigue }', 'delete', True]);
  Check('...y borrar la linea que cerraba un comentario deja el de debajo DENTRO: lo avisa',
    Es(Out_, SN_AVISO_LLAVE_ANIDADA_FMT) and Out_.Contains('line 7 '), Cola(Out_, 500));
  // lo del revisor de la noche (10-oct): M-3 un rango sin old (delete + atline + toline) borraba desde una linea en blanco lo
  // que hubiera, sin ancla de texto: EDIT-125 en las dos tools; B-3 occurrence sin old en una tanda decia "aparece 0 veces":
  // EDIT-126; B-1 borrar la linea pegada a un comentario anidado VIEJO (que no abarca la juntura) avisaba EDIT-091 de algo que
  // no se toco
  var M3 := DIR + '\URango.pas';
  var M3src := 'unit URango;'#13#10#13#10'interface'#13#10#13#10'const A = 1;'#13#10'const B = ' +
      '2;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EscribeCrudo(M3, M3src);
  Out_ := Llama('delphi_edit', ['path', M3, 'delete', True, 'atline', 4, 'toline', 6]);
  Check('M-3: delete + atline + toline sin old es EDIT-125 y no se borra nada', Abre(Out_, SR_EDIT_RANGO_SIN_OLD) and
    (Crudo(M3) = M3src), Copy(Out_, 1, 300));
  var Tx3 := DIR + '\rango.txt';
  EscribeCrudo(Tx3, 'uno'#13#10#13#10'dos'#13#10'tres'#13#10);
  Out_ := Llama('delphi_textedit', ['path', Tx3, 'delete', True, 'atline', 2, 'toline', 4]);
  Check('...y en delphi_textedit', Abre(Out_, SR_EDIT_RANGO_SIN_OLD) and
    (Crudo(Tx3) = 'uno'#13#10#13#10'dos'#13#10'tres'#13#10), Copy(Out_, 1, 300));
  Out_ := Llama('delphi_edit', ['path', M3, 'edits', EnJson(Lista([Obj(['delete', True, 'occurrence', 1])]))]);
  Check('B-3: occurrence sin old en una tanda es EDIT-126 (no "aparece 0 veces")',
    Es(Out_, SR_PATCH_OCURRENCIA_SIN_TEXTO_FMT) and (Crudo(M3) = M3src), Copy(Out_, 1, 300));
  var B1 := DIR + '\UJuntura.pas';
  EscribeCrudo(B1, 'unit UJuntura;'#13#10#13#10'interface'#13#10#13#10'{ ver {enlace }'#13#10'const A = 1;'#13#10'const ' +
      'B = 2;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Out_ := Llama('delphi_edit', ['path', B1, 'old', 'const A = 1;', 'delete', True]);
  Check('B-1: borrar la linea pegada a un comentario anidado viejo no avisa EDIT-091', not Fallo(Out_) and
    not Es(Out_, SN_AVISO_LLAVE_ANIDADA_FMT), Cola(Out_, 400));
  Cierra(Srv);
end;

initialization
  Apunta('delphi_patch', 'delphi_edit battery', TDelphiPatch);

end.
