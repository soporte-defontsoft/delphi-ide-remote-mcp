unit Bat.BancoRename.Casos1;

{ Los casos c1 a c8 del banco del renombrado: cada proyecto, hecho para romper un rename, y detras lo que se renombra en el. De
  tests\python\banco_rename. Un caso: su clave, el fichero, un trozo de la linea, el nombre que esta ahi y el nuevo (y True si sus
  proyectos van en un grupo). }

interface

implementation

uses
  Bat.BancoRename.Proyectos;

{$TEXTBLOCK LF}

procedure C1;
begin
  // override de un virtual de la RTL
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses System.SysUtils, UHilo in 'UHilo.pas';
    begin
      with TMiHilo.Create(False) do Writeln(WaitFor);
    end.
    ''');
  F('App/UHilo.pas', '''
    unit UHilo;

    interface

    uses System.Classes;

    type
      TMiHilo = class(TThread)
      protected
        procedure Execute; override;
      end;

    implementation

    procedure TMiHilo.Execute;
    begin
      ReturnValue := 7;
    end;

    end.
    ''');
  Caso('c1/ovr_rtl', 'App/UHilo.pas', 'procedure Execute', 'Execute', 'Ejecuta');
  // implementa una interfaz de la RTL
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses System.Generics.Defaults, System.Generics.Collections, UComp in 'UComp.pas';
    begin
      var L := TList<Integer>.Create(TMiComp.Create as IComparer<Integer>);
      L.AddRange([1, 3, 2]); L.Sort;
      Writeln(L[0]);
    end.
    ''');
  F('App/UComp.pas', '''
    unit UComp;

    interface

    uses System.Generics.Defaults;

    type
      TMiComp = class(TInterfacedObject, IComparer<Integer>)
        function Compare(const Left, Right: Integer): Integer;
      end;

    implementation

    function TMiComp.Compare(const Left, Right: Integer): Integer;
    begin
      Result := Right - Left;
    end;

    end.
    ''');
  Caso('c1/itf_rtl', 'App/UComp.pas', 'function Compare', 'Compare', 'Compara');
  // clase que implementa una interfaz de una carpeta del search path (que no nombra su unidad)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UFoo, UImpl in 'UImpl.pas';
    begin
      var F: IFoo := TImpl.Create;
      F.Pinta;
    end.
    ''');
  F('App/UImpl.pas', '''
    unit UImpl;

    interface

    uses UFoo;

    type
      TImpl = class(TInterfacedObject, IFoo)
        procedure Pinta;
      end;

    implementation

    procedure TImpl.Pinta;
    begin
      Writeln(1);
    end;

    end.
    ''');
  F('Lib/UFoo.pas', '''
    unit UFoo;

    interface

    type
      IFoo = interface
        procedure Pinta;
      end;

    implementation


    end.
    ''');
  Busca(['..\Lib']);
  Caso('c1/itf_searchpath_clase', 'App/UImpl.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  // ... y renombrar el metodo de la interfaz, cuyo implementador esta en una base que no la nombra
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UFoo in 'UFoo.pas', UImpl;
    begin
      var F: IFoo := TImpl.Create;
      F.Pinta;
    end.
    ''');
  F('App/UFoo.pas', '''
    unit UFoo;

    interface

    type
      IFoo = interface
        procedure Pinta;
      end;

    implementation


    end.
    ''');
  F('Lib/UBase.pas', '''
    unit UBase;

    interface

    type
      TBase = class(TInterfacedObject)
        procedure Pinta;
      end;

    implementation

    procedure TBase.Pinta;
    begin
      Writeln(1);
    end;

    end.
    ''');
  F('Lib/UImpl.pas', '''
    unit UImpl;

    interface

    uses UFoo, UBase;

    type
      TImpl = class(TBase, IFoo)
      end;

    implementation


    end.
    ''');
  Busca(['..\Lib', '.']);
  Caso('c1/itf_searchpath_base', 'App/UFoo.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  // control: lo mismo todo en la carpeta del proyecto
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UFoo in 'UFoo.pas', UImpl in 'UImpl.pas';
    begin
      var F: IFoo := TImpl.Create;
      F.Pinta;
    end.
    ''');
  F('App/UImpl.pas', '''
    unit UImpl;

    interface

    uses UFoo;

    type
      TImpl = class(TInterfacedObject, IFoo)
        procedure Pinta;
      end;

    implementation

    procedure TImpl.Pinta;
    begin
      Writeln(1);
    end;

    end.
    ''');
  Igual(['App/UFoo.pas']);
  Caso('c1/itf_misma_carpeta', 'App/UImpl.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  // el uso renombrado lo captura otra unidad del uses que ya tiene ese nombre
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UB in 'UB.pas', UC in 'UC.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    function Suma(A, B: Integer): Integer;

    implementation

    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;

    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    function Total(A, B: Integer): Integer;

    implementation

    function Total(A, B: Integer): Integer;
    begin
      Result := A * B * 100;
    end;

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;

    interface

    function Dame: Integer;

    implementation

    uses UA, UB;

    function Dame: Integer;
    begin
      Result := Suma(2, 3);
    end;

    end.
    ''');
  Caso('c1/captura_uses', 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  // ...y una de la RTL
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UC in 'UC.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    function Redondea(const X: Double): Integer;

    implementation

    function Redondea(const X: Double): Integer;
    begin
      Result := Round(X) * 1000;
    end;

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;

    interface

    function Dame: Integer;

    implementation

    uses UA, System.Math;

    function Dame: Integer;
    begin
      Result := Redondea(2.2);
    end;

    end.
    ''');
  Caso('c1/captura_uses_rtl', 'App/UA.pas', 'function Redondea', 'Redondea', 'Ceil');
  // un miembro nuevo tapa en una hija de otra unidad una global que ella usa
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UBase in 'UBase.pas', UGlob in 'UGlob.pas', UHija in 'UHija.pas';
    begin
      Writeln(THija.Create.Cuenta);
    end.
    ''');
  F('App/UBase.pas', '''
    unit UBase;

    interface

    type
      TBase = class
        function Valor: Integer;
      end;

    implementation

    function TBase.Valor: Integer;
    begin
      Result := 1;
    end;

    end.
    ''');
  F('App/UGlob.pas', '''
    unit UGlob;

    interface

    function Total: Integer;

    implementation

    function Total: Integer;
    begin
      Result := 500;
    end;

    end.
    ''');
  F('App/UHija.pas', '''
    unit UHija;

    interface

    uses UBase, UGlob;

    type
      THija = class(TBase)
        function Cuenta: Integer;
      end;

    implementation

    function THija.Cuenta: Integer;
    begin
      Result := Total;
    end;

    end.
    ''');
  Caso('c1/miembro_tapa_global', 'App/UBase.pas', 'function Valor', 'Valor', 'Total');
  // ...una de la RTL: deja de compilar
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UBase in 'UBase.pas', UHija in 'UHija.pas';
    begin
      Writeln(THija.Create.Corta('abcdef'));
    end.
    ''');
  F('App/UBase.pas', '''
    unit UBase;

    interface

    type
      TBase = class
        procedure Duplica;
      end;

    implementation

    procedure TBase.Duplica;
    begin
    end;

    end.
    ''');
  F('App/UHija.pas', '''
    unit UHija;

    interface

    uses UBase;

    type
      THija = class(TBase)
        function Corta(const S: string): string;
      end;

    implementation

    function THija.Corta(const S: string): string;
    begin
      Result := Copy(S, 2, 3);
    end;

    end.
    ''');
  Caso('c1/miembro_tapa_copy', 'App/UBase.pas', 'procedure Duplica', 'Duplica', 'Copy');
  // la global renombrada la captura un miembro heredado que esta en otra unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UGlob in 'UGlob.pas', UBase in 'UBase.pas', UHija in 'UHija.pas';
    begin
      Writeln(THija.Create.Cuenta);
    end.
    ''');
  F('App/UBase.pas', '''
    unit UBase;

    interface

    type
      TBase = class
        function Total: Integer;
      end;

    implementation

    function TBase.Total: Integer;
    begin
      Result := 1;
    end;

    end.
    ''');
  F('App/UGlob.pas', '''
    unit UGlob;

    interface

    function Suma: Integer;

    implementation

    function Suma: Integer;
    begin
      Result := 500;
    end;

    end.
    ''');
  F('App/UHija.pas', '''
    unit UHija;

    interface

    uses UBase, UGlob;

    type
      THija = class(TBase)
        function Cuenta: Integer;
      end;

    implementation

    function THija.Cuenta: Integer;
    begin
      Result := Suma;
    end;

    end.
    ''');
  Caso('c1/heredado_captura', 'App/UGlob.pas', 'function Suma', 'Suma', 'Total');
  // un valor de enumerado que pasa a taparse con una constante de otra unidad que usa una tercera
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UK in 'UK.pas', UE in 'UE.pas', UC in 'UC.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UK.pas', '''
    unit UK;

    interface

    const
      Rojo = 5;

    implementation


    end.
    ''');
  F('App/UE.pas', '''
    unit UE;

    interface

    type
      TColores = (coVerde, coRojo);

    implementation


    end.
    ''');
  F('App/UC.pas', '''
    unit UC;

    interface

    function Dame: Integer;

    implementation

    uses UK, UE;

    function Dame: Integer;
    begin
      Result := Ord(Rojo);
    end;

    end.
    ''');
  Caso('c1/enum_tapa_const', 'App/UE.pas', 'coRojo', 'coRojo', 'Rojo');
  // importada de una DLL sin name
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UImp in 'UImp.pas';
    begin
      Writeln(GetCurrentProcessId > 0);
    end.
    ''');
  F('App/UImp.pas', '''
    unit UImp;

    interface

    function GetCurrentProcessId: Cardinal; stdcall;

    implementation

    function GetCurrentProcessId; external 'kernel32.dll';

    end.
    ''');
  Caso('c1/external', 'App/UImp.pas', 'function GetCurrentProcessId: Cardinal', 'GetCurrentProcessId', 'IdDelProceso');
end;

procedure C2;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses System.Rtti, UAtr in 'UAtr.pas', UUsa in 'UUsa.pas';
    begin
      var C := TRttiContext.Create;
      Writeln(Length(C.GetType(TCosa).GetAttributes));
    end.
    ''');
  F('App/UAtr.pas', '''
    unit UAtr;

    interface

    type
      TablaAttribute = class(TCustomAttribute)
      public
        constructor Create(const S: string);
      end;

    implementation

    constructor TablaAttribute.Create(const S: string);
    begin
      inherited Create;
    end;

    end.
    ''');
  F('App/UUsa.pas', '''
    unit UUsa;

    interface

    uses UAtr;

    type
      [Tabla('x')]
      TCosa = class
      end;

    implementation


    end.
    ''');
  Caso('c2/atrib_desde_clase', 'App/UAtr.pas', 'TablaAttribute = class', 'TablaAttribute', 'EntidadAttribute');
  Caso('c2/atrib_desde_uso', 'App/UUsa.pas', '[Tabla(''x'')', 'Tabla', 'Entidad');
  Proyecto;
  F('App/UUsa.pas', '''
    unit UUsa;

    interface

    uses UAtr;

    type
      [TablaAttribute('x')]
      TCosa = class
      end;

    implementation


    end.
    ''');
  Igual(['App/P.dpr', 'App/UAtr.pas']);
  Caso('c2/atrib_nombre_entero', 'App/UAtr.pas', 'TablaAttribute = class', 'TablaAttribute', 'EntidadAttribute');
  // TPair propio y TPair<K,V> de la RTL (MiembroSegunHover)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UPar in 'UPar.pas';
    begin
      Writeln(Suma);
    end.
    ''');
  F('App/UPar.pas', '''
    unit UPar;

    interface

    uses System.Generics.Collections;

    type
      TPair = record
        Key: Integer;
        Value: Integer;
      end;
    function Suma: Integer;

    implementation

    function Suma: Integer;
    var
      D: System.Generics.Collections.TDictionary<Integer, Integer>;
      P: System.Generics.Collections.TPair<Integer, Integer>;
      M: TPair;
    begin
      M.Key := 1;
      D := System.Generics.Collections.TDictionary<Integer, Integer>.Create;
      D.Add(2, 3);
      Result := M.Key;
      for P in D do
        Result := Result + P.Key;
      D.Free;
    end;

    end.
    ''');
  Caso('c2/generico_tpair', 'App/UPar.pas', 'Key: Integer;', 'Key', 'Clave');
  // TLista propia y TLista<T> de otra unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UGen in 'UGen.pas', ULis in 'ULis.pas';
    begin
      Writeln(Suma);
    end.
    ''');
  F('App/UGen.pas', '''
    unit UGen;

    interface

    type
      TLista<T> = class
        Item: T;
        procedure Pon(const V: T);
      end;

    implementation

    procedure TLista<T>.Pon(const V: T);
    begin
      Item := V;
    end;

    end.
    ''');
  F('App/ULis.pas', '''
    unit ULis;

    interface

    uses UGen;

    type
      TLista = class
        Item: Integer;
      end;
    function Suma: Integer;

    implementation

    function Suma: Integer;
    var
      G: TLista<Integer>;
      L: TLista;
    begin
      G := TLista<Integer>.Create;
      L := TLista.Create;
      L.Item := 1;
      G.Pon(5);
      Result := L.Item + G.Item;
    end;

    end.
    ''');
  Caso('c2/generico_lista_propia', 'App/ULis.pas', 'Item: Integer;', 'Item', 'Dato');
  Caso('c2/generico_lista_gen', 'App/UGen.pas', 'Item: T;', 'Item', 'Dato');
  // ...y con la generica en una carpeta de busqueda que no nombra la unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses ULis in 'ULis.pas';
    begin
      Writeln(Suma);
    end.
    ''');
  F('Lib/UGen.pas', '''
    unit UGen;

    interface

    type
      TLista<T> = class
        Item: T;
        procedure Pon(const V: T);
      end;

    implementation

    procedure TLista<T>.Pon(const V: T);
    begin
      Item := V;
    end;

    end.
    ''');
  Igual(['App/ULis.pas']);
  Busca(['..\Lib']);
  Caso('c2/generico_lista_propia_sp', 'App/ULis.pas', 'Item: Integer;', 'Item', 'Dato');
  // una local a Result
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UR in 'UR.pas';
    begin
      Writeln(F);
    end.
    ''');
  F('App/UR.pas', '''
    unit UR;

    interface

    function F: Integer;

    implementation

    function F: Integer;
    var
      Res: Integer;
    begin
      Res := 5;
      F := Res;
    end;

    end.
    ''');
  Caso('c2/local_a_result', 'App/UR.pas', 'Res: Integer', 'Res', 'Result');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UR in 'UR.pas';
    begin
      Writeln(F(3));
    end.
    ''');
  F('App/UR.pas', '''
    unit UR;

    interface

    function F(N: Integer): Integer;

    implementation

    function F(N: Integer): Integer;
    begin
      F := N;
    end;

    end.
    ''');
  Caso('c2/param_a_result', 'App/UR.pas', 'function F(N', 'N', 'Result');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UR in 'UR.pas';
    begin
      Writeln(TA.Create.F);
    end.
    ''');
  F('App/UR.pas', '''
    unit UR;

    interface

    type
      TA = class
        function F: Integer;
      end;

    implementation

    function TA.F: Integer;
    var
      Yo: Integer;
    begin
      Yo := 5;
      Result := Yo;
    end;

    end.
    ''');
  Caso('c2/local_a_self', 'App/UR.pas', 'Yo: Integer', 'Yo', 'Self');
  // el nombre de una unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UCalc in 'UCalc.pas', UUso in 'UUso.pas';
    begin
      Writeln(G);
    end.
    ''');
  F('App/UCalc.pas', '''
    unit UCalc;

    interface

    function Suma: Integer;

    implementation

    function Suma: Integer;
    begin
      Result := 4;
    end;

    end.
    ''');
  F('App/UUso.pas', '''
    unit UUso;

    interface

    function G: Integer;

    implementation

    uses UCalc;

    function G: Integer;
    begin
      Result := UCalc.Suma;
    end;

    end.
    ''');
  Caso('c2/unidad_desde_unit', 'App/UCalc.pas', 'unit UCalc', 'UCalc', 'UCuentas');
  Caso('c2/unidad_desde_uses', 'App/UUso.pas', 'uses UCalc', 'UCalc', 'UCuentas');
  Caso('c2/unidad_desde_cualif', 'App/UUso.pas', 'UCalc.Suma', 'UCalc', 'UCuentas');
  Caso('c2/nombre_programa', 'App/P.dpr', 'program P', 'P', 'Otro');
  // IFDEF que descuadra los begin y despues una global de implementation
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UD in 'UD.pas';
    begin
      Uno;
      Writeln(Dos);
    end.
    ''');
  F('App/UD.pas', '''
    unit UD;

    interface

    procedure Uno;
    function Dos: Integer;

    implementation

    procedure Uno;
    begin
    {$IFDEF WIN32}
      if ParamCount > 5 then begin
    {$ELSE}
      if ParamCount > 6 then begin
    {$ENDIF}
        Writeln(0);
      end;
    end;

    var
      Cuenta: Integer = 3;

    function Dos: Integer;
    begin
      Result := Cuenta;
    end;

    function Tres: Integer;
    begin
      Result := Cuenta;
    end;

    initialization
      Inc(Cuenta);

    end.
    ''');
  Caso('c2/ifdef_descuadra', 'App/UD.pas', 'Cuenta: Integer = 3', 'Cuenta', 'Total');
  // parametros con sobrecargas
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses US in 'US.pas';
    begin
      Writeln(TS.Create.Pon(1), TS.Create.Pon('a'));
    end.
    ''');
  F('App/US.pas', '''
    unit US;

    interface

    type
      TS = class
        function Pon(Nivel: Integer): Integer; overload;
        function Pon(Nivel: string): Integer; overload;
      end;

    implementation

    function TS.Pon(Nivel: Integer): Integer;
    begin
      Result := Nivel;
    end;

    function TS.Pon(Nivel: string): Integer;
    begin
      Result := Length(Nivel) * 10;
    end;

    end.
    ''');
  Caso('c2/param_sobrecarga1', 'App/US.pas', 'function Pon(Nivel: Integer)', 'Nivel', 'Grado');
  Caso('c2/param_sobrecarga2', 'App/US.pas', 'function TS.Pon(Nivel: string)', 'Nivel', 'Grado');
  Caso('c2/sobrecarga_una', 'App/US.pas', 'function Pon(Nivel: Integer)', 'Pon', 'Mete');
  // cabecera en varias lineas, partida distinto arriba y abajo
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UH in 'UH.pas';
    begin
      Writeln(TS.Create.Pon(1, 2, 3));
    end.
    ''');
  F('App/UH.pas', '''
    unit UH;

    interface

    type
      TS = class
        function Pon(A: Integer;
          B,
          Nivel: Integer): Integer;
      end;

    implementation

    function TS.Pon(A: Integer; B,
      Nivel: Integer): Integer;
    begin
      Result := A + B * 10 + Nivel * 100;
    end;

    end.
    ''');
  Caso('c2/cabecera_partida', 'App/UH.pas', '      Nivel: Integer', 'Nivel', 'Grado');
  Caso('c2/cabecera_partida_impl', 'App/UH.pas', 'function TS.Pon(A', 'B', 'Medio');
