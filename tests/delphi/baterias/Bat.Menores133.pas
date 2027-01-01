unit Bat.Menores133;

{ 1.33: los menores de texto del test completo de Hermes con qwen3.8-flash-next-unsloth-ud-q4_k_xl
  (11-dic-2026), medidos uno a uno: cada uno callaba lo que el agente necesitaba para seguir.

    M1 la regla 5 de las de la casa dice que accents= cuenta el fichero ENTERO, no las lineas mostradas
       (el modelo lo tuvo que deducir); control: una lectura de dos lineas sin acentos de un fichero que
       los tiene mas abajo dice su accents= de todo el fichero
    M2 insert=metodo visibility=published en un form sin linea 'published': va a la seccion sin palabra,
       detras de los campos, y EDIT-144 dice adonde fue y que es esa seccion (un cliente Haiku no vio la
       palabra y dudo); control: en una clase que SI tiene su linea 'published' va debajo de ella, sin nota
  Los otros dos menores viven junto a lo suyo: VAULT-013 (un glob casa el nombre ENTERO) en test_vault,
  y DSGN-086 de un manejador con SOLO un comentario en test_designer_edit (V6).

  ROJAS contra la 1.32.0 / el build de antes de este arreglo: M1 y M2 (no sus controles).

  De tests\python\test_menores_133.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TMenores133 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TMenores133.Mide;
begin
  var ACE := Jaula + '\acentos_abajo.txt';
  // dos lineas sin acentos y, mas abajo, una con dos letras de dos bytes cada una en UTF-8: 4 bytes altos
  EscribeCrudo(ACE, AUtf8('uno'#13#10'dos'#13#10'tres'#13#10'camión y ñu'#13#10));
  var FRM := Jaula + '\UForm133.pas';
  Escribe(FRM, Crlf('''
    unit UForm133;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.StdCtrls;

    type
      TF133 = class(TForm)
        Button1: TButton;
      private
      public
      end;

      TG133 = class(TForm)
      published
        Button2: TButton;
      end;

    implementation

    end.

    '''));
  // TF133 es un form: su .dfm. Desde la 1.34 (C2) la seccion implicita es la published solo en la clase raiz de un designer de
  // la unidad; sin el, una clase sin su linea 'published' la recibe creada (test_published_134)
  Escribe(Jaula + '\UForm133.dfm', Crlf('''
    object F133: TF133
      Left = 0
      Top = 0
      Caption = 'F133'
      object Button1: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = 'Button1'
        TabOrder = 0
      end
    end

    '''));
  Arranca([], 120);
  var R := Llama('delphi_help', ['command', 'conventions']);
  Check('M1 la regla 5 dice que accents= es del fichero ENTERO, no de las lineas mostradas',
    R.Contains('BYTES above 127 of the WHOLE file (not only the lines shown)'), Copy(R, 1, 200));
  R := Llama('delphi_read', ['path', ACE, 'startline', 1, 'endline', 2]);
  Check('M1 control: leer las lineas 1-2 (sin acentos) dice accents=4, los del fichero entero', R.Contains('accents=4') and
    R.Contains('Lines 1-2 of 4'), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', FRM, 'insert', 'metodo', 'inclass', 'TF133', 'visibility', 'published', 'code',
    'procedure Button1Click(Sender: TObject);'#10'begin'#10'end;']);
  var Src := TalCual(FRM);
  Check('M2 published sin su linea: detras de los campos, y EDIT-144 dice adonde fue',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and Es(R, SN_EDIT_SECCION_IMPLICITA) and
    Src.Contains('Button1: TButton;'#13#10'    procedure Button1Click(Sender: TObject);'#13#10'  private'),
    Dice([Copy(R, 1, 400), Copy(Src, 1, 400)]));
  R := Llama('delphi_edit', ['path', FRM, 'insert', 'metodo', 'inclass', 'TG133', 'visibility', 'published', 'code',
    'procedure Button2Click(Sender: TObject);'#10'begin'#10'end;']);
  Src := TalCual(FRM);
  Check('M2 control: con su linea published va debajo de ella, sin EDIT-144',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and not Es(R, SN_EDIT_SECCION_IMPLICITA) and
    Src.Contains('  published'#13#10'    Button2: TButton;'#13#10'    procedure Button2Click(Sender: TObject);'#13#10'  end;'),
    Dice([Copy(R, 1, 400), Copy(Src, 1, 600)]));
end;

initialization
  Apunta('menores_133', 'los menores del test completo 1.33', TMenores133);

end.
