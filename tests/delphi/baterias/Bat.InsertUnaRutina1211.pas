unit Bat.InsertUnaRutina1211;

{ delphi_edit INSERT con VARIAS rutinas en code (1.21.1, EDIT-129). Hermes, en la
  validacion de la 1.21.1, mando un insert=metodo con dos procedimientos: la
  herramienta declaro y cualifico el primero y escribio el segundo TAL CUAL - una
  rutina global sin declarar que no compila (E2003) -, diciendo "the tool did BOTH
  halves". Con insert=rutina-global y visible=true pasaba lo mismo: solo el primero
  iba al interface. Medido en produccion el 20-oct-2026. Las rutinas las cuenta EL
  lector de la casa (Lsp.PascalDecl): una anidada va dentro de la suya.

    I1 insert=metodo con dos rutinas: EDIT-129 con sus dos nombres, y nada escrito
    I2 insert=rutina-global visible=true con dos: EDIT-129, nada escrito
    I3 control: una rutina con una LOCAL anidada se inserta (es una)
    I4 control: un metodo solo, como siempre (las dos mitades)

  I1 e I2 son ROJAS contra 1.21.0 (pasar su exe como argumento).

  De tests\python\test_insert_una_rutina_1211.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  ORIGINAL = 'unit UDos;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TCuenta = class'#13#10'  private'#13#10'    ' +
      'FCounter: Integer;'#13#10'  public'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  DOS_METODOS = '''
    procedure CountUp;
    begin
      FCounter := FCounter + 1;
    end;

    procedure ResetCount;
    begin
      FCounter := 0;
    end;
    ''';
  DOS_GLOBALES = '''
    function Uno: Integer;
    begin
      Result := 1;
    end;

    function Dos: Integer;
    begin
      Result := 2;
    end;
    ''';

type
  TInsertUnaRutina1211 = class(TPrueba)
  strict private
    U: string;
    function ElTexto: string;
  public
    procedure Mide; override;
  end;

function TInsertUnaRutina1211.ElTexto: string;
begin
  Result := TextoUtf8(U);
end;

procedure TInsertUnaRutina1211.Mide;
begin
  U := Jaula + '\UDos.pas';
  Escribe(U, ORIGINAL);
  Arranca([], 120);
  var R := Llama('delphi_edit', ['path', U, 'insert', 'metodo', 'inclass', 'TCuenta', 'visibility', 'public', 'code',
    DOS_METODOS]);
  Check('I1 insert=metodo con dos rutinas: EDIT-129 con sus nombres', Es(R, SR_EDIT_INSERT_UNA_RUTINA_FMT) and
    R.Contains('CountUp') and R.Contains('ResetCount'), Copy(R, 1, 300));
  Check('I1b ...y nada escrito', Crudo(U) = AUtf8(ORIGINAL), Copy(ElTexto, 1, 300));
  R := Llama('delphi_edit', ['path', U, 'insert', 'rutina-global', 'visible', True, 'code', DOS_GLOBALES]);
  Check('I2 rutina-global visible=true con dos: EDIT-129', Es(R, SR_EDIT_INSERT_UNA_RUTINA_FMT), Copy(R, 1, 300));
  Check('I2b ...y nada escrito', Crudo(U) = AUtf8(ORIGINAL));
  R := Llama('delphi_edit', ['path', U, 'insert', 'rutina-global', 'code', '''
    function Suma3: Integer;

      function Uno: Integer;
      begin
        Result := 1;
      end;

    begin
      Result := Uno + 2;
    end;
    ''']);
  Check('I3 una rutina con una local anidada se inserta (es UNA)', not Fallo(R) and ElTexto.Contains('function Suma3') and
    ElTexto.Contains('function Uno'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U, 'insert', 'metodo', 'inclass', 'TCuenta', 'visibility', 'public', 'code', '''
    procedure CountUp;
    begin
      FCounter := FCounter + 1;
    end;
    ''']);
  Check('I4 un metodo solo, como siempre: declaracion e implementacion', not Fallo(R) and
    ElTexto.Contains('procedure CountUp;') and ElTexto.Contains('procedure TCuenta.CountUp;'), Copy(R, 1, 300));
end;

initialization
  Apunta('insert_una_rutina_1211', 'insert una rutina 1.21.1', TInsertUnaRutina1211);

end.