end;

procedure C3;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UR in 'UR.pas';
    begin
      Writeln(F(3));
    end.
    ''');
  F('App/UR.pas', '''
    unit UR;

    interface

    function F(N: Integer): Integer;

    implementation

    function F(N: Integer): Integer;
    begin
      F := N;
    end;

    end.
    ''');
  Caso('c3/param_a_result', 'App/UR.pas', 'function F(N', 'N', 'Result');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UH in 'UH.pas';
    begin
      Writeln(TS.Create.Pon(1, 2, 3));
    end.
    ''');
  F('App/UH.pas', '''
    unit UH;

    interface

    type
      TS = class
        function Pon(A: Integer;
          B,
          Nivel: Integer): Integer;
      end;

    implementation

    function TS.Pon(A: Integer; B,
      Nivel: Integer): Integer;
    begin
      Result := A + B * 10 + Nivel * 100;
    end;

    end.
    ''');
  Caso('c3/cabecera_partida_impl', 'App/UH.pas', 'function TS.Pon(A', 'B', 'Medio');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UUso;
    begin
      Writeln(G);
    end.
    ''');
  F('App/UCalc.pas', '''
    unit UCalc;

    interface

    function Suma: Integer;

    implementation

    function Suma: Integer;
    begin
      Result := 4;
    end;

    end.
    ''');
  F('App/UUso.pas', '''
    unit UUso;

    interface

    function G: Integer;

    implementation

    uses UCalc;

    function G: Integer;
    begin
      Result := UCalc.Suma;
    end;

    end.
    ''');
  Caso('c3/unidad_sin_in_uses', 'App/UUso.pas', 'uses UCalc', 'UCalc', 'UCuentas');
  Caso('c3/unidad_sin_in_cualif', 'App/UUso.pas', 'UCalc.Suma', 'UCalc', 'UCuentas');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    var P2: Integer;
    begin
      P.P2 := 3;
      Writeln(P.P2);
    end.
    ''');
  Caso('c3/nombre_programa', 'App/P.dpr', 'P.P2 := 3', 'P', 'Otro');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UFoo in 'UFoo.pas', UImpl;
    begin
      var F: IFoo := TImpl.Create;
      F.Pinta;
    end.
    ''');
  F('App/UFoo.pas', '''
    unit UFoo;

    interface

    type
      IFoo = interface
        procedure Pinta;
      end;

    implementation


    end.
    ''');
  F('Lib/UBase.pas', '''
    unit UBase;

    interface

    type
      TBase = class(TInterfacedObject)
        procedure Pinta;
      end;

    implementation

    procedure TBase.Pinta;
    begin
      Writeln(1);
    end;

    end.
    ''');
  F('Lib/UImpl.pas', '''
    unit UImpl;

    interface

    uses UFoo, UBase;

    type
      TImpl = class(TBase, IFoo)
      end;

    implementation


    end.
    ''');
  Busca(['..\Lib', '.']);
  Caso('c3/itf_base_desde_uso', 'App/P.dpr', 'F.Pinta', 'Pinta', 'Dibuja');
  // clase que implementa una interfaz de otro sitio y nadie la llama por la interfaz desde el .dpr
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UImpl in 'UImpl.pas', URegistro;
    begin
      Corre(TImpl.Create);
    end.
    ''');
  F('App/UImpl.pas', '''
    unit UImpl;

    interface

    uses UFoo;

    type
      TImpl = class(TInterfacedObject, IFoo)
        procedure Pinta;
      end;

    implementation

    procedure TImpl.Pinta;
    begin
      Writeln(1);
    end;

    end.
    ''');
  F('Lib/UFoo.pas', '''
    unit UFoo;

    interface

    type
      IFoo = interface
        procedure Pinta;
      end;

    implementation


    end.
    ''');
  F('Lib/URegistro.pas', '''
    unit URegistro;

    interface

    uses UFoo;

    procedure Corre(const F: IFoo);

    implementation

    procedure Corre(const F: IFoo);
    begin
      F.Pinta;
    end;

    end.
    ''');
  Busca(['..\Lib']);
  Caso('c3/itf_sp_nadie', 'App/UImpl.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  // interfaz implementada por una clase de OTRO proyecto, allroots
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UFoo in '..\Comun\UFoo.pas';
    begin
      var F: IFoo := nil;
      if F <> nil then F.Pinta;
      Writeln(1);
    end.
    ''');
  F('Dos/P2.dpr', '''
    program P2;
    {$APPTYPE CONSOLE}
    uses UFoo in '..\Comun\UFoo.pas', UImpl in 'UImpl.pas';
    begin
      var F: IFoo := TImpl.Create;
      F.Pinta;
    end.
    ''');
  F('Dos/UImpl.pas', '''
    unit UImpl;

    interface

    uses UFoo;

    type
      TImpl = class(TInterfacedObject, IFoo)
        procedure Pinta;
      end;

    implementation

    procedure TImpl.Pinta;
    begin
      Writeln(1);
    end;

    end.
    ''');
  F('Comun/UFoo.pas', '''
    unit UFoo;

    interface

    type
      IFoo = interface
        procedure Pinta;
      end;

    implementation


    end.
    ''');
  Programas(['App/P.dpr', 'Dos/P2.dpr']);
  Caso('c3/itf_allroots', 'App/P.dpr', 'F.Pinta', 'Pinta', 'Dibuja', True);
  // propiedad vuelta a publicar en una hija
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UB1 in 'UB1.pas', UH1;
    begin
      var H := THija.Create;
      H.Pon;
      Writeln(H.Valor);
    end.
    ''');
  F('App/UB1.pas', '''
    unit UB1;

    interface

    type
      TBase = class
      private
        FValor: Integer;
      protected
        property Valor: Integer read FValor write FValor;
      end;

    implementation


    end.
    ''');
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB1;

    type
      TMed = class(TBase)
      end;

    implementation


    end.
    ''');
  F('Lib/UH1.pas', '''
    unit UH1;

    interface

    uses UMed;

    type
      THija = class(TMed)
        procedure Pon;
      published
        property Valor;
      end;

    implementation

    procedure THija.Pon;
    begin
      Valor := 9;
    end;

    end.
    ''');
  Busca(['..\Lib', '.']);
  Caso('c3/prop_republicada', 'App/UB1.pas', 'property Valor', 'Valor', 'Importe');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UB1 in 'UB1.pas', UH1;
    begin
      var H := THija.Create;
      H.Pon;
      Writeln(H.Dame);
    end.
    ''');
  F('App/UB1.pas', '''
    unit UB1;

    interface

    type
      TBase = class
      private
        FValor: Integer;
      protected
        property Valor: Integer read FValor write FValor;
        procedure Cero;
      end;

    implementation

    procedure TBase.Cero;
    begin
      Valor := 0;
    end;

    end.
    ''');
  F('Lib/UH1.pas', '''
    unit UH1;

    interface

    uses UMed;

    type
      THija = class(TMed)
        procedure Pon;
        function Dame: Integer;
      published
        property Valor;
      end;

    implementation

    procedure THija.Pon;
    begin
      Valor := 9;
    end;
    function THija.Dame: Integer;
    begin
      Result := Valor;
    end;

    end.
    ''');
  Igual(['Lib/UMed.pas']);
  Busca(['..\Lib', '.']);
  Caso('c3/prop_republicada_sp', 'App/UB1.pas', 'property Valor', 'Valor', 'Importe');
  // for-in
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UE in 'UE.pas';
    begin
      for var X in TCol.Create do Write(X);
    end.
    ''');
  F('App/UE.pas', '''
    unit UE;

    interface

    type
      TEnu = class
        N: Integer;
        function MoveNext: Boolean;
        function Dame: Integer;
        property Current: Integer read Dame;
      end;
      TCol = class
        function GetEnumerator: TEnu;
      end;

    implementation

    function TEnu.MoveNext: Boolean;
    begin
      Inc(N);
      Result := N < 4;
    end;
    function TEnu.Dame: Integer;
    begin
      Result := N;
    end;
    function TCol.GetEnumerator: TEnu;
    begin
      Result := TEnu.Create;
    end;

    end.
    ''');
  Caso('c3/forin', 'App/UE.pas', 'property Current', 'Current', 'Actual');
  // DLL
  Proyecto;
  F('App/P.dpr', '''
    library P;
    uses UD in 'UD.pas';
    exports Suma;
    begin
    end.
    ''');
  F('App/UD.pas', '''
    unit UD;

    interface

    function Suma(A, B: Integer): Integer; stdcall;

    implementation

    function Suma(A, B: Integer): Integer; stdcall;
    begin
      Result := A + B;
    end;

    end.
    ''');
  Caso('c3/exports', 'App/UD.pas', 'function Suma', 'Suma', 'Total');
  // with
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UT in 'UT.pas', UW in 'UW.pas';
    begin
      Writeln(Prueba);
    end.
    ''');
  F('App/UT.pas', '''
    unit UT;

    interface

    type
      TCaja = record
        Total: Integer;
      end;
    var
      Caja: TCaja;

    implementation


    end.
    ''');
  F('App/UW.pas', '''
    unit UW;

    interface

    function Prueba: Integer;

    implementation

    uses UT;

    function Prueba: Integer;
    var
      Suma: Integer;
    begin
      Suma := 3;
      with Caja do
        Suma := Suma + 1;
      Result := Suma;
    end;

    end.
    ''');
  Caso('c3/with_captura', 'App/UW.pas', 'Suma: Integer', 'Suma', 'Total');
  // helper
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UT in 'UT.pas', UHe in 'UHe.pas', UW in 'UW.pas';
    begin
      Writeln(Prueba);
    end.
    ''');
  F('App/UT.pas', '''
    unit UT;

    interface

    type
      TCaja = class
        function Suma: Integer;
      end;

    implementation

    function TCaja.Suma: Integer;
    begin
      Result := 3;
    end;

    end.
    ''');
  F('App/UHe.pas', '''
    unit UHe;

    interface

    uses UT;

    type
      TCajaHelper = class helper for TCaja
        function Total: Integer;
      end;

    implementation

    function TCajaHelper.Total: Integer;
    begin
      Result := 700;
    end;

    end.
    ''');
  F('App/UW.pas', '''
    unit UW;

    interface

    function Prueba: Integer;

    implementation

    uses UT, UHe;

    function Prueba: Integer;
    begin
      Result := TCaja.Create.Suma;
    end;

    end.
    ''');
  Caso('c3/helper_tapa', 'App/UT.pas', 'function Suma', 'Suma', 'Total');
  // una hija declara el nombre nuevo como metodo virtual/override de otro
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UB in 'UB.pas', UH in 'UH.pas';
    begin
      Writeln(THija.Create.Total(2));
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    type
      TBase = class
        function Suma: Integer; virtual;
      end;

    implementation

    function TBase.Suma: Integer;
    begin
      Result := 3;
    end;

    end.
    ''');
  F('App/UH.pas', '''
    unit UH;

    interface

    uses UB;

    type
      TMed = class(TBase)
        function Total(A: Integer): Integer;
      end;
      THija = class(TMed)
      end;

    implementation

    function TMed.Total(A: Integer): Integer;
    begin
      Result := A;
    end;

    end.
    ''');
  Caso('c3/miembro_choca_hija', 'App/UB.pas', 'function Suma', 'Suma', 'Total');
  // .inc compartido
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U1 in 'U1.pas', U2 in 'U2.pas';
    begin
      Suma1;
      Suma2; Suma2;
      Writeln(Dame1, Dame2);
    end.
    ''');
  F('App/comun.inc', '''
    begin
      Inc(Cuenta);
    end;
    ''');
  F('App/U1.pas', '''
    unit U1;

    interface

    procedure Suma1;
    function Dame1: Integer;

    implementation

    var
      Cuenta: Integer;
    procedure Suma1;
    {$I comun.inc}
    function Dame1: Integer;
    begin
      Result := Cuenta;
    end;

    end.
    ''');
  F('App/U2.pas', '''
    unit U2;

    interface

    procedure Suma2;
    function Dame2: Integer;

    implementation

    var
      Cuenta: Integer;
    procedure Suma2;
    {$I comun.inc}
    function Dame2: Integer;
    begin
      Result := Cuenta;
    end;

    end.
    ''');
  Caso('c3/inc_compartido', 'App/U1.pas', 'Cuenta: Integer', 'Cuenta', 'Total');
  // IFDEF
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UI in 'UI.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UI.pas', '''
    unit UI;

    interface

    function Dame: Integer;

    implementation

    var
      Cuenta: Integer = 3;
    function Dame: Integer;
    begin
    {$IFDEF NUNCA}
      Result := Cuenta * 2;
    {$ELSE}
      Result := Cuenta;
    {$ENDIF}
    end;

    end.
    ''');
  Caso('c3/ifdef_mitad', 'App/UI.pas', 'Cuenta: Integer', 'Cuenta', 'Total');
  Proyecto;
  F('App/UI.pas', '''
    unit UI;

    interface

    function Dame: Integer;

    implementation

    type
      TCaja = record
    {$IFDEF NUNCA}
        Cuenta: Int64;
    {$ELSE}
        Cuenta: Integer;
    {$ENDIF}
      end;
    function Dame: Integer;
    var
      C: TCaja;
    begin
      C.Cuenta := 3;
      Result := C.Cuenta;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c3/ifdef_dos_decl', 'App/UI.pas', 'Cuenta: Integer', 'Cuenta', 'Total');
