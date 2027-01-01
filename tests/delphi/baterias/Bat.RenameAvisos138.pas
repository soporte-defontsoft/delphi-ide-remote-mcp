unit Bat.RenameAvisos138;

{ 1.38: dos cosas que un rename cambia sin que nadie lo vea, y que ahora se dicen antes y despues de escribir.

  V5-1 (revisores de la 1.38): un metodo pasa a llamarse como un miembro al que ya llama alguien por una interfaz o sobre una
  instancia de una clase generica. La llamada va al renombrado, compila y hace otra cosa, y el indice del compilador no da
  destino a esas llamadas. F5 (Fable, 25-dic-2026): una rutina que una DLL exporta sin name cambia el nombre que exporta.

    G1 TLista<T> = class(TList<T>), Vaciar -> Clear, y otra unidad hace L.Clear: RENAME-049 con su fichero y su linea, en el
       preview y en el apply; no niega (ROJO sin el arreglo: ni una palabra del sitio)
    G2 ...y no nombra una llamada a un Clear de una clase que no es generica (el compilador si dice a donde va)
    G3 (guarda) el mismo metodo a un nombre que nadie usa: sin RENAME-049
    G4 una rutina de la unidad, no de un tipo, a un nombre que se usa tras un punto: sin RENAME-049
    G5 sin punto, en el metodo de una clase que hereda de TLista<Integer>: su linea; la cabecera de otra que se llama igual y una
       variable o una constante en linea, no (revisor de la 1.38)
    I1 por una interfaz (I.Dame): RENAME-049 con su sitio (ROJO sin el arreglo)
    X1 una rutina en un exports sin name: RENAME-050, y el rename se aplica (ROJO sin el arreglo)
    X2 (guarda) con name (sus parametros, separados por ;), una que no se exporta y un metodo que se llama como la
       exportada: sin RENAME-050

  De tests\python\test_rename_avisos_138.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRenameAvisos138 = class(TPrueba)
  strict private
    Uso: TArray<string>;
    function Uni(const Nombre: string; const Interfaz: string; const Cuerpo: string): string;
    function Proyecto(const Nombre: string; const Kind: string; const Principal: string; const Unidades: TArray<string>): string;
    procedure Rename(out ASale1: string; out ASale2: TJson; out ASale3: string; const D: string; const Unidad: string; const Aguja: string; const Viejo: string; const Nuevo: string; const Modo: string = 'preview');
    function Linea(const T: string): Integer;
  public
    procedure Mide; override;
  end;

function TRenameAvisos138.Uni(const Nombre: string; const Interfaz: string; const Cuerpo: string): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'%s'#10#10'implementation'#10#10'%s'#10#10'end.'#10,
    [Nombre, Interfaz, Cuerpo]);
end;

