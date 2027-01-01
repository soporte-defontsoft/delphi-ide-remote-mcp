unit Bat.Textos124;

{ Textos que confundian a un agente (bloque 6 de la 1.24). Cada uno nacio de una
  llamada medida de Hermes: la herramienta hizo lo correcto y la respuesta no lo decia.

    T1 V221 delphi_move de un fichero a una carpeta que existe: era LSP-016, el de leer,
       que manda a delphi_list; ahora MOVE-026 con la ruta final. Nada se mueve
    T2 V157 delphi_styles lint de un project sin .fmx ni .pas: lookupsUsed 0, sin decir
       que no miro ningun form; con forms, la nota no sale
    T3 V179 delphi_styles set de un color sin la x: STYLE-050, ahora con la forma del
       color; a otra propiedad o a otro valor no se le dice
    T4 V156 delphi_designer lint de un frame con StyleLookup: CLEAN no habla de ellos, y
       ahora lo dice; un form corriente, no
    T5 V158 MOVE-025 dice que crea las carpetas padre
    T6 V148 edits en un form: el informe de cada entrada dice en que objeto cayo
    T7 V189 edits sobre una linea larga: el eco la corta y lo dice (...); una corta, entera
    T8 V190 delphi_signature null: sus causas, no "dentro de un identificador" de LSP-029

  De tests\python\test_textos_124.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TTextos124 = class(TPrueba)
  strict private
    function Guarda(const Rel: string; const ElTexto: string): string;
    function J(const R: string): TJson;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TTextos124.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TTextos124.Guarda(const Rel: string; const ElTexto: string): string;
begin
  var Ruta := Jaula + '\' + Rel;
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
  Result := Ruta;
end;

function TTextos124.J(const R: string): TJson;
begin
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TTextos124.Mide;
begin
  Arranca([], 300);
  // T1
  var F := Guarda('mover\a.txt', 'hola'#10);
  var Carpeta_ := Jaula + '\mover\dentro';
  CreaCarpeta(Carpeta_);
  var R := Llama('delphi_move', ['path', F, 'dest', Carpeta_]);
  Check('T1 V221 un fichero a una carpeta que existe: MOVE-026, con la ruta final y sin mandar a delphi_list; nada se mueve',
    Abre(R, SR_MOVE_DEST_ES_CARPETA_FMT) and R.Contains('a.txt') and not R.Contains('delphi_list') and Existe(F) and
    (Nombres(Carpeta_) = nil), Copy(R, 1, 300));
  R := Llama('delphi_move', ['path', F, 'dest', Carpeta_ + '\a.txt']);
  Check('T1b ...y la ruta que propone es la que vale', not Fallo(R) and Existe(Carpeta_ + '\a.txt'), Copy(R, 1, 300));
  // T7
  var Larga_ := 'const X = ' + '''' + StringOfChar('z', 120) + '''' + ';';
  var P7 := Guarda('eco\U7.pas', '''
    unit U7;
    interface
    // una
    // dos
    implementation
    end.

    ''');
  R := Llama('delphi_edit', ['path', P7, 'edits',
    Lista([Obj(['old', '// una', 'new', Larga_]), Obj(['old', '// dos', 'new', '// corta'])])]);
  Check('T7 V189 el eco de una linea larga dice que la corta, y una corta sale entera', not Fallo(R) and
    R.Contains(StringOfChar('z', 60) + '...') and R.Contains('|// corta') and not R.Contains(StringOfChar('z', 120)),
    Copy(R, 1, 500));
  // T8
  var P8 := Guarda('firma\U8.pas', '''
    unit U8;
    interface
    implementation
    end.

    ''');
  R := Llama('delphi_signature', ['path', P8, 'line', 0, 'character', 0], 240);
  Check('T8 V190 signature null: sus causas, sin el "dentro de un identificador" de LSP-029',
    Abre(R, SN_LSP_NULL_SIGNATURE_NOTE) and not R.Contains('INSIDE an identifier') and R.Contains('delphi_hover'),
    Copy(R, 1, 400));
  // T5
  var G := Guarda('mover\b.txt', 'hola'#10);
  R := Llama('delphi_move', ['path', G, 'dest', Jaula + '\mover\sinext']);
  Check('T5 V158 MOVE-025 dice que las carpetas padre se crean', Es(R, SN_MOVE_DESTINO_SIN_EXTENSION_FMT) and
    R.Contains('parent folders'), Copy(R, 1, 400));
  Check('T5 ...y la carpeta de dest ya existia: sin MOVE-027', not Es(R, SN_MOVE_CARPETA_CREADA_FMT), Copy(R, 1, 400));
  // P6 de la 1.29.1: la carpeta que dest necesita y no existe se crea, y ahora se dice
  var H := Guarda('mover\c.txt', 'hola'#10);
  R := Llama('delphi_move', ['path', H, 'dest', Jaula + '\mover\nueva\sub\c.txt']);
  Check('T5b una carpeta de dest que no existia: se crea y MOVE-027 la nombra', Es(R, SN_MOVE_CARPETA_CREADA_FMT) and
    R.Contains('sub') and TFile.Exists(Jaula + '\mover\nueva\sub\c.txt'), Copy(R, 1, 400));
  // T2 y T3: un .style de verdad
  var Estilo := '''
    object TStyleContainer
      object TLayout
        StyleName = 'cardstyle'
      end
      object TRectangle
        StyleName = 'fondo'
        Fill.Color = xFFF6ECDB
      end
    end

    ''';
  var Plano := Guarda('plano\estilos\t.style', Estilo);
  CreaCarpeta(Jaula + '\vacio');
  R := Llama('delphi_styles', ['command', 'lint', 'path', ExtractFileDir(Plano), 'project', Jaula + '\vacio'], 120);
  var JLeido := J(R);
  Check('T2 V157 un project sin forms: lookupsUsed 0 y lo dice (STYLE-064)', (JLeido['lookupsUsed'].Num = 0) and
    Es(JLeido['noFormsNote'].Txt, SN_STYLES_SIN_FORMS_FMT), Copy(R, 1, 500));
  Guarda('solopas\U.pas', '''
    unit U;
    interface
    implementation
    end.

    ''');
  R := Llama('delphi_styles', ['command', 'lint', 'path', ExtractFileDir(Plano), 'project', Jaula + '\solopas'], 120);
  Check('T2c un .pas sin ningun .fmx: tampoco miro un form, y lo dice', Es(J(R)['noFormsNote'].Txt, SN_STYLES_SIN_FORMS_FMT),
    Copy(R, 1, 500));
  Guarda('confrm\U.fmx', '''
    object Form1: TForm1
      Left = 0
      Top = 0
      ClientHeight = 100
      ClientWidth = 100
    end

    ''');
  R := Llama('delphi_styles', ['command', 'lint', 'path', ExtractFileDir(Plano), 'project', Jaula + '\confrm'], 120);
  Check('T2b con un form mirado no sale', J(R).Algo and not J(R).Trae('noFormsNote'), Copy(R, 1, 500));
  R := Llama('delphi_styles', ['command', 'set', 'path', Plano, 'style', 'fondo', 'prop', 'Fill.Color', 'value', 'fff7dfc5'],
    120);
  Check('T3 V179 un color sin la x: STYLE-050 y su forma', Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) and
    Es(R, SN_STYLES_COLOR_SIN_X), Copy(R, 1, 400));
  R := Llama('delphi_styles', ['command', 'set', 'path', Plano, 'style', 'fondo', 'prop', 'Fill.Color', 'value', 'NoEsColor'],
    120);
  // sobre la MISMA negativa (STYLE-050), la que lleva la pista cuando toca: un set que fallara por otra cosa tampoco la traia
  // (revisor de baterias de la 1.27)
  Check('T3b ...a otro valor no se le dice', Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) and not Es(R, SN_STYLES_COLOR_SIN_X),
    Copy(R, 1, 400));
  // T4
  Guarda('fr\UFr.pas', '''
    unit UFr;

    interface

    uses
      System.Classes, FMX.Forms, FMX.Controls, FMX.StdCtrls, FMX.Types;

    type
      TFrame1 = class(TFrame)
        Button1: TButton;
      end;

    implementation

    {$R *.fmx}

    end.

    ''');
  var Frame := Guarda('fr\UFr.fmx', '''
    object Frame1: TFrame1
      Size.Width = 200.000000000000000000
      Size.Height = 100.000000000000000000
      object Button1: TButton
        StyleLookup = 'cardstyle'
        TabOrder = 0
        Text = 'B'
      end
    end

    ''');
  R := Llama('delphi_designer', ['command', 'lint', 'path', Frame], 240);
  Check('T4 V156 un frame con StyleLookup: lo dice sin que la nota sea un aviso (DSGN-178)',
    Es(R, SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT) and R.Contains('1 StyleLookup'), Copy(R, 1, 600));
  Guarda('fo\UFo.pas', '''
    unit UFo;

    interface

    uses
      System.Classes, FMX.Forms, FMX.Controls, FMX.StdCtrls, FMX.Types;

    type
      TForm2 = class(TForm)
        Button1: TButton;
      end;

    implementation

    {$R *.fmx}

    end.

    ''');
  // con un StyleLookup: el T4b sin el pasaba igual sin la condicion del StyleBook
  var Form := Guarda('fo\UFo.fmx', '''
    object Form2: TForm2
      Left = 0
      Top = 0
      ClientHeight = 100
      ClientWidth = 100
      object Button1: TButton
        StyleLookup = 'cardstyle'
        TabOrder = 0
        Text = 'B'
      end
    end

    ''');
  R := Llama('delphi_designer', ['command', 'lint', 'path', Form], 240);
  // con su control: el StyleLookup SE JUZGO (DSGN-175, ningun estilo que el form ve lo define); una negativa o un lint que no
  // mirara los lookups tampoco traian el DSGN-178 (revisor de baterias de la 1.27)
  Check('T4b un form corriente con StyleLookup y sin StyleBook: se juzga, no sale DSGN-178',
    Es(R, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT) and not Es(R, SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT), Copy(R, 1, 400));
  // T6: edits con occurrence en un form: en que objeto cayo
  var DOS := Guarda('dos\UDos.dfm', '''
    object FormDos: TFormDos
      Left = 0
      Top = 0
      Caption = 'D'
      ClientHeight = 200
      ClientWidth = 300
      object Button1: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        TabOrder = 0
      end
      object Button2: TButton
        Left = 8
        Top = 40
        Width = 75
        Height = 25
        TabOrder = 1
      end
    end

    ''');
  R := Llama('delphi_edit', ['path', DOS, 'edits', Lista([Obj(['old', 'Width = 75', 'new', 'Width = 90', 'occurrence', 2])])],
    120);
  Check('T6 V148 el informe de una entrada dice en que objeto cayo', R.Contains('(in Button2)'), Copy(R, 1, 500));
end;

initialization
  Apunta('textos_124', 'textos 1.24', TTextos124);

end.