end;

procedure C4;
begin
  // manejadores
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    function Dame: string;

    implementation

    uses System.SysUtils;

    type
      EA = class(Exception);
    function Dame: string;
    begin
      Result := '';
      try
        raise EA.Create('uno');
      except
        on E: EArgumentException do Result := E.Message + 'x';
        on E: EA do
        begin
          try
            raise Exception.Create('dos');
          except
            on E: Exception do Result := Result + E.Message;
          end;
          Result := Result + E.Message;
        end;
        on E: Exception do Result := E.ClassName;
      end;
    end;

    end.
    ''');
  Caso('c4/on_e_segundo', 'App/U.pas', 'on E: EA do', 'E', 'Fallo');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    function Dame: string;

    implementation

    uses System.SysUtils;

    type
      EA = class(Exception);
    function Dame: string;
    begin
      Result := '';
      try
        raise EA.Create('uno');
      except
        on E: EA do
        begin
          try
            raise Exception.Create('dos');
          except
            on X: Exception do Result := Result + X.Message + E.Message;
          end;
          Result := Result + E.Message;
        end;
      end;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c4/on_e_unico', 'App/U.pas', 'on E: EA do', 'E', 'Fallo');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    type
      TA = class
        E: Integer;
        function Dame: Integer;
      end;
    function Dame: Integer;

    implementation

    uses System.SysUtils;

    function TA.Dame: Integer;
    begin
      E := 4;
      try
        raise Exception.Create('dos');
      except
        on E: Exception do Result := Length(E.Message);
      end;
      Result := Result + E;
    end;
    function Dame: Integer;
    begin
      Result := TA.Create.Dame;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c4/on_e_tapa_campo', 'App/U.pas', 'E: Integer;', 'E', 'Error1');
  // for var con el mismo nombre
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
      Result := 0;
      for var I := 1 to 3 do
        Inc(Result, I);
      for var I := 1 to 4 do
        Inc(Result, I * 10);
      for var X in [1, 2] do
        Inc(Result, X);
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c4/for_var_dos', 'App/U.pas', 'for var I := 1 to 4', 'I', 'Indice');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    function Dame: Integer;

    implementation

    var
      I: Integer = 100;
    function Dame: Integer;
    begin
      Result := 0;
      for var I := 1 to 3 do
        Inc(Result, I);
      Inc(Result, I);
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c4/for_var_uno', 'App/U.pas', 'I: Integer = 100', 'I', 'Indice');
  // tipos array, propiedades, punteros, procedimientos, class of
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UT in 'UT.pas', UU in 'UU.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UT.pas', '''
    unit UT;

    interface

    type
      TFila = array[0..2] of Integer;
      PNodo = ^TNodo;
      TNodo = record
        Sig: PNodo;
        case Clase: Integer of
          0: (Entero: Integer);
          1: (Bytes: array[0..3] of Byte; Largo: Word);
      end;
      TFn = reference to function(const Nivel: Integer): Integer;
      TGato = class;
      TGatoClass = class of TGato;
      TGato = class
      private class var
        FCuenta: Integer;
      public
        class function Nuevo: TGato;
        class property Cuenta: Integer read FCuenta write FCuenta;
        function DameFila(Ind: Integer): Integer;
        property Filas[Ind: Integer]: Integer read DameFila; default;
      end;

    implementation

    class function TGato.Nuevo: TGato;
    begin
      Inc(FCuenta);
      Result := Create;
    end;
    function TGato.DameFila(Ind: Integer): Integer;
    begin
      Result := Ind * 2;
    end;

    end.
    ''');
  F('App/UU.pas', '''
    unit UU;

    interface

    function Dame: Integer;

    implementation

    uses UT;

    function Dame: Integer;
    var
      F: TFila;
      N: TNodo;
      P: PNodo;
      G: TGato;
      C: TGatoClass;
      Fn: TFn;
    begin
      F[1] := 5;
      C := TGato;
      G := C.Nuevo;
      N.Entero := 258;
      P := @N;
      Fn := function(const Nivel: Integer): Integer
        begin
          Result := Nivel + 1;
        end;
      Result := F[1] + P^.Bytes[1] + TGato.Cuenta * 100 + G.Filas[4] + G[3] + Fn(7);
    end;

    end.
    ''');
  Caso('c4/t_array', 'App/UT.pas', 'TFila = array', 'TFila', 'TRenglon');
  Caso('c4/t_puntero', 'App/UT.pas', 'PNodo = ^', 'PNodo', 'PEslabon');
  Caso('c4/t_nodo', 'App/UT.pas', 'TNodo = record', 'TNodo', 'TEslabon');
  Caso('c4/t_variante', 'App/UT.pas', '(Entero: Integer)', 'Entero', 'Numero');
  Caso('c4/t_variante_bytes', 'App/UT.pas', '(Bytes: array', 'Bytes', 'Octetos');
  Caso('c4/t_forward', 'App/UT.pas', 'TGato = class;', 'TGato', 'TPerro');
  Caso('c4/t_gato', 'App/UT.pas', 'TGato = class', 'TGato', 'TPerro');
  Caso('c4/t_classprop', 'App/UT.pas', 'class property Cuenta', 'Cuenta', 'Total');
  Caso('c4/t_defaultprop', 'App/UT.pas', 'property Filas', 'Filas', 'Renglones');
  Caso('c4/t_getter', 'App/UT.pas', 'function DameFila', 'DameFila', 'GetFila');
  Caso('c4/t_tipofn', 'App/UT.pas', 'TFn = reference', 'TFn', 'TFuncion');
  // clausula de resolucion
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    type
      IFoo = interface
        procedure Pinta;
      end;
      TImpl = class(TInterfacedObject, IFoo)
        procedure Dibuja;
        procedure IFoo.Pinta = Dibuja;
      end;
    function Dame: Integer;

    implementation

    procedure TImpl.Dibuja;
    begin
      Write(1);
    end;
    function Dame: Integer;
    var F: IFoo;
    begin
      F := TImpl.Create;
      F.Pinta;
      Result := 2;
    end;

    end.
    ''');
  Caso('c4/resolucion_itf', 'App/U.pas', '    procedure Pinta;', 'Pinta', 'Muestra');
  Caso('c4/resolucion_cls', 'App/U.pas', '    procedure Dibuja;', 'Dibuja', 'Muestra');
  // la familia por caminos raros, en carpetas de busqueda que no nombran la unidad de la base
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UB in 'UB.pas', UMed, UHija;
    begin
      TBase.Create.Pinta;
      THija.Create.Pinta;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    type
      TBase = class
        procedure Pinta; virtual;
      end;

    implementation

    procedure TBase.Pinta;
    begin
      Write(1);
    end;

    end.
    ''');
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TMed = class(TBase)
      end;

    implementation


    end.
    ''');
  F('Lib/UHija.pas', '''
    unit UHija;

    interface

    uses UMed;

    type
      THija = class(TMed)
        procedure Pinta; override;
      end;

    implementation

    procedure THija.Pinta;
    begin
      Write(2);
    end;

    end.
    ''');
  Busca(['..\Lib', '.']);
  Caso('c4/fam_normal', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TMed = class
        (TBase)
      end;

    implementation


    end.
    ''');
  Igual(['App/P.dpr', 'App/UB.pas', 'Lib/UHija.pas']);
  Busca(['..\Lib', '.']);
  Caso('c4/fam_partida', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TOtraBase = TBase;
      TMed = class(TOtraBase)
      end;

    implementation


    end.
    ''');
  Igual(['App/P.dpr', 'App/UB.pas', 'Lib/UHija.pas']);
  Busca(['..\Lib', '.']);
  Caso('c4/fam_alias', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UB in 'UB.pas', UMed, UHija;
    begin
      TBase<string>.Create.Pinta;
      THija.Create.Pinta;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    type
      TBase<T> = class
        procedure Pinta; virtual;
      end;

    implementation

    procedure TBase<T>.Pinta;
    begin
      Write(1);
    end;

    end.
    ''');
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TMed = class(TBase<Integer>)
      end;

    implementation


    end.
    ''');
  Igual(['Lib/UHija.pas']);
  Busca(['..\Lib', '.']);
  Caso('c4/fam_generica', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UB in 'UB.pas', UMed, UHija;
    begin
      TBase.Create.Pinta;
      THija.Create.Pinta;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    type
      TBase = class
        procedure Pinta; virtual;
      end;

    implementation

    procedure TBase.Pinta;
    begin
      Write(1);
    end;

    end.
    ''');
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TCaja = class
      public type
        TDentro = class(TBase)
        end;
      end;
      TMed = class(TCaja.TDentro)
      end;

    implementation


    end.
    ''');
  Igual(['Lib/UHija.pas']);
  Busca(['..\Lib', '.']);
  Caso('c4/fam_anidada', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TMed<T> = class(TBase)
      end;

    implementation


    end.
    ''');
  F('Lib/UHija.pas', '''
    unit UHija;

    interface

    uses UMed;

    type
      THija = class(TMed<Integer>)
        procedure Pinta; override;
      end;

    implementation

    procedure THija.Pinta;
    begin
      Write(2);
    end;

    end.
    ''');
  Igual(['App/P.dpr', 'App/UB.pas']);
  Busca(['..\Lib', '.']);
  Caso('c4/fam_med_generica', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  // cadena de varias lineas
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''''
    unit U;

    interface

    function Dame: Integer;

    implementation

    var
      Valor: Integer = 3;
    function Dame: Integer;
    const
      T = '''
        esto dice Valor := 'x'
        y Valor otra vez
        ''';
    begin
      Result := Valor + Length(T);
    end;

    end.
    ''''');
  Caso('c4/cadena_multilinea', 'App/U.pas', 'Valor: Integer', 'Valor', 'Importe');
end;

procedure C5;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UB in 'UB.pas', UMed, UHija;
    begin
      var B: TBase := TBase(Nueva);
      B.Pinta;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    type
      TBase = class
        procedure Pinta; virtual;
      end;

    implementation

    procedure TBase.Pinta;
    begin
      Write(1);
    end;

    end.
    ''');
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TMed = class(TBase)
      end;

    implementation


    end.
    ''');
  F('Lib/UHija.pas', '''
    unit UHija;

    interface

    uses UMed;

    type
      THija = class(TMed)
        procedure Pinta; override;
      end;
    function Nueva: TObject;

    implementation

    procedure THija.Pinta;
    begin
      Write(2);
    end;
    function Nueva: TObject;
    begin
      Result := THija.Create;
    end;

    end.
    ''');
  Busca(['..\Lib', '.']);
  Caso('c5/fam2_control', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TOtraBase = TBase;
      TMed = class(TOtraBase)
      end;

    implementation


    end.
    ''');
  Igual(['App/P.dpr', 'App/UB.pas', 'Lib/UHija.pas']);
  Busca(['..\Lib', '.']);
  Caso('c5/fam2_alias', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TCaja = class
      public type
        TDentro = class(TBase)
        end;
      end;
      TMed = class(TCaja.TDentro)
      end;

    implementation


    end.
    ''');
  Igual(['App/P.dpr', 'App/UB.pas', 'Lib/UHija.pas']);
  Busca(['..\Lib', '.']);
  Caso('c5/fam2_anidada', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  Proyecto;
  F('Lib/UMed.pas', '''
    unit UMed;

    interface

    uses UB;

    type
      TMed = class(
        TBase)
      end;

    implementation


    end.
    ''');
  Igual(['App/P.dpr', 'App/UB.pas', 'Lib/UHija.pas']);
  Busca(['..\Lib', '.']);
  Caso('c5/fam2_partida', 'App/UB.pas', 'procedure Pinta', 'Pinta', 'Dibuja');
  // una unidad de FUERA de la jaula que usa el simbolo (el .dpr la nombra con su ruta)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UFuera in '..\..\..\fuera\UFuera.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    function Suma: Integer;

    implementation

    function Suma: Integer;
    begin
      Result := 3;
    end;

    end.
    ''');
  F('../../fuera/UFuera.pas', '''
    unit UFuera;

    interface

    function Dame: Integer;

    implementation

    uses UA;

    function Dame: Integer;
    begin
      Result := Suma;
    end;

    end.
    ''');
  Caso('c5/uso_fuera_jaula', 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  // ...y en un search path de fuera
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UFuera2;
    begin
      Writeln(Dame);
    end.
    ''');
  F('../../fuera2/UFuera2.pas', '''
    unit UFuera2;

    interface

    function Dame: Integer;

    implementation

    uses UA;

    function Dame: Integer;
    begin
      Result := Suma;
    end;

    end.
    ''');
  Igual(['App/UA.pas']);
  Busca(['..\..\..\fuera2', '.']);
  Caso('c5/uso_fuera_sp', 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  // un incluido con otra extension
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/tabla.def', '  Result := Cuenta + 1;');
  F('App/UA.pas', '''
    unit UA;

    interface

    var
      Cuenta: Integer = 5;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
      {$I tabla.def}
    end;

    end.
    ''');
  Caso('c5/inc_otra_ext', 'App/UA.pas', 'Cuenta: Integer', 'Cuenta', 'Total');
  // un incluido en otra carpeta (la de include path / subcarpeta)
  Proyecto;
  F('Otra/tabla.inc', '  Result := Cuenta + 1;');
  F('App/UA.pas', '''
    unit UA;

    interface

    var
      Cuenta: Integer = 5;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
      {$I ..\Otra\tabla.inc}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c5/inc_subcarpeta', 'App/UA.pas', 'Cuenta: Integer', 'Cuenta', 'Total');
  // dos proyectos en la misma carpeta que comparten unidad; se pide desde la unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas';
    begin
      Writeln(Suma);
    end.
    ''');
  F('App/P2.dpr', '''
    program P2;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UB2 in 'UB2.pas';
    begin
      Writeln(Suma + Otra);
    end.
    ''');
  F('App/UB2.pas', '''
    unit UB2;

    interface

    function Otra: Integer;

    implementation

    uses UA;

    function Otra: Integer;
    begin
      Result := Suma;
    end;

    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    function Suma: Integer;

    implementation

    function Suma: Integer;
    begin
      Result := 3;
    end;

    end.
    ''');
  Programas(['App/P.dpr', 'App/P2.dpr']);
  Caso('c5/dos_en_carpeta', 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Caso('c5/dos_en_carpeta_all', 'App/UA.pas', 'function Suma', 'Suma', 'Total', True);
  // propiedad de un ancestro de la RTL redeclarada
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas';
    begin
      Writeln(TMi.Create(nil).Tag);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    uses System.Classes;

    type
      TMi = class(TComponent)
      public
        procedure Pon;
      published
        property Tag default 5;
      end;

    implementation

    procedure TMi.Pon;
    begin
      Tag := 1;
    end;

    end.
    ''');
  Caso('c5/prop_rtl', 'App/UA.pas', 'property Tag', 'Tag', 'Marca');
  // override de Destroy / constructor virtual / ToString
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas';
    begin
      var O: TObject := TMi.Create;
      Writeln(O.ToString);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    type
      TMi = class
        function ToString: string; override;
      end;

    implementation

    function TMi.ToString: string;
    begin
      Result := 'mio';
    end;

    end.
    ''');
  Caso('c5/ovr_tostring', 'App/UA.pas', 'function ToString', 'ToString', 'Texto');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas';
    begin
      var O: TObject := TMi.Create;
      Writeln(O.GetHashCode);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    type
      TMi = class
        function GetHashCode: Integer; override;
      end;

    implementation

    function TMi.GetHashCode: Integer;
    begin
      Result := 42;
    end;

    end.
    ''');
  Caso('c5/metodo_mensaje_rtl_noovr', 'App/UA.pas', 'function TMi.GetHashCode', 'GetHashCode', 'Codigo');
  // ANSI con acentos en la linea
  // nombre nuevo = palabra que ya existe en el alcance por uses de la RTL en el fichero que se escribe (clase)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UC in 'UC.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    type
      TMiLista = class
        function Count: Integer;
      end;

    implementation

    function TMiLista.Count: Integer;
    begin
      Result := 77;
    end;

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;

    interface

    function Dame: Integer;

    implementation

    uses UA, System.Classes;

    function Dame: Integer;
    begin
      Result := TMiLista.Create.Count;
    end;

    end.
    ''');
  Caso('c5/clase_a_nombre_rtl', 'App/UA.pas', 'TMiLista = class', 'TMiLista', 'TStringList');
  Proyecto;
  F('App/UA.pas', '''
    unit UA;

    interface

    type
      TMiLista = class
        Cuantos: Integer;
      end;

    implementation


    end.
    ''');
  F('App/UC.pas', '''
    unit UC;

    interface

    function Dame: Integer;

    implementation

    uses UA, System.Classes;

    function Dame: Integer;
    var
      L: TMiLista;
    begin
      L := TMiLista.Create;
      Result := L.Cuantos;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c5/clase_a_tlist', 'App/UA.pas', 'TMiLista = class', 'TMiLista', 'TList');
