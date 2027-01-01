unit Bat.ClaseEnCabecera138;

{ El nombre de la CLASE en la cabecera de uno de sus metodos (1.38, un Haiku sobre la r11, 24-dic-2026).

  Con el cursor en TCalc de "function TCalc.Doble", el motor contesta el metodo. delphi_references, preguntado ahi, decia
  que TCalc solo salia en esa linea y daba su declaracion por homonima; delphi_definition daba la del metodo; y un rename de
  la clase desde ahi se negaba (RENAME-017). Preguntado desde la declaracion iba bien: los candidatos ya tenian su regla.

    C1 definition (sin kind y con declaration) sobre la clase en la cabecera: la declaracion de la clase (ROJAS contra la 1.37.0)
    C2 references desde ahi: las mismas confirmadas que desde la declaracion, y ningun homonimo (ROJA igual)
    C3 el rename de la clase desde ahi: aplicable, y el proyecto compila despues (ROJA igual)
    C4 una generica (TGen<T>.Pon), una anidada (TFuera.TDentro.Q, sobre cada nivel) y un record (TReg.R); y dos clases
       del mismo nombre con distintos parametros de tipo (TPar y TPar<K, V>): cada cabecera, la suya (revisor de la 1.38:
       la de TPar<K, V> daba TPar; ROJA sin el arreglo)
    C5 controles: sobre el nombre del metodo, su cuerpo; sobre un parametro, el parametro
    C6 un nombre que el compilador lleva dentro (Integer): LSP-063 lo dice (el motor da "unit System;"); el de una unidad en
       un uses, no
    C7 las menciones: un comentario de una unidad del search path que ni nombra la del simbolo no cuenta (19 "doble clic" de
       una libreria eran menciones de TCalc.Doble); uno del proyecto, si

  De tests\python\test_clase_en_cabecera_138.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  FUENTE = '''
    unit UCore;
    interface
    type
      TCalc = class
      public
        function Doble(A: Integer): Integer; // el doble
        procedure Nada;
      end;
      TGen<T> = class
        procedure Pon(const A: T);
      end;
      TFuera = class
      type
        TDentro = class
          procedure Q;
        end;
      end;
      TReg = record
        function R: Integer;
      end;
      TPar = class
        procedure Haz;
      end;
      TPar<K, V> = class
        procedure Haz;
      end;
    implementation
    uses System.SysUtils;
    function TCalc.Doble(A: Integer): Integer;
    begin
      Result := A * 2;
    end;
    procedure TCalc.Nada;
    begin
      Doble(1);
    end;
    procedure TGen<T>.Pon(const A: T);
    begin
    end;
    procedure TFuera.TDentro.Q;
    begin
    end;
    function TReg.R: Integer;
    begin
      Result := 0;
    end;
    procedure TPar.Haz;
    begin
    end;
    procedure TPar<K, V>.Haz;
    begin
    end;
    end.

    ''';

type
  TClaseEnCabecera138 = class(TPrueba)
  strict private
    Core: string;
    Lineas_: TArray<string>;
    function Sitio(const Trozo: string; const Dentro: string): TArray<Integer>;
    procedure Definicion(out ASale1: TJson; out ASale2: string; const Pos: TArray<Integer>; const Kind: string = '');
    procedure Usos(out ASale1: TArray<string>; out ASale2: TJson; const Pos: TArray<Integer>);
  public
    procedure Mide; override;
  end;

{ (linea, columna) 0-based, uno dentro de "dentro", en la linea que contiene "trozo". }
function TClaseEnCabecera138.Sitio(const Trozo: string; const Dentro: string): TArray<Integer>;
begin
  var N := IndiceDe(Lineas_, function(const L: string): Boolean
begin
  Result := L.Contains(Trozo);
end);
  Result := [N, Lineas_[N].IndexOf(Dentro) + 1];
end;

procedure TClaseEnCabecera138.Definicion(out ASale1: TJson; out ASale2: string; const Pos: TArray<Integer>; const Kind: string = '');
begin
  var Args := Obj(['path', Core, 'line', Pos[0], 'character', Pos[1]]);
  if Kind <> '' then
    Anade(Args, ['kind', Kind]);
  var R := Llama('delphi_definition', Args, 300);
  ASale1 := TJson.De(R);
  ASale2 := R;
end;

procedure TClaseEnCabecera138.Usos(out ASale1: TArray<string>; out ASale2: TJson; const Pos: TArray<Integer>);
begin
  ASale2 := TJson.De(Llama('delphi_references', ['path', Core, 'line', Pos[0], 'character', Pos[1]], 300));
  ASale1 := Ordena(Cada(Aciertos(ASale2, 'confirmed'), function(const H: TJson): string
begin
  Result := Format('%s %.5d %.5d', [ExtractFileName(H['path'].Txt), H['line0'].Num, H['character0'].Num]);
end));
end;

procedure TClaseEnCabecera138.Mide;
var
  J: TJson;
  R: string;
begin
  var D := Jaula + '\p';
  Core := D + '\UCore.pas';
  var USA := D + '\UUsa.pas';
  Lineas_ := FUENTE.Split([#10]);
  Arranca([], 300);
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D]);
  var Dproj := D + '\P.dproj';
  EscribeDos(Core, FUENTE);
  EscribeDos(USA, '''
    unit UUsa;
    interface
    procedure Llama;
    implementation
    uses UCore;
    procedure Llama;
    var C: TCalc;
    begin
      C := TCalc.Create;
      C.Doble(3);
      C.Free;
    end;
    end.

    ''');
  var Comun := Jaula + '\comun';
  CreaCarpeta(Comun);
  EscribeDos(Comun + '\UBoton.pas', '''
    unit UBoton;
    interface
    // doble clic
    // y otro doble clic
    implementation
    end.

    ''');
  for var U in [Core, USA] do
    Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', U]);
  Llama('delphi_config', ['command', 'add-searchpath', 'project', Dproj, 'path', Comun]);
  Llama('delphi_hover', ['path', USA, 'line', 8, 'character', 8], 300);
  var Cabecera := Sitio('function TCalc.Doble', 'TCalc');
  var Decl := Sitio('TCalc = class', 'TCalc');
  for var Kind in ['', 'declaration'] do
  begin
    Definicion(J, R, Cabecera, Kind);
    Check(Format('C1 definition %s sobre la clase en la cabecera: su declaracion', [IfThen(Kind = '', 'sin kind', Kind)]),
      (J['line0'].Num = Decl[0]) and (J['name'].Txt = 'TCalc'), Copy(R, 1, 300));
  end;
  var CDecl: TArray<string>;
  var JDecl: TJson;
  Usos(CDecl, JDecl, Decl);
  var CCab: TArray<string>;
  var JCab: TJson;
  Usos(CCab, JCab, Cabecera);
  Check('C2 references de la clase desde la cabecera: las mismas que desde su declaracion, 5, y ningun homonimo',
    Iguales(CCab, CDecl) and (Length(CCab) = 5) and (JCab['rejectedHomonyms'].Num = 0),
    Dice([Junta(CCab), Junta(CDecl), JCab['rejectedHomonyms'].Txt]));
  var Filas1: TArray<TArray<string>> := [
    ['una generica', 'procedure TGen<T>.Pon', 'TGen', 'TGen<T> = class'],
    ['una anidada', 'procedure TFuera.TDentro.Q', 'TDentro', 'TDentro = class'],
    ['la de fuera de una anidada', 'procedure TFuera.TDentro.Q', 'TFuera', 'TFuera = class'],
    ['un record', 'function TReg.R', 'TReg', 'TReg = record'],
    ['la de dos parametros de tipo, con otra del mismo nombre sin ellos', 'procedure TPar<K, V>.Haz', 'TPar',
      'TPar<K, V> = class'],
    ['...y la que no los lleva', 'procedure TPar.Haz', 'TPar', 'TPar = class']];
  for var Fila in Filas1 do
  begin
    var Caso := Fila[0];
    var Trozo := Fila[1];
    var Dentro := Fila[2];
    var Declara := Fila[3];
    Definicion(J, R, Sitio(Trozo, Dentro));
    Check(Format('C4 %s: la declaracion de %s', [Caso, Dentro]), (J['line0'].Num = Sitio(Declara, Dentro)[0]) and
      (J['name'].Txt = Dentro), Copy(R, 1, 300));
  end;
  var N := Sitio('function TCalc.Doble', 'TCalc')[0];
  Definicion(J, R, Sitio('function TCalc.Doble', 'Doble'));
  Check('C5 control: sobre el nombre del metodo, su cuerpo', (J['line0'].Num = N) and (J['name'].Txt = 'Doble'),
    Copy(R, 1, 300));
  Definicion(J, R, [N, Lineas_[N].IndexOf('(A:') + 1]);
  Check('C5 control: sobre un parametro, el parametro', (J['line0'].Num = N) and (J['name'].Txt = 'A'), Copy(R, 1, 300));
  Definicion(J, R, [N, Lineas_[N].IndexOf('Integer') + 1]);
  Check('C6 Integer: LSP-063, lo lleva el compilador dentro', Es(R, SN_DEF_DEL_COMPILADOR_FMT) and
    R.Replace('\"', '"').Contains('"Integer"'), Cola(R, 400));
  Definicion(J, R, Sitio('uses System.SysUtils', 'SysUtils'));
  Check('C6 control: una unidad de un uses, sin esa nota', not Fallo(R) and J['path'].Txt.EndsWith('System.SysUtils.pas') and
    not Es(R, SN_DEF_DEL_COMPILADOR_FMT), Cola(R, 400));
  var Nada: TArray<string>;
  Usos(Nada, J, Sitio('function Doble(A', 'Doble'));
  var Menciones := Cada(Aciertos(J, 'mentions'), function(const H: TJson): string
begin
  Result := ExtractFileName(H['path'].Txt) + ' ' + H['line0'].Txt;
end);
  Check('C7 las menciones: el comentario del proyecto si, los "doble clic" de una unidad que ni nombra UCore no',
    Iguales(Menciones, ['UCore.pas ' + IntToStr(Sitio('function Doble(A', 'Doble')[0])]), Dice([Junta(Menciones), J['mentionsCount'].Txt]));
  var Args := Obj(['path', Core, 'line', Cabecera[0], 'character', Cabecera[1], 'newname',
    'TCalculo', 'mode', 'apply']);
  J := TJson.De(Llama('delphi_rename_symbol', Args, 300));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj], 300));
  Check('C3 el rename de la clase desde la cabecera: aplicado en los cinco sitios, y compila', J['applied'].Si and
    (J['occurrences'].Num = 5) and B['success'].Si and not TextoUtf8(Core).Contains('TCalc.'),
    Dice([Copy(J.Txt, 1, 600), Copy(B.Txt, 1, 300)]));
  Check('C3 ...y la nota dice que el texto de changes es el de antes', J['note'].Trae('as it was BEFORE'),
    Copy(J['note'].Txt, 1, 200));
end;

initialization
  Apunta('clase_en_cabecera_138', 'la clase en la cabecera de un metodo 1.38', TClaseEnCabecera138);

end.