{ Un proyecto en su carpeta, nacido por las tools, con ese fuente principal y esas unidades. }
function TRenameAvisos138.Proyecto(const Nombre: string; const Kind: string; const Principal: string; const Unidades: TArray<string>): string;
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', D]);
  Check(Format('fixture: %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  for var Cual := 0 to Length(Unidades) div 2 - 1 do
  begin
    R := Llama('delphi_create', ['kind', 'unit', 'name', Unidades[2 * Cual], 'project', D + '\' + Nombre + '.dproj', 'content',
      Unidades[2 * Cual + 1]]);
    Check(Format('fixture: %s de %s', [Unidades[2 * Cual], Nombre]), not Fallo(R), Copy(R, 1, 200));
  end;
  Escribe(D + '\' + Nombre + '.dpr', Crlf(Principal));
  Result := D;
end;

procedure TRenameAvisos138.Rename(out ASale1: string; out ASale2: TJson; out ASale3: string; const D: string; const Unidad: string; const Aguja: string; const Viejo: string; const Nuevo: string; const Modo: string = 'preview');
begin
  var P := D + '\' + Unidad;
  var Ls := TextoUtf8(P).Split([#10]);
  var I := IndiceDe(Ls, function(const L: string): Boolean
begin
  Result := L.Contains(Aguja);
end);
  var R := Llama('delphi_rename_symbol', ['path', P, 'line', I, 'character', Ls[I].IndexOf(Viejo), 'newname', Nuevo, 'mode',
    Modo], 300);
  var J := TJson.De(R);
  ASale1 := R;
  ASale2 := J;
  ASale3 := string.Join(' ', J['warnings'].Textos);
end;

function TRenameAvisos138.Linea(const T: string): Integer;
begin
  Result := IndiceDe(Uso, function(const L: string): Boolean
begin
  Result := L.Contains(T);
end) + 1;
end;

procedure TRenameAvisos138.Mide;
begin
  Arranca([], 300);
  var G := Proyecto('Gen', 'project-console', '''
    program Gen;
    {$APPTYPE CONSOLE}
    uses
      UGenL in 'UGenL.pas',
      UDesc in 'UDesc.pas',
      UUso in 'UUso.pas';
    begin
      Writeln(Cuenta);
    end.

    ''', ['UGenL', Uni('UGenL', '''
    uses System.Generics.Collections;

    type
      TLista<T> = class(TList<T>)
      public
        procedure Vaciar;
      end;

    function Suelta: Integer;
    ''', '''
    procedure TLista<T>.Vaciar;
    begin
      while Count > 0 do
        Delete(0);
      Add(Default(T));
    end;

    function Suelta: Integer;
    begin
      Result := 1;
    end;
    '''), 'UDesc', Uni('UDesc', '''
    uses UGenL;

    type
      TFijo = class(TLista<Integer>)
      public
        procedure Reinicia;
        function Otra: Integer;
        function Tercera: Integer;
      end;

      TGen2<T> = class
      public
        procedure Clear;
      end;
    ''', '''
    procedure TFijo.Reinicia;
    begin
      Clear;
    end;

    function TFijo.Otra: Integer;
    begin
      var Clear := 3;
      Result := Clear;
    end;

    function TFijo.Tercera: Integer;
    begin
      const Clear = 4;
      begin
        var A, B: Integer;
        A := Clear;
        Result := A;
      end;
    end;

    procedure TGen2<T>.Clear;
    begin
    end;
    '''), 'UUso', Uni('UUso', 'function Cuenta: Integer;', '''
    uses System.Classes, UGenL;

    function Cuenta: Integer;
    var
      L: TLista<Integer>;
      S: TStringList;
    begin
      S := TStringList.Create;
      S.Clear;
      L := TLista<Integer>.Create;
      L.Add(1);
      L.Clear;
      Result := L.Count + S.Count + Suelta;
    end;
    ''')]);
  Uso := TextoUtf8(G + '\UUso.pas').Split([#10]);
  var R: string;
  var J: TJson;
  var W: string;
  Rename(R, J, W, G, 'UGenL.pas', 'procedure Vaciar;', 'Vaciar', 'Clear');
  Check('G1 preview: RENAME-049 con el sitio de L.Clear, y sigue siendo aplicable (ROJO sin el arreglo)',
    Es(W, SN_RENAME_NADIE_SABE_FMT) and W.Contains(Format('UUso.pas:%d', [Linea('L.Clear')])) and J['applicable'].Si,
    Cola(R, 1500));
  Check('G2 ...y solo ese: S.Clear, de una clase que no es generica, no', (Veces('UUso.pas:', W) = 1) and
    not W.Contains(Format('UUso.pas:%d', [Linea('S.Clear')])), W);
  var Ds := TextoUtf8(G + '\UDesc.pas').Split([#10]);
  var Suya := IndicesDe(Ds, function(const L: string): Boolean
    begin
      Result := L = '  Clear;';
    end);
  Check('G5 sin punto, en los metodos de una clase que hereda de la generica: su linea, y solo esa (ni una cabecera de ' +
      'otra que se llama igual, ni algo declarado en linea; ROJO en 7c8eadcc: nada)', (Length(Suya) = 1) and
    Iguales(Todas(W, 'UDesc\.pas:(\d+)'), [IntToStr(Suya[0] + 1)]), Dice([Length(Suya), W]));
  Rename(R, J, W, G, 'UGenL.pas', 'procedure Vaciar;', 'Vaciar', 'Limpiar');
  Check('G3 (guarda) a un nombre que nadie usa: aplicable y sin RENAME-049', J['applicable'].Si and
    not Es(W, SN_RENAME_NADIE_SABE_FMT), Cola(R, 1200));
  Rename(R, J, W, G, 'UGenL.pas', 'function Suelta: Integer;', 'Suelta', 'Count');
  Check('G4 una rutina de la unidad, a un nombre que se usa tras un punto: sin RENAME-049',
    not Es(W, SN_RENAME_NADIE_SABE_FMT) and J.Algo, Cola(R, 1200));
  Rename(R, J, W, G, 'UGenL.pas', 'procedure Vaciar;', 'Vaciar', 'Clear', 'apply');
  Check('G1 apply: escrito, y el aviso tambien', not Fallo(R) and Es(W, SN_RENAME_NADIE_SABE_FMT) and
    TextoUtf8(G + '\UGenL.pas').Contains('procedure Clear;'), Cola(R, 1500));
  var I_2 := Proyecto('Intf', 'project-console', '''
    program Intf;
    {$APPTYPE CONSOLE}
    uses
      UI in 'UI.pas',
      UImpl in 'UImpl.pas',
      UUso in 'UUso.pas';
    begin
      Writeln(Cuenta);
    end.

    ''', ['UI', Uni('UI', '''
    type
      IFoo = interface
        ['{11111111-2222-3333-4444-555555555557}']
        function Dame: Integer;
      end;

      TBase = class(TInterfacedObject)
      public
        function Dame: Integer;
      end;
    ''', '''
    function TBase.Dame: Integer;
    begin
      Result := 1;
    end;
    '''), 'UImpl', Uni('UImpl', '''
    uses UI;

    type
      TImpl = class(TBase, IFoo)
      public
        function Otro: Integer;
      end;
    ''', '''
    function TImpl.Otro: Integer;
    begin
      Result := 2;
    end;
    '''), 'UUso', Uni('UUso', 'function Cuenta: Integer;', '''
    uses UI, UImpl;

    function Cuenta: Integer;
    var
      I: IFoo;
    begin
      I := TImpl.Create;
      Result := I.Dame;
    end;
    ''')]);
  Rename(R, J, W, I_2, 'UImpl.pas', 'function Otro: Integer;', 'Otro', 'Dame');
  Check('I1 por una interfaz: RENAME-049 con el sitio de I.Dame (ROJO sin el arreglo)', Es(W, SN_RENAME_NADIE_SABE_FMT) and
    W.Contains('UUso.pas:'), Cola(R, 1800));
  var D_2 := Proyecto('Dll', 'project-library', '''
    library Dll;
    uses
      UD in 'UD.pas';

    exports
      Suma,
      Resta(A: Integer; B: Integer) name 'LaResta';

    begin
    end.

    ''', ['UD', Uni('UD', '''
    function Suma(A, B: Integer): Integer;
    function Resta(A: Integer; B: Integer): Integer; overload;
    function Nada: Integer;

    type
      TCosa = class
      public
        function Suma: Integer;
      end;
    ''', '''
    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;

    function Resta(A: Integer; B: Integer): Integer;
    begin
      Result := A - B;
    end;

    function Nada: Integer;
    begin
      Result := 0;
    end;

    function TCosa.Suma: Integer;
    begin
      Result := 3;
    end;
    ''')]);
  var Filas1: TArray<TArray<string>> := [
    ['con name', 'function Resta(', 'Resta'],
    ['no exportada', 'function Nada:', 'Nada'],
    ['un metodo que se llama como la exportada', '    function Suma: Integer;', 'Suma']];
  for var Fila in Filas1 do
  begin
    var Que := Fila[0];
    var Aguja := Fila[1];
    var Viejo := Fila[2];
    Rename(R, J, W, D_2, 'UD.pas', Aguja, Viejo, Viejo + 'Dos');
    Check(Format('X2 (guarda) %s: dice lo que cambia, y sin RENAME-050', [Que]),
      (J['changesCount'].Num = Ord(Que.Contains('name')) + 2) and not Es(W, SN_RENAME_EXPORTADA_FMT), Cola(R, 900));
  end;
  R := Llama('delphi_build', ['project', D_2 + '\Dll.dproj']);
  Check('fixture: la DLL compila', not Fallo(R) and R.Contains('"success":true'), Copy(R, 1, 400));
  Rename(R, J, W, D_2, 'UD.pas', 'function Suma(', 'Suma', 'Total', 'apply');
  Check('X1 una rutina en un exports sin name: escrito, y RENAME-050 (ROJO sin el arreglo)', not Fallo(R) and
    Es(W, SN_RENAME_EXPORTADA_FMT) and W.Contains('Dll.dpr') and TextoUtf8(D_2 + '\Dll.dpr').Contains('Total,'), Cola(R, 1500));
end;

initialization
  Apunta('rename_avisos_138', 'rename avisos 1.38', TRenameAvisos138);

end.