end;

procedure C6;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses Vcl.Forms, System.Classes, System.SysUtils, UForm2 in 'UForm2.pas' {Form2}, UHija in 'UHija.pas' {Hija}, UOtro in 'UOtro.pas';
    begin
      Application.Initialize;
      Application.CreateForm(TForm2, Form2);
      Application.CreateForm(THija, Hija);
      Writeln(Form2.Name, #32, Form2.ClassName, #32, Dato, #32, Hija.Button1.Caption);
    end.
    ''');
  F('App/UForm2.pas', '''
    unit UForm2;

    interface

    uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

    type
      TForm2 = class(TForm)
        Button1: TButton;
        procedure Button1Click(Sender: TObject);
      private
      public
        Dato: Integer;
      end;

    var
      Form2: TForm2;

    implementation

    {$R *.dfm}

    procedure TForm2.Button1Click(Sender: TObject);
    begin
      Dato := 1;
    end;

    end.
    ''');
  F('App/UForm2.dfm', '''
    object Form2: TForm2
      Left = 0
      Top = 0
      Caption = 'Form2'
      ClientHeight = 100
      ClientWidth = 200
      object Button1: TButton
        Left = 1
        Top = 1
        Caption = 'uno'
        OnClick = Button1Click
      end
    end
    ''');
  F('App/UHija.pas', '''
    unit UHija;

    interface

    uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, UForm2;

    type
      THija = class(TForm2)
      private
      public
      end;

    var
      Hija: THija;

    implementation

    {$R *.dfm}


    end.
    ''');
  F('App/UHija.dfm', '''
    inherited Hija: THija
      Left = 0
      Top = 0
      Caption = 'Hija'
      ClientHeight = 100
      ClientWidth = 200
      inherited Button1: TButton
        Caption = 'dos'
      end
    end
    ''');
  F('App/UOtro.pas', '''
    unit UOtro;

    interface

    function Dato: Integer;

    implementation

    uses Vcl.Forms, UForm2;

    function Dato: Integer;
    var
      C: TFormClass;
    begin
      C := TForm2;
      Form2.Button1Click(nil);
      Form2.Button1.Click;
      Result := Form2.Dato + Length(C.ClassName) - Length(Form2.ClassName);
    end;

    end.
    ''');
  Marco('VCL');
  Caso('c6/raiz_variable', 'App/UOtro.pas', 'Form2.Button1Click', 'Form2', 'Vista');
  Caso('c6/raiz_clase', 'App/UForm2.pas', 'TForm2 = class', 'TForm2', 'TVista');
  Caso('c6/form_manejador', 'App/UForm2.pas', 'procedure Button1Click', 'Button1Click', 'AlPulsar');
  Caso('c6/form_dato', 'App/UForm2.pas', 'Dato: Integer', 'Dato', 'Caption');
  Caso('c6/form_dato_tag', 'App/UForm2.pas', 'Dato: Integer', 'Dato', 'Tag');
  // la variable del form pasa a taparse con un miembro heredado de una base de otra unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses Vcl.Forms, System.Classes, System.SysUtils, UForm2 in 'UForm2.pas' {Form2}, UBaseF in 'UBaseF.pas', UOtro in 'UOtro.pas';
    begin
      Application.Initialize;
      Application.CreateForm(TForm2, Form2);
      Writeln(TOtro.Create.Dame);
    end.
    ''');
  F('App/UForm2.pas', '''
    unit UForm2;

    interface

    uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

    type
      TForm2 = class(TForm)
      private
      public
      end;

    var
      Form2: TForm2;

    implementation

    {$R *.dfm}


    end.
    ''');
  F('App/UForm2.dfm', '''
    object Form2: TForm2
      Left = 0
      Top = 0
      Caption = 'Form2'
      ClientHeight = 100
      ClientWidth = 200
    end
    ''');
  F('App/UBaseF.pas', '''
    unit UBaseF;

    interface

    uses Vcl.Forms;
    type
      TBaseF = class
        Vista: TForm;
        constructor Create;
      end;

    implementation

    constructor TBaseF.Create;
    begin
      Vista := TForm.CreateNew(nil);
      Vista.Caption := 'el otro';
    end;

    end.
    ''');
  F('App/UOtro.pas', '''
    unit UOtro;

    interface

    uses UBaseF;

    type
      TOtro = class(TBaseF)
        function Dame: string;
      end;

    implementation

    uses UForm2;

    function TOtro.Dame: string;
    begin
      Result := Form2.Caption;
    end;

    end.
    ''');
  Marco('VCL');
  Caso('c6/raiz_tapada', 'App/UForm2.pas', 'Form2: TForm2', 'Form2', 'Vista');
  // ...a una variable global de otra unidad posterior en el uses
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses Vcl.Forms, System.Classes, System.SysUtils, UForm2 in 'UForm2.pas' {Form2}, UGl in 'UGl.pas', UOtro in 'UOtro.pas';
    begin
      Application.Initialize;
      Application.CreateForm(TForm2, Form2);
      Vista := TForm.CreateNew(nil);
      Vista.Caption := #111#116#114#111;
      Writeln(Dame);
    end.
    ''');
  F('App/UGl.pas', '''
    unit UGl;

    interface

    uses Vcl.Forms;

    var
      Vista: TForm;

    implementation


    end.
    ''');
  F('App/UOtro.pas', '''
    unit UOtro;

    interface

    function Dame: string;

    implementation

    uses UForm2, UGl;

    function Dame: string;
    begin
      Result := Form2.Caption;
    end;

    end.
    ''');
  Igual(['App/UForm2.pas', 'App/UForm2.dfm']);
  Marco('VCL');
  Caso('c6/raiz_tapada_global', 'App/UForm2.pas', 'Form2: TForm2', 'Form2', 'Vista');
  // global de la unidad del form renombrada a una propiedad del form
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses Vcl.Forms, System.Classes, System.SysUtils, UForm2 in 'UForm2.pas' {Form2};
    begin
      Application.Initialize;
      Application.CreateForm(TForm2, Form2);
      Form2.Pon;
      Writeln(Form2.Width);
    end.
    ''');
  F('App/UForm2.pas', '''
    unit UForm2;

    interface

    uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

    type
      TForm2 = class(TForm)
      private
      public
        procedure Pon;
      end;

    var
      Form2: TForm2;

    implementation

    {$R *.dfm}

    var
      Ancho: Integer;
    procedure TForm2.Pon;
    begin
      Ancho := 777;
    end;

    end.
    ''');
  Igual(['App/UForm2.dfm']);
  Marco('VCL');
  Caso('c6/global_a_prop_form', 'App/UForm2.pas', 'Ancho: Integer', 'Ancho', 'Width');
