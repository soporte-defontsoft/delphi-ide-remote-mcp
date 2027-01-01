unit Bat.Published134;

{ 1.34 (C2, medido al cerrar la 1.33 con clientes Haiku): delphi_edit insert=metodo visibility=published en una
  clase SIN su linea 'published' iba SIEMPRE a la seccion sin palabra de detras de la cabecera. En la clase raiz de
  un form, un frame o un modulo esa seccion es published (ahi pone el IDE los manejadores), pero en otra clase sin
  RTTI es PUBLIC: "published" acababa en public, y EDIT-144 lo decia despues. Ahora el juez es el form: si un
  designer de la unidad tiene esa clase de raiz, la seccion implicita, como el IDE; si no, la seccion 'published'
  se crea, como cualquier otra que falta (EDIT-143).

    P1 la clase raiz de un form VCL (su .dfm): la seccion implicita, detras de los campos, y EDIT-144 (control)
    P2 la raiz de un frame FMX (su .fmx): lo mismo (control)
    P3 una clase normal (class(TObject)) sin 'published': se crea su seccion (EDIT-143), sin EDIT-144. ROJO
       contra la 1.33.0: iba a la implicita, que ahi es public
    P4 una de componente (class(TComponent)) sin form: tambien se crea
    P5 el proyecto compila (dcc: un published en una clase sin RTTI se la pone)
    P6 OTRA clase (no la raiz) en la unidad de un form: se crea su seccion. El juez es la clase de la raiz, no
       "la unidad tiene form" (B2 del revisor de baterias de la 1.34: ninguna clase lo media)

  De tests\python\test_published_134.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  CLASES = '''
    unit UClases;

    interface

    uses
      System.Classes;

    type
      TPlana = class(TObject)
      private
        FX: Integer;
      public
        procedure Hola;
      end;

      TComp = class(TComponent)
      private
      public
      end;

    implementation

    procedure TPlana.Hola;
    begin
      FX := 1;
    end;

    end.

    ''';

type
  TPublished134 = class(TPrueba)
  strict private
    function Guarda(const Nombre: string; const ElTexto: string): string;
  public
    procedure Mide; override;
  end;

function TPublished134.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var P := Jaula + '\' + Nombre;
  Escribe(P, Crlf(ElTexto));
  Result := P;
end;

procedure TPublished134.Mide;
begin
  var Forma := Guarda('UForma.pas', '''
    unit UForma;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.StdCtrls;

    type
      TForma = class(TForm)
        Button1: TButton;
      private
      public
      end;

      TAyuda = class(TObject)
      private
      public
      end;

    var
      Forma: TForma;

    implementation

    {$R *.dfm}

    end.

    ''');
  Guarda('UForma.dfm', '''
    object Forma: TForma
      Left = 0
      Top = 0
      Caption = 'Forma'
      ClientHeight = 200
      ClientWidth = 300
      object Button1: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = 'Button1'
        TabOrder = 0
      end
    end

    ''');
  var Marco := Guarda('UMarco.pas', '''
    unit UMarco;

    interface

    uses
      System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls;

    type
      TMarco = class(TFrame)
        Boton: TButton;
      private
      public
      end;

    implementation

    {$R *.fmx}

    end.

    ''');
  Guarda('UMarco.fmx', '''
    object Marco: TMarco
      Size.Width = 320.000000000000000000
      Size.Height = 240.000000000000000000
      Size.PlatformDefault = False
      object Boton: TButton
        TabOrder = 0
      end
    end

    ''');
  Arranca([], 300);
  var R := Llama('delphi_edit', ['path', Forma, 'insert', 'metodo', 'inclass', 'TForma', 'visibility', 'published', 'code',
    'procedure Button1Click(Sender: TObject);'#10'begin'#10'end;']);
  var Src := TalCual(Forma);
  Check('P1 la raiz de un form (.dfm): la seccion implicita, detras de los campos, y EDIT-144',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and Es(R, SN_EDIT_SECCION_IMPLICITA) and
    Src.Contains('Button1: TButton;'#13#10'    procedure Button1Click(Sender: TObject);'#13#10'  private'),
    Dice([Copy(R, 1, 400), Copy(Src, 1, 400)]));
  R := Llama('delphi_edit', ['path', Forma, 'insert', 'metodo', 'inclass', 'TAyuda', 'visibility', 'published', 'code',
    'procedure Ayuda;'#10'begin'#10'end;']);
  Src := TalCual(Forma);
  Check('P6 otra clase (no la raiz) en la unidad de un form: se crea su seccion (EDIT-143), sin la implicita',
    Es(R, SN_EDIT_SECCION_CREADA_FMT) and not Es(R, SN_EDIT_SECCION_IMPLICITA) and
    Src.Contains('  TAyuda = class(TObject)'#13#10'  private'#13#10'  public'#13#10'  published'#13#10'    procedure ' +
        'Ayuda;'#13#10'  end;'), Dice([Copy(R, 1, 500), Copy(Src, 1, 700)]));
  R := Llama('delphi_edit', ['path', Marco, 'insert', 'metodo', 'inclass', 'TMarco', 'visibility', 'published', 'code',
    'procedure BotonClick(Sender: TObject);'#10'begin'#10'end;']);
  Src := TalCual(Marco);
  Check('P2 la raiz de un frame (.fmx): lo mismo', Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    Es(R, SN_EDIT_SECCION_IMPLICITA) and Src.Contains('Boton: TButton;'#13#10'    procedure BotonClick(Sender: ' +
        'TObject);'#13#10'  private'), Dice([Copy(R, 1, 400), Copy(Src, 1, 400)]));
  // una clase que no es de ningun form, en un proyecto que se compila
  var PRJ := Jaula + '\Pub';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Pub', 'dir', PRJ]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UClases', 'project', PRJ + '\Pub.dpr', 'content',
    CLASES.Replace(#10, #13#10)]);
  Exige(not Fallo(R), R);
  var UCL := PRJ + '\UClases.pas';
  R := Llama('delphi_edit', ['path', UCL, 'insert', 'metodo', 'inclass', 'TPlana', 'visibility', 'published', 'code', '''
    procedure Publicado;
    begin
      FX := 2;
    end;
    ''']);
  Src := TalCual(UCL);
  Check('P3 una clase normal sin published: se crea su seccion (EDIT-143) y no va a la implicita (era public)',
    Es(R, SN_EDIT_SECCION_CREADA_FMT) and not Es(R, SN_EDIT_SECCION_IMPLICITA) and
    Src.Contains('  public'#13#10'    procedure Hola;'#13#10'  published'#13#10'    procedure Publicado;'#13#10'  end;'),
    Dice([Copy(R, 1, 500), Copy(Src, 1, 500)]));
  R := Llama('delphi_edit', ['path', UCL, 'insert', 'metodo', 'inclass', 'TComp', 'visibility', 'published', 'code',
    'procedure Otro;'#10'begin'#10'end;']);
  Src := TalCual(UCL);
  Check('P4 una de componente sin form: tambien se crea', Es(R, SN_EDIT_SECCION_CREADA_FMT) and
    not Es(R, SN_EDIT_SECCION_IMPLICITA) and Src.Contains('  TComp = class(TComponent)'#13#10'  private'#13#10'  ' +
        'public'#13#10'  published'#13#10'    procedure Otro;'#13#10'  end;'), Dice([Copy(R, 1, 500), Copy(Src, 1, 600)]));
  R := Llama('delphi_build', ['project', PRJ + '\Pub.dproj', 'platform', 'Win64']);
  Check('P5 el proyecto compila', TJson.De(R)['success'].Si, Copy(R, 1, 600));
end;

initialization
  Apunta('published_134', 'published en una clase sin su linea: el form decide (C2 de la 1.34)', TPublished134);

end.
