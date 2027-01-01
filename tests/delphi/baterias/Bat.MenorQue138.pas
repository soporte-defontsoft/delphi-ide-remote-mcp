unit Bat.MenorQue138;

{ 1.38 (R1): un nombre escrito justo delante de un '<' o un '<=' tambien es una referencia.

  El motor contesta null por el (if Total < 10; medido el 22-dic-2026 en 13.1 y en 13.2, 10 de 10 sin parentesis), y
  contesta con '>': delphi_references lo dejaba "unverified" y delphi_rename_symbol se negaba (RENAME-018). El texto que
  se le da al motor al que se le pregunta lleva cada '<' de comparacion como '>' (Lsp.Pascal.ComparacionesAlReves): las
  mismas columnas. El del disco, y el que lee errores, no cambian.

    M1 references de un campo comparado con < y <= de seis formas: todas confirmadas, ninguna sin verificar (ROJO en la
       1.37: 6 sin verificar)
    M2 definition en uno de esos usos: el campo (ROJO: null, LSP-029)
    M3 (guarda, regla 7) los genericos se siguen resolviendo: un campo de un TList<Integer>, un metodo generico llamado
       con su tipo, y un tipo generico escrito TPar<K, V>=class sin blanco
    M4 diagnostics lee el texto de verdad: 0 errores en la unidad buena, y el error de una comparacion mal escrita, con su
       linea
    M6 donde el motor calcula un valor, el de verdad; y un operador < que no da un Boolean
    M5 el rename se aplica entero, el fichero conserva cada < y cada <= como estaban, el comentario se queda, y compila

  De tests\python\test_menor_que_138.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  UNIDAD = '''
    unit UM;
    interface
    uses System.Generics.Collections;
    type
      TPar<K, V>=class
        Una: K; Otra: V;
        function Dame<T>(A: T): T;
      end;
      TCaso = class
      private
        FNum: Integer;
        FLista: TList<Integer>;
        FMapa: TDictionary<string, TList<Integer>>;
      public
        function Prueba(ALim: Integer): Boolean;
      end;
      TCrit = record
        Valor: Integer;
      end;
      TCampo = record
        class operator LessThan(const A: TCampo; B: Integer): TCrit;
        class operator GreaterThan(const A: TCampo; B: Integer): TCrit;
      end;
    const
      TOPE = 10;
      CORTA = TOPE < 20;
    implementation
    function TPar<K, V>.Dame<T>(A: T): T;
    begin
      Result := A;
    end;
    class operator TCampo.LessThan(const A: TCampo; B: Integer): TCrit;
    begin
      Result.Valor := 1;
    end;
    class operator TCampo.GreaterThan(const A: TCampo; B: Integer): TCrit;
    begin
      Result.Valor := 2;
    end;
    function TCaso.Prueba(ALim: Integer): Boolean;
    var
      P: TPar<Integer, string>;
    begin
      var C: TCampo;
      var Uno := C < 5;
      if Uno.Valor = 3 then Exit(False);
      Result := FNum < TOPE;
      if FNum < TOPE then Inc(FNum);
      if FNum <= ALim then Inc(FNum);
      if FNum<=ALim then Inc(FNum);
      while Self.FNum < 10 do Inc(FNum);
      if (FNum < 5) and (ALim > 3) then Exit;
      if FNum < Length('a < b') then Exit; { FNum < 3 }
      FLista := TList<Integer>.Create;
      FMapa.Add('x', FLista);
      P := TPar<Integer, string>.Create;
      if P.Dame<Integer>(FNum) < ALim then Exit;
      if FLista.Count < FNum then Exit;
    end;
    end.

    ''';

type
  TMenorQue138 = class(TPrueba)
  strict private
    F: string;
    Lineas_: TArray<string>;
    function En(const ElTexto: string; const Nombre: string): TJSONObject;
    procedure Referencias(out ASale1: TArray<string>; out ASale2: string; const ElTexto: string; const Nombre: string);
  public
    procedure Mide; override;
  end;

function TMenorQue138.En(const ElTexto: string; const Nombre: string): TJSONObject;
begin
  var N := IndiceDe(Lineas_, function(const L: string): Boolean
begin
  Result := L.Contains(ElTexto);
end);
  Result := Obj(['path', F, 'line', N, 'character', Lineas_[N].IndexOf(Nombre) + 1]);
end;

procedure TMenorQue138.Referencias(out ASale1: TArray<string>; out ASale2: string; const ElTexto: string; const Nombre: string);
begin
  var R := Llama('delphi_references', En(ElTexto, Nombre), 300);
  var J := TJson.De(R);
  ASale1 := [IntToStr(Length(Aciertos(J, 'confirmed'))), IntToStr(Length(Aciertos(J, 'unverified')))];
  ASale2 := R;
end;

procedure TMenorQue138.Mide;
begin
  var D := Jaula + '\P';
  Arranca([], 300);
  Lineas_ := UNIDAD.Split([#10]);
  F := D + '\UM.pas';
  var Dproj := D + '\PM.dproj';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PM', 'dir', D], 120);
  EscribeCrudo(F, AUtf8(UNIDAD.Replace(#10, #13#10)));
  Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', 'UM.pas'], 60);
  var C: TArray<string>;
  var R: string;
  Referencias(C, R, 'FNum: Integer', 'FNum');
  Check('M1 references de un campo comparado con < y <=: los 14 usos confirmados y ninguno sin verificar (ROJO en la ' +
      '1.37: 8 y 6)', Iguales(C, [IntToStr(14), IntToStr(0)]), Dice([Junta(C), Copy(R, 1, 600)]));
  // (en una constante el motor CALCULA el valor y hover lo ensena: alli el texto va tal cual, y el nombre de delante de un <
  // sigue sin respuesta, como antes; revisor de la 1.38: hover decia False de una que es True)
  Referencias(C, R, 'TOPE = 10', 'TOPE');
  Check('M1 ...una constante comparada en otra constante sigue sin verificar, y se dice',
    Iguales(C, [IntToStr(3), IntToStr(1)]) and Es(R, SN_REFS_SIN_RESOLVER_FMT), Dice([Junta(C), Copy(R, 1, 500)]));
  R := Llama('delphi_hover', En('CORTA = TOPE', 'CORTA'), 120);
  Check('M6 hover de una constante con <: su valor de verdad', R.Contains('True') and not R.Contains('False'), Copy(R, 1, 300));
  R := Llama('delphi_references', En('    Valor: Integer;', 'Valor'), 200);
  var J := TJson.De(R);
  Check('M6 un operador que no da un Boolean (LessThan y GreaterThan, un criterio): lo que sigue se resuelve',
    (Length(Aciertos(J, 'confirmed')) = 4) and
    J['unverified'].Vacia, Copy(R, 1, 600));
  R := Llama('delphi_definition', En('  if FNum < TOPE', 'FNum'), 120);
  Check('M2 definition delante de un <: la declaracion del campo (ROJO: null)',
    TJson.De(R)['line'].Num = IndexStr('    FNum: Integer;', Lineas_) + 1, Copy(R, 1, 400));
  var LosElTexto1: TArray<string> := ['FLista: T', 'function Dame', 'FMapa: T'];
  var LosNombre1: TArray<string> := ['FLista', 'Dame', 'FMapa'];
  var LosN1: TArray<Integer> := [4, 3, 2];
  for var N1 := 0 to 2 do
  begin
    var ElTexto := LosElTexto1[N1];
    var Nombre := LosNombre1[N1];
    var N := LosN1[N1];
    Referencias(C, R, ElTexto, Nombre);
    Check(Format('M3 (guarda) %s, entre genericos: %d usos, como antes', [Nombre, N]), Iguales(C, [IntToStr(N), IntToStr(0)]),
      Dice([Junta(C), Copy(R, 1, 500)]));
  end;
  R := Llama('delphi_diagnostics', ['path', F], 200);
  Check('M4 diagnostics de la unidad buena: 0 errores', TJson.De(R)['errors'].Num = 0, Copy(R, 1, 400));
  var Mala := D + '\UMala.pas';
  EscribeCrudo(Mala, 'unit UMala;'#13#10'interface'#13#10'function F(A: Integer): ' +
      'Boolean;'#13#10'implementation'#13#10'function F(A: Integer): Boolean;'#13#10'begin'#13#10'  Result := A < ' +
      ';'#13#10'end;'#13#10'end.'#13#10);
  R := Llama('delphi_diagnostics', ['path', Mala], 200);
  J := TJson.De(R);
  Check('M4 ...y el error de una comparacion sin su lado derecho, en su linea', (J['errors'].Num >= 1) and
    Alguno(J['diagnostics'].Lista, function(const X: TJson): Boolean
begin
  Result := (X['line'].Num = 7);
end), Copy(R, 1, 500));
  Borra(Mala);
  var Inicio := IfThen((Copy(Crudo(F), 1, 3) = 'ï»¿'), 'ï»¿', '');
  var Suyo := En('FNum: Integer', 'FNum');
  Anade(Suyo, ['newname', 'FCuenta', 'mode', 'apply']);
  R := Llama('delphi_rename_symbol', Suyo, 300);
  J := TJson.De(R);
  var T := TalCual(F).Replace(#13#10, #10);
  var Esperado := UNIDAD.Replace('{ FNum < 3 }', '{ @ < 3 }').Replace('FNum', 'FCuenta').Replace('{ @ < 3 }', '{ FNum < 3 }');
  Check('M5 el rename se aplica, y el fichero es el de antes con el nombre nuevo: ni un < ni un <= cambiado, y el ' +
      'comentario con el viejo (ROJO: RENAME-018)', J['applied'].Si and
    (Crudo(F) = Inicio + AUtf8(Esperado.Replace(#10, #13#10))), Dice([Copy(R, 1, 500), Cola(T, 700)]));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 300);
  Check('M5 ...y compila', TJson.De(R)['success'].Si, Copy(R, 1, 400));
end;

initialization
  Apunta('menor_que_138', '1.38: un nombre delante de < o <= tambien se resuelve', TMenorQue138);

end.