end;

procedure C7;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    type
      TPto = record
        X: Integer;
        class operator Add(const A, B: TPto): TPto;
      end;
    function Dame: Integer;

    implementation

    class operator TPto.Add(const A, B: TPto): TPto;
    begin
      Result.X := A.X + B.X;
    end;
    function Dame: Integer;
    var
      P: TPto;
    begin
      P.X := 2;
      P := P + P;
      Result := P.X;
    end;

    end.
    ''');
  Caso('c7/operador', 'App/U.pas', 'class operator Add', 'Add', 'Suma');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    function GetCurrentThreadId: Cardinal; stdcall; external 'kernel32.dll';
    begin
      Writeln(GetCurrentThreadId > 0);
    end.
    ''');
  Caso('c7/external_dpr', 'App/P.dpr', 'function GetCurrentThreadId', 'GetCurrentThreadId', 'IdHilo');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    function Dame: Boolean;

    implementation

    function GetCurrentThreadId: Cardinal; stdcall; external 'kernel32.dll';
    function Dame: Boolean;
    begin
      Result := GetCurrentThreadId > 0;
    end;

    end.
    ''');
  Caso('c7/external_impl', 'App/U.pas', 'function GetCurrentThreadId', 'GetCurrentThreadId', 'IdHilo');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    function IdHilo: Cardinal; stdcall;
    function Dame: Boolean;

    implementation

    function IdHilo; external 'kernel32.dll' name 'GetCurrentThreadId';
    function Dame: Boolean;
    begin
      Result := IdHilo > 0;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c7/external_name', 'App/U.pas', 'function IdHilo: Cardinal', 'IdHilo', 'ElHilo');
  // nombres en directivas
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    const
      Version = 5;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
    {$IF Version >= 5}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c7/if_const', 'App/U.pas', 'Version = 5', 'Version', 'Nivel');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UB in 'UB.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    const
      ConRapido = True;

    implementation


    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    function Dame: Integer;

    implementation

    uses UA;

    function Dame: Integer;
    begin
    {$IF Declared(ConRapido)}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Caso('c7/if_declared', 'App/UA.pas', 'ConRapido', 'ConRapido', 'ConLento');
  Proyecto;
  F('App/UA.pas', '''
    unit UA;

    interface

    const
      NivelApi = 7;

    implementation


    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    function Dame: Integer;

    implementation

    uses UA;

    function Dame: Integer;
    begin
    {$IF NivelApi > 5}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c7/if_otra_unidad', 'App/UA.pas', 'NivelApi', 'NivelApi', 'NivelDeApi');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    const
      MI_CONST = 5;
      {$EXTERNALSYM MI_CONST}
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
      Result := MI_CONST;
    end;

    end.
    ''');
  Caso('c7/externalsym', 'App/U.pas', 'MI_CONST = 5', 'MI_CONST', 'OTRA');
  // unidad con puntos
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses Uso;
    begin
      Writeln(G);
    end.
    ''');
  F('App/App.Datos.pas', '''
    unit App.Datos;

    interface

    function Suma: Integer;

    implementation

    function Suma: Integer;
    begin
      Result := 4;
    end;

    end.
    ''');
  F('App/Uso.pas', '''
    unit Uso;

    interface

    function G: Integer;

    implementation

    uses App.Datos;

    function G: Integer;
    begin
      Result := Suma;
    end;

    end.
    ''');
  Caso('c7/unidad_puntos', 'App/Uso.pas', 'uses App.Datos', 'Datos', 'Cosas');
  Caso('c7/unidad_puntos_unit', 'App/App.Datos.pas', 'unit App.Datos', 'Datos', 'Cosas');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UUso2;
    begin
      Writeln(G);
    end.
    ''');
  F('App/UCalc.pas', '''
    unit UCalc;

    interface

    function Suma: Integer;

    implementation

    function Suma: Integer;
    begin
      Result := 4;
    end;

    end.
    ''');
  F('App/UUso2.pas', '''
    unit UUso2;

    interface

    function G: Integer;

    implementation

    uses UCalc;

    function G: Integer;
    begin
      Result := Suma;
    end;

    end.
    ''');
  Caso('c7/unidad_unit_sin_in', 'App/UCalc.pas', 'unit UCalc', 'UCalc', 'UCuentas');
  // TPair propio en otra unidad que la que itera: la que itera usa las dos
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UPar in 'UPar.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UPar.pas', '''
    unit UPar;

    interface

    uses System.Generics.Collections;

    type
      TNodo = class
        Valor: Integer;
      end;
      TPair = record
        Key, Value: string;
      end;

    function Cuenta: string;

    implementation

    function Cuenta: string;
    var
      Mio: TPair;
    begin
      Mio.Key := 'a';
      Result := Mio.Key;
      var D := TDictionary<string, Integer>.Create;
      try
        D.Add('b', 1);
        for var P in D do
          Result := Result + P.Key;
      finally
        D.Free;
      end;
    end;

    end.
    ''');
  Caso('c7/tpair_en_su_unidad', 'App/UPar.pas', 'Key, Value: string', 'Key', 'Clave');
  // el campo de una generica de otra unidad por instancia, sin tocayo: se renombra?
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UGen in 'UGen.pas', UU in 'UU.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UGen.pas', '''
    unit UGen;

    interface

    type
      TCaja<T> = class
        Item: T;
        function Doble: T;
      end;

    implementation

    function TCaja<T>.Doble: T;
    begin
      Result := Item;
    end;

    end.
    ''');
  F('App/UU.pas', '''
    unit UU;

    interface

    function Dame: Integer;

    implementation

    uses UGen;

    function Dame: Integer;
    var
      C: TCaja<Integer>;
    begin
      C := TCaja<Integer>.Create;
      C.Item := 4;
      Result := C.Doble + C.Item;
    end;

    end.
    ''');
  Caso('c7/generico_solo', 'App/UGen.pas', 'Item: T', 'Item', 'Dato');
  // JSON por RTTI
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    type
      TCli = class
      private
        FNombre: string;
      public
        property Nombre: string read FNombre write FNombre;
      end;
    function Dame: string;

    implementation

    uses REST.Json;

    function Dame: string;
    var
      C: TCli;
    begin
      C := TCli.Create;
      C.Nombre := 'x';
      Result := TJson.ObjectToJsonString(C);
    end;

    end.
    ''');
  Caso('c7/json_campo', 'App/U.pas', 'FNombre: string', 'FNombre', 'FTitulo');
end;

procedure C8;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    const
      NivelApi = 3;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
    {$IF NivelApi >= 5}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Caso('c8/if_const_ge', 'App/U.pas', 'NivelApi = 3', 'NivelApi', 'NivelDeApi');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    const
      NivelApi = 3;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
    {$IF NivelApi < 5}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c8/if_const_lt', 'App/U.pas', 'NivelApi = 3', 'NivelApi', 'NivelDeApi');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    const
      NivelApi = 3;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
    {$IF NivelApi = 3}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c8/if_const_eq', 'App/U.pas', 'NivelApi = 3', 'NivelApi', 'NivelDeApi');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    const
      ConTraza = False;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
    {$IF ConTraza}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c8/if_const_bool', 'App/U.pas', 'ConTraza = False', 'ConTraza', 'Trazar');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    type
      TReg = record
        A: Int64;
      end;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
    {$IF SizeOf(TReg) = 8}
      Result := 100;
    {$ELSE}
      Result := 1;
    {$IFEND}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c8/if_sizeof', 'App/U.pas', 'TReg = record', 'TReg', 'TRegistro');
  // metodo publicado buscado por MethodAddress con cadena montada: solo aviso; aqui la cadena entera
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    type
      TCaja = class
        Valor: Integer;
      end;
    function Dame: Integer;

    implementation

    uses System.Rtti;

    function Dame: Integer;
    var
      C: TCaja;
    begin
      C := TCaja.Create;
      C.Valor := 6;
      Result := TRttiContext.Create.GetType(TCaja).GetField('Valor').GetValue(C).AsInteger;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c8/cadena_getfield', 'App/U.pas', 'Valor: Integer', 'Valor', 'Importe');
  // global renombrada con otra unidad delante en el uses que tambien la tiene (compila, cambia)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UB in 'UB.pas', UC in 'UC.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    function Suma(A, B: Integer): Integer;

    implementation

    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;

    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    function Total(A, B: Integer): Integer;

    implementation

    function Total(A, B: Integer): Integer;
    begin
      Result := A * B * 100;
    end;

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;

    interface

    function Dame: Integer;

    implementation

    uses UB, UA;

    function Dame: Integer;
    begin
      Result := Suma(2, 3);
    end;

    end.
    ''');
  Caso('c8/captura_uses_antes', 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  // clases con el mismo nombre en dos unidades: la renombrada pasa a llamarse como otra que ya ve el .dpr
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UB in 'UB.pas';
    begin
      Writeln(TGato.Create.Voz);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    type
      TGato = class
        function Voz: string;
      end;

    implementation

    function TGato.Voz: string;
    begin
      Result := 'miau';
    end;

    end.
    ''');
  F('App/UB.pas', '''
    unit UB;

    interface

    type
      TPerro = class
        function Voz: string;
      end;

    implementation

    function TPerro.Voz: string;
    begin
      Result := 'guau';
    end;

    end.
    ''');
  Caso('c8/captura_en_dpr', 'App/UA.pas', 'TGato = class', 'TGato', 'TPerro');
  // un metodo que pasa a llamarse como uno heredado de la RTL que usa el propio form/clase en otra unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UC in 'UC.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;

    interface

    uses System.Classes;

    type
      TMiLista = class(TStringList)
        function Cuantos: Integer;
      end;

    implementation

    function TMiLista.Cuantos: Integer;
    begin
      Result := 99;
    end;

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;

    interface

    function Dame: Integer;

    implementation

    uses UA;

    function Dame: Integer;
    var
      L: TMiLista;
    begin
      L := TMiLista.Create;
      L.Add('a');
      Result := L.Count;
    end;

    end.
    ''');
  Caso('c8/miembro_oculta_rtl', 'App/UA.pas', 'function Cuantos', 'Cuantos', 'Count');
end;

initialization
  Casos([C1, C2, C3, C4, C5, C6, C7, C8]);

end.
