unit Bat.BancoRename.Casos2;

{ Los casos c9 a c16 del banco del renombrado: cada proyecto, hecho para romper un rename, y detras lo que se renombra en el. De
  tests\python\banco_rename. Un caso: su clave, el fichero, un trozo de la linea, el nombre que esta ahi y el nuevo (y True si sus
  proyectos van en un grupo). }

interface

implementation

uses
  System.SysUtils, Bat.BancoRename.Proyectos;

{$TEXTBLOCK LF}

{ Lo que cuesta: un campo Key propio, y 250 P.Key de un diccionario en una unidad larga. }
procedure CosteDe250Usos;
begin
  var T := '';
  for var K := 0 to 699 do
    T := T + Format('''
      procedure Relleno%0:d(A%0:d: Integer; const S: string);
      var
        L%0:d: Integer;
      begin
        L%0:d := A%0:d + Length(S);
        if L%0:d > 3 then
          Writeln(L%0:d);
      end;

      ''', [K]);
  for var K := 0 to 124 do
    T := T + Format('''
      procedure Usa%d;
      begin
        for var P in D do
          Writeln(P.Key, P.Key);
      end;

      ''', [K]);
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UM in 'UM.pas', UG in 'UG.pas';
    begin
      Writeln(1);
    end.
    ''');
  F('App/UM.pas', '''
    unit UM;

    interface

    type
      TMio = class
        Key: Integer;
      end;

    implementation


    end.
    ''');
  F('App/UG.pas', '''
    unit UG;

    interface

    uses System.Generics.Collections;

    var
      D: TDictionary<string, Integer>;
    procedure Nada;

    implementation


    ''' + T + '''
    procedure Nada;
    begin
    end;

    end.
    ''');
  Caso('c10/coste_250', 'App/UM.pas', 'Key: Integer', 'Key', 'Clave');
end;

procedure C9;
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

    uses System.Classes;

    type
      TCaja = class
        Count: Integer;
        function Suma: Integer;
      end;
    function Dame: Integer;

    implementation

    function TCaja.Suma: Integer;
    var
      L: TStringList;
    begin
      Count := 7;
      L := TStringList.Create;
      L.Add('a');
      with L do
        Result := Count;
      Result := Result * 10 + Count;
    end;
    function Dame: Integer;
    begin
      Result := TCaja.Create.Suma;
    end;

    end.
    ''');
  Caso('c9/with_rtl', 'App/U.pas', 'Count: Integer', 'Count', 'Cuantos');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    uses System.Classes;

    type
      TMiLista = class(TStringList)
        function Add(const S: string; N: Integer): Integer; reintroduce; overload;
      end;
    function Dame: Integer;

    implementation

    function TMiLista.Add(const S: string; N: Integer): Integer;
    begin
      Result := N;
    end;
    function Dame: Integer;
    var
      L: TMiLista;
    begin
      L := TMiLista.Create;
      Result := L.Add('x', 5);
      Result := Result * 10 + L.Add('y');
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c9/sobrecarga_rtl', 'App/U.pas', 'function Add', 'Add', 'Mete');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    uses System.SysUtils;

    function Trim(const S: string; C: Char): string; overload;
    function Dame: string;

    implementation

    function Trim(const S: string; C: Char): string;
    begin
      Result := S + C;
    end;
    function Dame: string;
    begin
      Result := Trim('a', 'b') + Trim(' c ');
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c9/sobrecarga_global_rtl', 'App/U.pas', 'function Trim', 'Trim', 'Pega');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    uses System.Variants, System.Win.ComObj;

    function Dame: Integer;

    implementation

    function Dame: Integer;
    var
      Destino: string;
      V: Variant;
    begin
      Destino := 'x';
      if Length(Destino) > 3 then
        V.Abre(Destino := Destino);
      Result := Length(Destino);
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c9/ole_nombrado', 'App/U.pas', 'Destino: string', 'Destino', 'Ruta');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    uses System.Variants, System.Win.ComObj;

    type
      TCaja = class
        Valor: Integer;
      end;
    function Dame: Integer;

    implementation

    function Dame: Integer;
    var
      C: TCaja;
      V: Variant;
    begin
      C := TCaja.Create;
      C.Valor := 6;
      if C.Valor > 10 then
        V.Valor := 3;
      Result := C.Valor;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c9/variante_miembro', 'App/U.pas', 'Valor: Integer', 'Valor', 'Importe');
  // campo propio con el nombre de una clase/tipo de la RTL calificado
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    uses System.Math;

    type
      TCaja = class
        Math: Integer;
        function Suma: Integer;
      end;
    function Dame: Integer;

    implementation

    function TCaja.Suma: Integer;
    begin
      Math := 7;
      Result := Math + System.Math.Max(1, 2);
    end;
    function Dame: Integer;
    begin
      Result := TCaja.Create.Suma;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c9/calificado_rtl', 'App/U.pas', 'Math: Integer', 'Math', 'Cuantos');
  // heredado de un generico de la RTL: Items/Count de TList<T> en una hija que declara lo mismo
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    uses System.Generics.Collections;

    type
      TItem = class
        Value: Integer;
      end;
      TMis = class(TObjectList<TItem>)
        function Suma: Integer;
      end;
    function Dame: Integer;

    implementation

    function TMis.Suma: Integer;
    begin
      Result := 0;
      for var I := 0 to Count - 1 do
        Inc(Result, Items[I].Value);
    end;
    function Dame: Integer;
    var
      L: TMis;
      D: TDictionary<string, Integer>;
    begin
      L := TMis.Create;
      L.Add(TItem.Create);
      L[0].Value := 4;
      D := TDictionary<string, Integer>.Create;
      D.Add('a', 3);
      Result := L.Suma;
      for var P in D do
        Inc(Result, P.Value * 10);
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c9/hija_tlist_generica', 'App/U.pas', 'Value: Integer', 'Value', 'Precio');
  // nombre de nodo anidado propio y el de una generica de otra unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UG in 'UG.pas', U in 'U.pas';
    begin
      Writeln(Dame);
    end.
    ''');
  F('App/UG.pas', '''
    unit UG;

    interface

    type
      TPila<T> = class
      public type
        TNodo = class
        public
          Dato: T;
        end;
      public
        Cima: TNodo;
        procedure Pon(const V: T);
      end;

    implementation

    procedure TPila<T>.Pon(const V: T);
    begin
      Cima := TNodo.Create;
      Cima.Dato := V;
    end;

    end.
    ''');
  F('App/U.pas', '''
    unit U;

    interface

    type
      TNodo = class
        Dato: Integer;
      end;
    function Dame: Integer;

    implementation

    uses UG;

    function Dame: Integer;
    var
      N: TNodo;
      P: TPila<Integer>;
    begin
      N := TNodo.Create;
      N.Dato := 1;
      P := TPila<Integer>.Create;
      P.Pon(5);
      Result := N.Dato * 10 + P.Cima.Dato;
    end;

    end.
    ''');
  Caso('c9/nodo_anidado', 'App/U.pas', 'Dato: Integer', 'Dato', 'Info');
end;

procedure C10;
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

    uses System.Variants, System.Win.ComObj, Winapi.ActiveX;

    function Dame: Boolean;

    implementation

    function Dame: Boolean;
    var
      FileSpec: string;
      V: Variant;
    begin
      CoInitialize(nil);
      FileSpec := 'C:\Windows\win.ini';
      V := CreateOleObject('Scripting.FileSystemObject');
      Result := V.FileExists(FileSpec := FileSpec);
    end;

    end.
    ''');
  Caso('c10/ole_real', 'App/U.pas', 'FileSpec: string', 'FileSpec', 'Ruta');
  // coste: un campo Key propio y 250 P.Key de un diccionario en una unidad larga
  CosteDe250Usos;
end;

procedure C11;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UA in 'UA.pas', UB in '..\Otra\UB.pas';
    begin
      Writeln(Dame, Suma);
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
  F('Otra/UB.pas', '''
    unit UB;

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
  SinDproj;
  Caso('c11/sin_dproj', 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Caso('c11/sin_dproj_dpr', 'App/P.dpr', 'Writeln(Dame, Suma', 'Suma', 'Total');
  Proyecto;
  Igual(['App/P.dpr', 'App/UA.pas', 'Otra/UB.pas']);
  F('Proy/P.dproj', '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <ProjectGuid>{A0000000-0000-0000-0001-000000000001}</ProjectGuid>
            <MainSource>..\App\P.dpr</MainSource>
            <Base>True</Base>
            <Config Condition="'$(Config)'==''">Debug</Config>
            <TargetedPlatforms>3</TargetedPlatforms>
            <AppType>Console</AppType>
            <FrameworkType>None</FrameworkType>
            <ProjectVersion>20.3</ProjectVersion>
            <Platform Condition="'$(Platform)'==''">Win64</Platform>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Config)'=='Base' or '$(Base)'!=''">
            <Base>true</Base>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Config)'=='Debug' or '$(Cfg_1)'!=''">
            <Cfg_1>true</Cfg_1>
            <CfgParent>Base</CfgParent>
            <Base>true</Base>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Base)'!=''">
            <DCC_Namespace>System;Xml;Data;Datasnap;Web;Soap;Winapi;Vcl;$(DCC_Namespace)</DCC_Namespace>
            <DCC_UnitSearchPath>.;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>
            <DCC_Define>;$(DCC_Define)</DCC_Define>
        </PropertyGroup>
        <ItemGroup>
            <DelphiCompile Include="$(MainSource)">
                <MainSource>MainSource</MainSource>
            </DelphiCompile>
            <DCCReference Include="..\App\UA.pas"/>
            <DCCReference Include="..\Otra\UB.pas"/>
            <BuildConfiguration Include="Base">
                <Key>Base</Key>
            </BuildConfiguration>
            <BuildConfiguration Include="Debug">
                <Key>Cfg_1</Key>
                <CfgParent>Base</CfgParent>
            </BuildConfiguration>
        </ItemGroup>
        <ProjectExtensions>
            <Borland.Personality>Delphi.Personality.12</Borland.Personality>
            <Borland.ProjectType>Application</Borland.ProjectType>
            <BorlandProject>
                <Delphi.Personality>
                    <Source>
                        <Source Name="MainSource">..\App\P.dpr</Source>
                    </Source>
                </Delphi.Personality>
                <Platforms>
                    <Platform value="Win32">False</Platform>
                    <Platform value="Win64">True</Platform>
                </Platforms>
            </BorlandProject>
            <ProjectFileVersion>12</ProjectFileVersion>
        </ProjectExtensions>
        <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists('$(BDS)\Bin\CodeGear.Delphi.Targets')"/>
    </Project>
    ''', True);
  SinDproj;
  Caso('c11/main_en_otra_carpeta', 'App/UA.pas', 'function Suma', 'Suma', 'Total');
  Caso('c11/main_en_otra_carpeta_dpr', 'App/P.dpr', 'Writeln(Dame, Suma', 'Suma', 'Total');
  Caso('c11/main_en_otra_carpeta_ub', 'Otra/UB.pas', 'Result := Suma', 'Suma', 'Total');
  // cuerpos mal cerrados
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

    function Dame: Integer;

    implementation

    procedure Uno;
    {$IFDEF NUNCA}
    var X: Integer;
    begin
      X := 1;
    {$ELSE}
    begin
    {$ENDIF}
    end;

    var
      Cuenta: Integer = 3;

    procedure Dos;
    begin
      Inc(Cuenta);
    end;

    function Dame: Integer;
    begin
      Uno; Dos;
      Result := Cuenta;
    end;

    end.
    ''');
  Caso('c11/ifdef_begin_doble', 'App/U.pas', 'Cuenta: Integer = 3', 'Cuenta', 'Total');
  Proyecto;
  F('App/U.pas', '''
    unit U;

    interface

    function Dame: Integer;

    implementation

    procedure Uno;
    begin
      if ParamCount > 9 then
    {$IFDEF NUNCA}
      begin
    {$ENDIF}
        Writeln;
    {$IFDEF NUNCA}
      end;
    {$ENDIF}
    end;

    var
      Cuenta: Integer = 3;

    function Dame: Integer;
    begin
      Uno;
      Result := Cuenta;
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c11/ifdef_end_doble', 'App/U.pas', 'Cuenta: Integer = 3', 'Cuenta', 'Total');
  // una local con el nombre nuevo escrito solo en una rutina anidada de un .inc
  Proyecto;
  F('App/cuerpo.inc', '  Result := Suma * 2;');
  F('App/U.pas', '''
    unit U;

    interface

    function Dame: Integer;

    implementation

    function Dame: Integer;
    var
      Suma: Integer;
    begin
      Suma := 4;
      {$I cuerpo.inc}
    end;

    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c11/local_en_inc', 'App/U.pas', 'Suma: Integer', 'Suma', 'Total');
  // un parametro con el cuerpo en un .inc
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses U in 'U.pas';
    begin
      Writeln(Dame(3));
    end.
    ''');
  F('App/cuerpo.inc', '  Result := Nivel * 2;');
  F('App/U.pas', '''
    unit U;

    interface

    function Dame(Nivel: Integer): Integer;

    implementation

    function Dame(Nivel: Integer): Integer;
    begin
      {$I cuerpo.inc}
    end;

    end.
    ''');
  Caso('c11/param_en_inc', 'App/U.pas', 'function Dame(Nivel', 'Nivel', 'Grado');
  // una local nombrada en una cadena de formato/asm? y una local que pasa a taparse con un miembro en un with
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

    uses System.Classes;

    function Dame: Integer;

    implementation

    function Dame: Integer;
    var
      L: TStringList;
      Cuantos: Integer;
    begin
      L := TStringList.Create;
      L.Add('a');
      Cuantos := 40;
      with L do
        Cuantos := Cuantos + 1;
      Result := Cuantos;
    end;

    end.
    ''');
  Caso('c11/local_a_nombre_usado_por_with', 'App/U.pas', 'Cuantos: Integer', 'Cuantos', 'Tag');
end;

procedure C12;
begin
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UMotor, UApp in 'UApp.pas';
    begin
      Lanza(TMia.Create);
    end.
    ''');
  F('App/UApp.pas', '''
    unit UApp;

    interface

    type
      {$M+}
      TMia = class
      published
        procedure AlIniciar;
      end;

    implementation

    procedure TMia.AlIniciar;
    begin
      Writeln('hola');
    end;

    end.
    ''');
  F('Lib/UMotor.pas', '''
    unit UMotor;

    interface

    procedure Lanza(O: TObject);

    implementation

    procedure Lanza(O: TObject);
    var
      M: TMethod;
    begin
      M.Code := O.MethodAddress('AlIniciar');
      M.Data := O;
      if M.Code = nil then
        Writeln('nadie')
      else
        Write('');
      if M.Code <> nil then
        Writeln('lanzado');
    end;

    end.
    ''');
  Busca(['..\Lib']);
  Caso('c12/cadena_en_libreria', 'App/UApp.pas', 'procedure AlIniciar', 'AlIniciar', 'AlArrancar');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UMotor in 'UMotor.pas', UApp in 'UApp.pas';
    begin
      Lanza(TMia.Create);
    end.
    ''');
  F('App/UMotor.pas', '''
    unit UMotor;

    interface

    procedure Lanza(O: TObject);

    implementation

    procedure Lanza(O: TObject);
    var
      M: TMethod;
    begin
      M.Code := O.MethodAddress('AlIniciar');
      M.Data := O;
      if M.Code = nil then
        Writeln('nadie')
      else
        Write('');
      if M.Code <> nil then
        Writeln('lanzado');
    end;

    end.
    ''');
  Igual(['App/UApp.pas']);
  Caso('c12/cadena_misma_carpeta', 'App/UApp.pas', 'procedure AlIniciar', 'AlIniciar', 'AlArrancar');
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
  Caso('c12/exports_dll', 'App/UD.pas', 'function Suma', 'Suma', 'Total');
  // implements por delegacion, interfaz desde el uso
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
  F('Lib/UInner.pas', '''
    unit UInner;

    interface

    type
      TInner = class
        procedure Pinta;
      end;

    implementation

    procedure TInner.Pinta;
    begin
      Writeln(1);
    end;

    end.
    ''');
  F('Lib/UImpl.pas', '''
    unit UImpl;

    interface

    uses UFoo, UInner;

    type
      TImpl = class(TInterfacedObject, IFoo)
        FIn: TInner;
        constructor Create;
        property Dentro: TInner read FIn implements IFoo;
      end;

    implementation

    constructor TImpl.Create;
    begin
      FIn := TInner.Create;
    end;

    end.
    ''');
  Busca(['..\Lib', '.']);
  Caso('c12/implements_deleg', 'App/P.dpr', 'F.Pinta', 'Pinta', 'Dibuja');
end;

procedure C13;
begin
  // Unidades SUELTAS, sin proyecto en la jaula (revisor del motor de la 1.38). El programa que las juzga esta FUERA de
  // la jaula (@BASE@ es la carpeta del caso): el servidor no lo ve, y dcc lo compila.
  // la local que dentro de un with es el campo de un tipo de la unidad de al lado: sin la carpeta de la unidad en los
  // ajustes del motor, el Total del with pasaba por la local y el rename cambiaba lo que hacia, compilando
  Proyecto;
  F('../../juez_suelta_with/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UTipos in '@BASE@\App\UTipos.pas', UUsa in '@BASE@\App\UUsa.pas';
    var
      F: TFicha;
    begin
      F := TFicha.Create;
      Llena(F);
      Writeln(F.Total);
    end.
    ''');
  F('App/UTipos.pas', '''
    unit UTipos;

    interface

    type
      TFicha = class
        Total: Integer;
        Nombre: string;
      end;

    implementation


    end.
    ''');
  F('App/UUsa.pas', '''
    unit UUsa;

    interface

    uses UTipos;

    procedure Llena(F: TFicha);

    implementation

    procedure Llena(F: TFicha);
    var
      Total: Integer;
    begin
      Total := 7;
      with F do
      begin
        Total := 3;
        Nombre := 'x';
      end;
      Writeln(Total);
    end;

    end.
    ''');
  Programas(['../../juez_suelta_with/P.dpr']);
  SinDproj;
  Caso('c13/suelta_with', 'App/UUsa.pas', 'Total: Integer', 'Total', 'Parcial');
  // el uso de algo de la unidad de al lado, dentro de una rutina del compilador (Writeln, Inc): el motor se inventaba su
  // declaracion en el primer uso, y el rename se aplicaba a medias (la que lo declara se quedaba con el viejo)
  Proyecto;
  F('../../juez_suelta_uso_en_writeln/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UTipos in '@BASE@\App\UTipos.pas', UUsa in '@BASE@\App\UUsa.pas';
    begin
      Uno;
      Dos;
    end.
    ''');
  F('App/UTipos.pas', '''
    unit UTipos;

    interface

    var
      Conta: Integer;

    function Suma(A, B: Integer): Integer;

    implementation

    function Suma(A, B: Integer): Integer;
    begin
      Result := A + B;
    end;

    end.
    ''');
  F('App/UUsa.pas', '''
    unit UUsa;

    interface

    procedure Uno;
    procedure Dos;

    implementation

    uses UTipos;

    procedure Uno;
    begin
      Writeln(Suma(1, 2));
      Writeln(Suma(3, 4));
    end;

    procedure Dos;
    begin
      Inc(Conta);
      Inc(Conta);
      Writeln(Suma(5, 6), Conta);
    end;

    end.
    ''');
  Programas(['../../juez_suelta_uso_en_writeln/P.dpr']);
  SinDproj;
  Caso('c13/suelta_uso_en_writeln', 'App/UUsa.pas', 'Writeln(Suma(1', 'Suma', 'Sumar');
  Proyecto;
  F('../../juez_suelta_uso_en_inc/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses UTipos in '@BASE@\App\UTipos.pas', UUsa in '@BASE@\App\UUsa.pas';
    begin
      Uno;
      Dos;
    end.
    ''');
  Igual(['App/UTipos.pas', 'App/UUsa.pas']);
  Programas(['../../juez_suelta_uso_en_inc/P.dpr']);
  SinDproj;
  Caso('c13/suelta_uso_en_inc', 'App/UUsa.pas', 'Inc(Conta', 'Conta', 'Cuenta');
end;

procedure C14;
begin
  // Homonimos que el compilador y el motor cuentan de forma distinta: un alias que se llama COMO su clase (una unidad de
  // fachada), propiedades y metodos que se llaman como su tipo, variables en linea, clases con su forward (cuarta pasada
  // de revisores de la 1.38, 26-dic-2026).
  // un alias que re-exporta una clase CON SU MISMO NOMBRE (lo corriente en una unidad de fachada)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
      public
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = UA.TPieza;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    function Cuenta: Integer;
    implementation
    uses UB;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Caso('c14/alias_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Caso('c14/alias_a', 'App/UB.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  // ...con todas las unidades usando las dos (compila tambien si cambian de mas)
  Proyecto;
  F('App/UC.pas', '''
    unit UC;
    interface
    function Cuenta: Integer;
    implementation
    uses UA, UB;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Igual(['App/P.dpr', 'App/UA.pas', 'App/UB.pas']);
  Caso('c14/alias2_a', 'App/UB.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  Caso('c14/alias2_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  // un campo, variables en linea del mismo nombre y un with
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UF in 'UF.pas';
    begin
      Writeln(Fuera);
    end.
    ''');
  F('App/UF.pas', '''
    unit UF;
    interface
    type
      TCaja = class
      public
        Niv: Integer;
        function Haz: Integer;
      end;
    function Fuera: Integer;
    implementation
    function TCaja.Haz: Integer;
    begin
      Niv := 1;
      begin
        var Niv := 5;
        Result := Niv;
      end;
      Result := Result + Niv;
      for var Niv := 1 to 2 do
        Inc(Result, Niv);
      Result := Result + Niv;
    end;
    function Fuera: Integer;
    var
      C: TCaja;
    begin
      C := TCaja.Create;
      var Niv := 100;
      with C do
        Niv := 3;
      Result := Niv + C.Haz;
    end;
    end.
    ''');
  Caso('c14/enlinea', 'App/UF.pas', '    Niv: Integer;', 'Niv', 'Nivel');
  // una constante y variables en linea del mismo nombre
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UK in 'UK.pas';
    begin
      Writeln(K);
    end.
    ''');
  F('App/UK.pas', '''
    unit UK;
    interface
    const
      Tope = 10;
    function K: Integer;
    implementation
    function K: Integer;
    begin
      Result := Tope;
      begin
        var Tope := 5;
        Result := Result + Tope;
      end;
      Result := Result + Tope;
      for var Tope := 1 to 2 do
        Inc(Result, Tope);
      Result := Result + Tope;
    end;
    end.
    ''');
  Caso('c14/konst', 'App/UK.pas', '  Tope = 10;', 'Tope', 'Maximo');
  // el metodo de una interfaz, pedido en su declaracion, que su unidad no usa
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UI in 'UI.pas',
      UImpl in 'UImpl.pas',
      UUso in 'UUso.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UI.pas', '''
    unit UI;
    interface
    type
      IFoo = interface
        ['{11111111-2222-3333-4444-555555555557}']
        function Dame: Integer;
      end;
    implementation

    end.
    ''');
  F('App/UImpl.pas', '''
    unit UImpl;
    interface
    uses UI;
    type
      TImpl = class(TInterfacedObject, IFoo)
      public
        function Dame: Integer;
      end;
    implementation
    function TImpl.Dame: Integer;
    begin
      Result := 2;
    end;
    end.
    ''');
  F('App/UUso.pas', '''
    unit UUso;
    interface
    function Cuenta: Integer;
    implementation
    uses UI, UImpl;
    function Cuenta: Integer;
    var
      I: IFoo;
    begin
      I := TImpl.Create;
      Result := I.Dame;
    end;
    end.
    ''');
  Caso('c14/intfdecl', 'App/UI.pas', '    function Dame: Integer;', 'Dame', 'Toma');
  // una propiedad y su redeclaracion (subir la visibilidad) en una clase hija de otra unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UBase in 'UBase.pas',
      UDer in 'UDer.pas',
      UUso in 'UUso.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UBase.pas', '''
    unit UBase;
    interface
    type
      TBase = class
      private
        FV: Integer;
      protected
        property Valor: Integer read FV write FV;
      end;
    implementation

    end.
    ''');
  F('App/UDer.pas', '''
    unit UDer;
    interface
    uses UBase;
    type
      TDer = class(TBase)
      public
        property Valor;
      end;
    implementation

    end.
    ''');
  F('App/UUso.pas', '''
    unit UUso;
    interface
    function Cuenta: Integer;
    implementation
    uses UDer;
    function Cuenta: Integer;
    var
      D: TDer;
    begin
      D := TDer.Create;
      D.Valor := 4;
      Result := D.Valor;
      D.Free;
    end;
    end.
    ''');
  Caso('c14/prop_base', 'App/UBase.pas', 'property Valor: Integer', 'Valor', 'Cifra');
  Caso('c14/prop_redecl', 'App/UDer.pas', 'property Valor;', 'Valor', 'Cifra');
  // una constante usada ANTES de una variable en linea de su nombre, en el mismo bloque; y en el valor inicial de ella
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UK in 'UK.pas';
    begin
      Writeln(K1 + K2);
    end.
    ''');
  F('App/UK.pas', '''
    unit UK;
    interface
    const
      Tope = 10;
    function K1: Integer;
    function K2: Integer;
    implementation
    function K1: Integer;
    begin
      Result := Tope;
      var Tope := 5;
      Result := Result + Tope;
    end;
    function K2: Integer;
    begin
      var Tope := Tope + 1;
      Result := Tope;
    end;
    end.
    ''');
  Caso('c14/konst2', 'App/UK.pas', '  Tope = 10;', 'Tope', 'Maximo');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UF in 'UF.pas';
    begin
      with TCaja.Create do Writeln(K1 + K2);
    end.
    ''');
  F('App/UF.pas', '''
    unit UF;
    interface
    type
      TCaja = class
      public
        Tope: Integer;
        function K1: Integer;
        function K2: Integer;
      end;
    implementation
    function TCaja.K1: Integer;
    begin
      Tope := 10;
      Result := Tope;
      var Tope := 5;
      Result := Result + Tope;
    end;
    function TCaja.K2: Integer;
    begin
      var Tope := Tope + 1;
      Result := Tope;
    end;
    end.
    ''');
  Caso('c14/campo2', 'App/UF.pas', '    Tope: Integer;', 'Tope', 'Maximo');
  // dos clases del mismo nombre en dos unidades, y muchas formas de nombrarlas
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UUso in 'UUso.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TFoo = class
      public
        type TInner = class
          function Haz: Integer;
        end;
        function Vale: Integer; virtual;
        class function Clase: Integer;
      end;
      TFooClass = class of TFoo;
    implementation
    function TFoo.TInner.Haz: Integer;
    begin
      Result := 100;
    end;
    function TFoo.Vale: Integer;
    begin
      Result := 1;
    end;
    class function TFoo.Clase: Integer;
    begin
      Result := 10;
    end;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    type
      TFoo = class
      public
        function Vale: Integer;
        class function Clase: Integer;
      end;
    implementation
    function TFoo.Vale: Integer;
    begin
      Result := 2;
    end;
    class function TFoo.Clase: Integer;
    begin
      Result := 20;
    end;
    end.
    ''');
  F('App/UUso.pas', '''
    unit UUso;
    interface
    function Cuenta: Integer;
    implementation
    uses System.SysUtils, System.Generics.Collections, UA, UB;
    type
      THelp = class helper for UA.TFoo
        function Doble: Integer;
      end;
    function THelp.Doble: Integer;
    begin
      Result := Vale * 2;
    end;
    function Cuenta: Integer;
    var
      A: UA.TFoo;
      B: UB.TFoo;
      C: TFoo;
      L: TList<UA.TFoo>;
      K: UA.TFooClass;
      O: TObject;
      F: TFunc<UA.TFoo, Integer>;
      I: UA.TFoo.TInner;
    begin
      A := UA.TFoo.Create;
      B := UB.TFoo.Create;
      C := TFoo.Create;
      L := TList<UA.TFoo>.Create;
      L.Add(A);
      K := UA.TFoo;
      O := A;
      I := UA.TFoo.TInner.Create;
      F := function(X: UA.TFoo): Integer begin Result := X.Vale end;
      Result := A.Vale + B.Vale + C.Vale + UA.TFoo.Clase + UB.TFoo.Clase + TFoo.Clase + A.Doble + L.Count + K.Clase + I.Haz + F(A);
      if O is UA.TFoo then
        Inc(Result, (O as UA.TFoo).Vale);
      with UA.TFoo.Create do
        Inc(Result, Vale);
    end;
    end.
    ''');
  Caso('c14/homo_a', 'App/UA.pas', '  TFoo = class', 'TFoo', 'TBar');
  Caso('c14/homo_b', 'App/UB.pas', '  TFoo = class', 'TFoo', 'TBar');
  // una fachada de DOS capas: UC2 re-exporta lo de UB, que re-exporta lo de UA
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC2 in 'UC2.pas',
      UD in 'UD.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
      public
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = UA.TPieza;
    implementation

    end.
    ''');
  F('App/UC2.pas', '''
    unit UC2;
    interface
    uses UB;
    type
      TPieza = UB.TPieza;
    implementation

    end.
    ''');
  F('App/UD.pas', '''
    unit UD;
    interface
    function Cuenta: Integer;
    implementation
    uses UC2;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Caso('c14/capas_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Caso('c14/capas_b', 'App/UB.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  Caso('c14/capas_c2', 'App/UC2.pas', 'TPieza = UB.TPieza', 'TPieza', 'TFicha');
  // DOS alias del mismo tipo, cada uno usado por una unidad
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UB2 in 'UB2.pas',
      UD in 'UD.pas',
      UE in 'UE.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + UD.Cuenta + UE.Cuenta);
    end.
    ''');
  F('App/UB2.pas', '''
    unit UB2;
    interface
    uses UA;
    type
      TPieza = UA.TPieza;
    implementation

    end.
    ''');
  F('App/UD.pas', '''
    unit UD;
    interface
    function Cuenta: Integer;
    implementation
    uses UB2;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  F('App/UE.pas', '''
    unit UE;
    interface
    function Cuenta: Integer;
    implementation
    uses UB;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Igual(['App/UA.pas', 'App/UB.pas']);
  Caso('c14/dos_b', 'App/UB.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  Caso('c14/dos_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  // un alias LOCAL de una rutina
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UL in 'UL.pas';
    var
      Pz: TPieza;
    begin
      Pz := TPieza.Create;
      Writeln(Pz.Vale + Cuenta);
    end.
    ''');
  F('App/UL.pas', '''
    unit UL;
    interface
    function Cuenta: Integer;
    implementation
    uses UA;
    function Cuenta: Integer;
    type
      TPieza = UA.TPieza;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Igual(['App/UA.pas']);
  Caso('c14/local_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Caso('c14/local_a', 'App/UL.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  // un alias DENTRO de otra clase
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UN in 'UN.pas';
    var
      Pz: TPieza;
    begin
      Pz := TPieza.Create;
      Writeln(Pz.Vale + TFuera.Create.Haz);
    end.
    ''');
  F('App/UN.pas', '''
    unit UN;
    interface
    uses UA;
    type
      TFuera = class
      public
        type
          TPieza = UA.TPieza;
      public
        function Haz: Integer;
      end;
    implementation
    function TFuera.Haz: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Igual(['App/UA.pas']);
  Caso('c14/anid_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Caso('c14/anid_a', 'App/UN.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  // una generica y, en su misma unidad, el alias sin parametros de una de sus formas cerradas
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UG in 'UG.pas',
      UU in 'UU.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UG.pas', '''
    unit UG;
    interface
    type
      TLista<T> = class
      public
        function N: Integer;
      end;
      TLista = TLista<Integer>;
    implementation
    function TLista<T>.N: Integer;
    begin
      Result := 3;
    end;
    end.
    ''');
  F('App/UU.pas', '''
    unit UU;
    interface
    function Cuenta: Integer;
    implementation
    uses UG;
    function Cuenta: Integer;
    var
      A: TLista;
      B: TLista<string>;
    begin
      A := TLista.Create;
      B := TLista<string>.Create;
      Result := A.N + B.N;
    end;
    end.
    ''');
  Caso('c14/gen_g', 'App/UG.pas', 'TLista<T> = class', 'TLista', 'TSerie');
  Caso('c14/gen_a', 'App/UG.pas', 'TLista = TLista<Integer>', 'TLista', 'TSerie');
  // un project group: P1 compila la fachada; P2 no (usa la clase a pelo)
  Proyecto;
  F('Comun/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
      public
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('Comun/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = UA.TPieza;
    implementation

    end.
    ''');
  F('Uno/UC.pas', '''
    unit UC;
    interface
    function Cuenta: Integer;
    implementation
    uses UB;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  F('Dos/UD.pas', '''
    unit UD;
    interface
    function Cuenta: Integer;
    implementation
    uses UA;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  F('Uno/P1.dpr', '''
    program P1;
    {$APPTYPE CONSOLE}
    uses
      UA in '..\Comun\UA.pas',
      UB in '..\Comun\UB.pas',
      UC in 'UC.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('Dos/P2.dpr', '''
    program P2;
    {$APPTYPE CONSOLE}
    uses
      UA in '..\Comun\UA.pas',
      UD in 'UD.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  Programas(['Uno/P1.dpr', 'Dos/P2.dpr']);
  Caso('c14/grupo_c', 'Comun/UA.pas', 'TPieza = class', 'TPieza', 'TFicha', True);
  Caso('c14/grupo_a', 'Comun/UB.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha', True);
  // un tipo, su alias homonimo y un MIEMBRO que se llama igual (una propiedad Estado de tipo Estado)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UM in 'UM.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      Estado = (Parado, Activo);
    implementation

    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      Estado = UA.Estado;
    implementation

    end.
    ''');
  F('App/UM.pas', '''
    unit UM;
    interface
    uses UB;
    type
      TCosa = class
      private
        FEstado: Estado;
      public
        property Estado: Estado read FEstado write FEstado;
      end;
    function Cuenta: Integer;
    implementation
    function Cuenta: Integer;
    var
      C: TCosa;
      E: UB.Estado;
    begin
      C := TCosa.Create;
      E := UB.Estado(1);
      C.Estado := E;
      Result := Ord(C.Estado) + Ord(High(UB.Estado));
    end;
    end.
    ''');
  Caso('c14/miem_t', 'App/UA.pas', 'Estado = (Parado', 'Estado', 'Marcha');
  Caso('c14/miem_a', 'App/UB.pas', 'Estado = UA.Estado', 'Estado', 'Marcha');
  Caso('c14/miem_p', 'App/UM.pas', 'property Estado', 'Estado', 'Marcha');
  // el alias escrito con una directiva o un comentario en medio, y en dos lineas
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
      public
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = {$IFDEF NUNCA}Integer{$ELSE}UA.TPieza{$ENDIF};
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    function Cuenta: Integer;
    implementation
    uses UB;
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Caso('c14/raro_a', 'App/UB.pas', 'TPieza = {$IFDEF', 'TPieza', 'TFicha');
  Caso('c14/raro_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  // el alias LOCAL que desambigua: la unidad usa UA y UZ, las dos con un record TPieza; sin el alias, TPieza es el de UZ
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UZ in 'UZ.pas',
      UL in 'UL.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = record
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UZ.pas', '''
    unit UZ;
    interface
    type
      TPieza = record
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 9;
    end;
    end.
    ''');
  F('App/UL.pas', '''
    unit UL;
    interface
    function Cuenta: Integer;
    implementation
    uses UA, UZ;
    function Cuenta: Integer;
    type
      TPieza = UA.TPieza;
    var
      X: TPieza;
    begin
      Result := X.Vale;
    end;
    end.
    ''');
  Caso('c14/local_z', 'App/UL.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  Proyecto;
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
        class function Clase: Integer; static;
      end;
    implementation
    class function TPieza.Clase: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UZ.pas', '''
    unit UZ;
    interface
    type
      TPieza = class
        class function Clase: Integer; static;
      end;
    implementation
    class function TPieza.Clase: Integer;
    begin
      Result := 9;
    end;
    end.
    ''');
  F('App/UL.pas', '''
    unit UL;
    interface
    function Cuenta: Integer;
    implementation
    uses UA, UZ;
    function Cuenta: Integer;
    type
      TPieza = UA.TPieza;
    var
      X: TPieza;
    begin
      X := nil;
      Result := X.Clase + TPieza.Clase;
    end;
    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c14/local_y', 'App/UL.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  // un metodo generico con un parametro por defecto tras un tipo generico: '<T>(... IComparer<T> = nil)'
  // (DeclaraConIgual)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UG in 'UG.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UG.pas', '''
    unit UG;
    interface
    uses System.SysUtils;
    type
      TCosa = class
      public
        function Cuenta<T>(const Datos: TArray<T> = nil): Integer;
      end;
    function Cuenta: Integer;
    implementation
    function TCosa.Cuenta<T>(const Datos: TArray<T>): Integer;
    begin
      Result := Length(Datos) + 5;
    end;
    function Cuenta: Integer;
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      Result := C.Cuenta<Integer>([1, 2]) + C.Cuenta<string>;
    end;
    end.
    ''');
  Caso('c14/genpar', 'App/UG.pas', 'function Cuenta<T>(const', 'Cuenta', 'Total');
  // ...y una rutina generica suelta no existe en Delphi; el mismo metodo SIN el valor por defecto, de control
  Proyecto;
  F('App/UG.pas', '''
    unit UG;
    interface
    uses System.SysUtils;
    type
      TCosa = class
      public
        function Cuenta<T>(const Datos: TArray<T>): Integer;
      end;
    function Cuenta: Integer;
    implementation
    function TCosa.Cuenta<T>(const Datos: TArray<T>): Integer;
    begin
      Result := Length(Datos) + 5;
    end;
    function Cuenta: Integer;
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      Result := C.Cuenta<Integer>([1, 2]) + C.Cuenta<string>(nil);
    end;
    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c14/genpar0', 'App/UG.pas', 'function Cuenta<T>(const', 'Cuenta', 'Total');
  // una clase con forward, y su declaracion entera en una linea que la nombra otra vez
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UN in 'UN.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UN.pas', '''
    unit UN;
    interface
    type
      TNodo = class;
      TEnlace = record
        Sig: TNodo;
      end;
      TNodo = class(TObject) public Hijo: TNodo; function Vale: Integer; end;
    function Cuenta: Integer;
    implementation
    function TNodo.Vale: Integer;
    begin
      Result := 4;
    end;
    function Cuenta: Integer;
    var
      N: TNodo;
      E: TEnlace;
    begin
      N := TNodo.Create;
      N.Hijo := TNodo.Create;
      E.Sig := N.Hijo;
      Result := N.Vale + E.Sig.Vale;
    end;
    end.
    ''');
  Caso('c14/fw_entera', 'App/UN.pas', 'TNodo = class(TObject)', 'TNodo', 'TRama');
  Caso('c14/fw_forward', 'App/UN.pas', 'TNodo = class;', 'TNodo', 'TRama');
  // un METODO y una FUNCION que se llaman como su tipo (function Estado: Estado)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UM in 'UM.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      Estado = (Parado, Activo);
    implementation

    end.
    ''');
  F('App/UM.pas', '''
    unit UM;
    interface
    uses UA;
    type
      TCosa = class
      public
        function Estado: Estado;
      end;
    function Cuenta: Integer;
    implementation
    function TCosa.Estado: Estado;
    begin
      Result := Activo;
    end;
    function Cuenta: Integer;
    var
      C: TCosa;
      E: UA.Estado;
    begin
      C := TCosa.Create;
      E := C.Estado;
      Result := Ord(E) + Ord(C.Estado);
    end;
    end.
    ''');
  Caso('c14/met_tipo', 'App/UM.pas', '    function Estado: Estado;', 'Estado', 'Marcha');
  // un alias DENTRO de una clase, nombrado desde fuera con su clase delante
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UN in 'UN.pas';
    var
      Pz: TPieza;
      Q: TFuera.TPieza;
    begin
      Pz := TPieza.Create;
      Q := TFuera.TPieza.Create;
      Writeln(Pz.Vale + Q.Vale + TFuera.Create.Haz);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
      public
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UN.pas', '''
    unit UN;
    interface
    uses UA;
    type
      TFuera = class
      public
        type
          TPieza = UA.TPieza;
      public
        function Haz: Integer;
      end;
    implementation
    function TFuera.Haz: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      Result := X.Vale;
      X.Free;
    end;
    end.
    ''');
  Caso('c14/anid2_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Caso('c14/anid2_a', 'App/UN.pas', 'TPieza = UA.TPieza', 'TPieza', 'TFicha');
  // una constante que re-exporta otra con su nombre, y un enumerado con el suyo
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    begin
      Writeln(UA.Tope + Cuenta + Ord(UA.Rojo));
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TColor = (Verde, Rojo);
    const
      Tope = 10;
    implementation

    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    const
      Tope = UA.Tope;
      Rojo = UA.Rojo;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    function Cuenta: Integer;
    implementation
    uses UB;
    function Cuenta: Integer;
    begin
      Result := Tope + Ord(Rojo);
    end;
    end.
    ''');
  Caso('c14/kalias_e', 'App/UA.pas', 'TColor = (Verde, Rojo)', 'Rojo', 'Carmin');
  Caso('c14/kalias_b', 'App/UB.pas', 'Rojo = UA.Rojo', 'Rojo', 'Carmin');
  // una comparacion 'Nombre = Otro.Nombre' en una fila que el motor no resuelve (dentro de un with sobre una generica)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UG in 'UG.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UG.pas', '''
    unit UG;
    interface
    uses System.SysUtils;
    type
      TCosa = class
      public
        function Cuenta<T>(const Datos: TArray<T> = nil): Integer;
      end;
    function Cuenta: Integer;
    implementation
    function TCosa.Cuenta<T>(const Datos: TArray<T>): Integer;
    begin
      Result := Length(Datos) + 5;
    end;
    function Cuenta: Integer;
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      Result := C.Cuenta<Integer>([1, 2]) + C.Cuenta<string>;
    end;
    end.
    ''');
  Caso('c14/genpar_i', 'App/UG.pas', 'function TCosa.Cuenta<T>', 'Cuenta', 'Total');
  Proyecto;
  F('App/UG.pas', '''
    unit UG;
    interface
    uses System.SysUtils;
    type
      TCosa = class
      public
        function Cuenta<T>(const Datos: TArray<T>): Integer;
      end;
    function Cuenta: Integer;
    implementation
    function TCosa.Cuenta<T>(const Datos: TArray<T>): Integer;
    begin
      Result := Length(Datos) + 5;
    end;
    function Cuenta: Integer;
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      Result := C.Cuenta<Integer>([1, 2]) + C.Cuenta<string>(nil);
    end;
    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c14/genpar0_i', 'App/UG.pas', 'function TCosa.Cuenta<T>', 'Cuenta', 'Total');
  // la forward corriente: la declaracion entera en varias lineas (no se nombra otra vez en la suya)
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UN in 'UN.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UN.pas', '''
    unit UN;
    interface
    type
      TNodo = class;
      TEnlace = record
        Sig: TNodo;
      end;
      TNodo = class(TObject)
      public
        Hijo: TNodo;
        function Vale: Integer;
      end;
    function Cuenta: Integer;
    implementation
    function TNodo.Vale: Integer;
    begin
      Result := 4;
    end;
    function Cuenta: Integer;
    var
      N: TNodo;
      E: TEnlace;
    begin
      N := TNodo.Create;
      N.Hijo := TNodo.Create;
      E.Sig := N.Hijo;
      Result := N.Vale + E.Sig.Vale;
    end;
    end.
    ''');
  Caso('c14/fwn_entera', 'App/UN.pas', 'TNodo = class(TObject)', 'TNodo', 'TRama');
  Caso('c14/fwn_forward', 'App/UN.pas', 'TNodo = class;', 'TNodo', 'TRama');
  // una clase que se nombra en su propia cabecera (la forma CRTP: class(TBase<TNodo>)), sin forward
  Proyecto;
  F('App/UN.pas', '''
    unit UN;
    interface
    type
      TBase<T: class> = class
      public
        Otro: T;
      end;
      TNodo = class(TBase<TNodo>)
      public
        function Vale: Integer;
      end;
    function Cuenta: Integer;
    implementation
    function TNodo.Vale: Integer;
    begin
      Result := 4;
    end;
    function Cuenta: Integer;
    var
      N: TNodo;
    begin
      N := TNodo.Create;
      N.Otro := TNodo.Create;
      Result := N.Vale + N.Otro.Vale;
    end;
    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c14/crtp', 'App/UN.pas', 'TNodo = class(TBase<TNodo>)', 'TNodo', 'TRama');
  Caso('c14/crtp_uso', 'App/UN.pas', '  N: TNodo;', 'TNodo', 'TRama');
  // ...y con forward (lo corriente cuando dos clases se nombran entre si), la entera en varias lineas
  Proyecto;
  F('App/UN.pas', '''
    unit UN;
    interface
    type
      TNodo = class;
      TPar = record
        Uno: TNodo;
      end;
      TBase<T: class> = class
      public
        Otro: T;
      end;
      TNodo = class(TBase<TNodo>)
      public
        function Vale: Integer;
      end;
    function Cuenta: Integer;
    implementation
    function TNodo.Vale: Integer;
    begin
      Result := 4;
    end;
    function Cuenta: Integer;
    var
      N: TNodo;
    begin
      N := TNodo.Create;
      N.Otro := TNodo.Create;
      Result := N.Vale + N.Otro.Vale;
    end;
    end.
    ''');
  Igual(['App/P.dpr']);
  Caso('c14/fw_crtp', 'App/UN.pas', 'TNodo = class(TBase<TNodo>)', 'TNodo', 'TRama');
  Caso('c14/fw_crtp_uso', 'App/UN.pas', '  N: TNodo;', 'TNodo', 'TRama');
end;

procedure C15;
begin
  // El alias homonimo, en mas formas: con comentarios y en dos lineas, de un tipo de Delphi, de una generica cerrada, en
  // cadena, y lo que se le parece y no lo es (class(UA.TPieza), type UA.TPieza).
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + Cuenta(Pz));
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
      public
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = UA.TPieza;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    uses UB;
    type
      THija = class(TPieza)
        F: TPieza;
      end;
    function Cuenta(P: TPieza): Integer;
    implementation
    function Cuenta(P: TPieza): Integer;
    var
      X: TPieza;
      Y: UB.TPieza;
    begin
      X := TPieza.Create;
      Y := UB.TPieza(X);
      Result := Y.Vale + Ord(P is TPieza);
      X.Free;
    end;
    end.
    ''');
  Caso('c15/ricas_a', 'App/UB.pas', 'TPieza = ', 'TPieza', 'TFicha');
  Caso('c15/ricas_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  // el alias en dos lineas y con un comentario
  Proyecto;
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = // la de UA
        {fachada} UA.TPieza;
    implementation

    end.
    ''');
  Igual(['App/P.dpr', 'App/UA.pas', 'App/UC.pas']);
  Caso('c15/partido_a', 'App/UB.pas', 'TPieza = ', 'TPieza', 'TFicha');
  Caso('c15/partido_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  // de un tipo de Delphi
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface

    implementation

    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses System.Classes;
    type
      TStringList = System.Classes.TStringList;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    uses UB;
    function Cuenta: Integer;
    implementation
    function Cuenta: Integer;
    var
      L: TStringList;
    begin
      L := TStringList.Create;
      L.Add('a');
      Result := L.Count;
      L.Free;
    end;
    end.
    ''');
  Caso('c15/rtl_a', 'App/UB.pas', 'TStringList = ', 'TStringList', 'TFicha');
  // de una generica cerrada
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    var
      Pz: UA.TPieza<string>;
    begin
      Pz := UA.TPieza<string>.Create;
      Pz.V := 'a';
      Writeln(Pz.V, Cuenta);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza<T> = class
      public
        V: T;
      end;
    implementation

    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = UA.TPieza<Integer>;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    uses UB;
    function Cuenta: Integer;
    implementation
    function Cuenta: Integer;
    var
      X: TPieza;
    begin
      X := TPieza.Create;
      X.V := 4;
      Result := X.V;
      X.Free;
    end;
    end.
    ''');
  Caso('c15/gen_a', 'App/UB.pas', 'TPieza = ', 'TPieza', 'TFicha');
  Caso('c15/gen_c', 'App/UA.pas', 'TPieza<T> = class', 'TPieza', 'TFicha');
  // dos fachadas en cadena
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas',
      UD in 'UD.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + Cuenta(Pz) + Otra);
    end.
    ''');
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
      public
        function Vale: Integer;
      end;
    implementation
    function TPieza.Vale: Integer;
    begin
      Result := 7;
    end;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = UA.TPieza;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    uses UB;
    type
      THija = class(TPieza)
        F: TPieza;
      end;
    function Cuenta(P: TPieza): Integer;
    implementation
    function Cuenta(P: TPieza): Integer;
    var
      X: TPieza;
      Y: UB.TPieza;
    begin
      X := TPieza.Create;
      Y := UB.TPieza(X);
      Result := Y.Vale + Ord(P is TPieza);
      X.Free;
    end;
    end.
    ''');
  F('App/UD.pas', '''
    unit UD;
    interface
    uses UB;
    type
      TPieza = UB.TPieza;
    function Otra: Integer;
    implementation
    function Otra: Integer;
    var
      Z: TPieza;
    begin
      Z := TPieza.Create;
      Result := Z.Vale;
      Z.Free;
    end;
    end.
    ''');
  Caso('c15/cadena_a', 'App/UB.pas', 'TPieza = ', 'TPieza', 'TFicha');
  Caso('c15/cadena_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Caso('c15/cadena_d', 'App/UD.pas', 'TPieza = ', 'TPieza', 'TFicha');
  // una clase que HEREDA de la homonima (interposer): NO es un alias, y dcc si las distingue
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    var
      Pz: UA.TPieza;
      Pb: UB.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Pb := UB.TPieza.Create;
      Writeln(Pz.Vale + Cuenta(Pb));
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = class(UA.TPieza)
      end;
    implementation

    end.
    ''');
  Igual(['App/UA.pas', 'App/UC.pas']);
  Caso('c15/hereda_a', 'App/UB.pas', 'TPieza = ', 'TPieza', 'TFicha');
  Caso('c15/hereda_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + Cuenta(nil));
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = type UA.TPieza;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    uses UB;
    function Cuenta(P: TPieza): Integer;
    implementation
    function Cuenta(P: TPieza): Integer;
    var
      X: TPieza;
    begin
      X := P;
      Result := Ord(X = nil);
    end;
    end.
    ''');
  Igual(['App/UA.pas']);
  Caso('c15/tipo_a', 'App/UB.pas', 'TPieza = ', 'TPieza', 'TFicha');
  Caso('c15/tipo_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  // el alias que solo se usa en DECLARACIONES: dcc no apunta ni donde se declara
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    var
      Pz: UA.TPieza;
    begin
      Pz := UA.TPieza.Create;
      Writeln(Pz.Vale + Cuenta(Pz));
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    uses UA;
    type
      TPieza = UA.TPieza;
    implementation

    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    uses UB;
    type
      TCaja = record
        F: TPieza;
      end;
    function Cuenta(P: TPieza): Integer;
    implementation
    function Cuenta(P: TPieza): Integer;
    var
      X: TPieza;
      Y: UB.TPieza;
    begin
      X := P;
      Y := X;
      Result := Y.Vale;
    end;
    end.
    ''');
  Igual(['App/UA.pas']);
  Caso('c15/soltipo_a', 'App/UB.pas', 'TPieza = ', 'TPieza', 'TFicha');
  Caso('c15/soltipo_c', 'App/UA.pas', 'TPieza = class', 'TPieza', 'TFicha');
  Proyecto;
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UEst in 'UEst.pas';
    var
      M: TMotor;
      E: Estado;
    begin
      M := TMotor.Create;
      E := Andando;
      M.Estado := E;
      Writeln(Ord(M.Estado));
    end.
    ''');
  F('App/UEst.pas', '''
    unit UEst;
    interface
    type
      Estado = (Parado, Andando);
      TMotor = class
      private
        FEstado: Estado;
      public
        property Estado: Estado read FEstado write FEstado;
      end;
    implementation

    end.
    ''');
  Caso('c15/tipo_igual', 'App/UEst.pas', '    property Estado', 'Estado', 'Marcha');
  Caso('c15/tipo_igual_t', 'App/UEst.pas', '  Estado = (', 'Estado', 'Marcha');
end;

procedure C16;
begin
  // Formas de resolver un nombre que no estaban en la matriz del motor ni aqui: identificadores con &, unidades que se
  // tapan entre la interfaz y la implementacion, propiedades de una generica, ayudantes de un alias, modificadores de
  // una propiedad, enumerados anidados, metodos como valor. Los TITULOS salieron de las pruebas de un analizador de
  // Delphi de codigo abierto (SonarDelphi); el codigo es nuestro.
  // identificadores con &
  Proyecto;
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TCosa = class
        &Type: Integer;
        function &Begin: Integer;
      end;
    implementation
    function TCosa.&Begin: Integer;
    begin
      Result := &Type + Self.&Type;
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas';
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      C.&Type := 3;
      Writeln(C.&Begin + C.&Type);
    end.
    ''');
  Caso('c16/amp_campo', 'App/UA.pas', '    &Type: Integer', 'Type', 'Nuevo');
  Caso('c16/amp_metodo', 'App/UA.pas', 'function &Begin: Integer;', 'Begin', 'Nuevo');
  Caso('c16/amp_campo_uso', 'App/P.dpr', 'C.&Type := 3', 'Type', 'Nuevo');
  // la unidad de la implementacion tapa a la de la interfaz
  Proyecto;
  F('App/UA.pas', '''
    unit UA;
    interface
    type
      TPieza = class
        class function Vale: Integer;
      end;
    implementation
    class function TPieza.Vale: Integer;
    begin
      Result := 1;
    end;
    end.
    ''');
  F('App/UB.pas', '''
    unit UB;
    interface
    type
      TPieza = class
        class function Vale: Integer;
      end;
    implementation
    class function TPieza.Vale: Integer;
    begin
      Result := 2;
    end;
    end.
    ''');
  F('App/UC.pas', '''
    unit UC;
    interface
    uses UA;
    type
      TRef = class of TPieza;
    function Cuenta(R: TRef): Integer;
    implementation
    uses UB;
    function Cuenta(R: TRef): Integer;
    begin
      Result := R.Vale * 10 + TPieza.Vale;
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UB in 'UB.pas',
      UC in 'UC.pas';
    begin
      Writeln(Cuenta(UA.TPieza));
    end.
    ''');
  Caso('c16/tapa_impl_a', 'App/UA.pas', 'TPieza = class', 'TPieza', 'Nuevo');
  Caso('c16/tapa_impl_b', 'App/UB.pas', 'TPieza = class', 'TPieza', 'Nuevo');
  // un tipo propio tapa al importado
  Proyecto;
  F('App/UD.pas', '''
    unit UD;
    interface
    uses UA;
    type
      TPieza = class
        class function Vale: Integer;
      end;
    function Cuenta: Integer;
    implementation
    class function TPieza.Vale: Integer;
    begin
      Result := 5;
    end;
    function Cuenta: Integer;
    begin
      Result := TPieza.Vale * 10 + UA.TPieza.Vale;
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UA in 'UA.pas',
      UD in 'UD.pas';
    begin
      Writeln(Cuenta);
    end.
    ''');
  Igual(['App/UA.pas']);
  Caso('c16/tapa_propio_a', 'App/UA.pas', 'TPieza = class', 'TPieza', 'Nuevo');
  Caso('c16/tapa_propio_d', 'App/UD.pas', 'TPieza = class', 'TPieza', 'Nuevo');
  // inherited con su nombre y sin el, y por una referencia de clase
  Proyecto;
  F('App/UE.pas', '''
    unit UE;
    interface
    type
      TBase = class
        constructor Crea(A: Integer); virtual;
        function Pinta: Integer; virtual;
      end;
      TBaseClase = class of TBase;
      THija = class(TBase)
        constructor Crea(A: Integer); override;
        function Pinta: Integer; override;
      end;
    implementation
    var
      G: Integer;
    constructor TBase.Crea(A: Integer);
    begin
      G := A;
    end;
    function TBase.Pinta: Integer;
    begin
      Result := G;
    end;
    constructor THija.Crea(A: Integer);
    begin
      inherited Crea(A + 1);
    end;
    function THija.Pinta: Integer;
    begin
      Result := inherited Pinta * 2;
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UE in 'UE.pas';
    var
      K: TBaseClase;
    begin
      K := THija;
      Writeln(K.Crea(3).Pinta);
    end.
    ''');
  Caso('c16/heredado', 'App/UE.pas', 'function Pinta: Integer; virtual', 'Pinta', 'Nuevo');
  Caso('c16/constructor_virtual', 'App/UE.pas', 'constructor Crea(A: Integer); virtual', 'Crea', 'Nuevo');
  Caso('c16/metaclase', 'App/UE.pas', 'TBase = class', 'TBase', 'Nuevo');
  // propiedades de una generica
  Proyecto;
  F('App/UF.pas', '''
    unit UF;
    interface
    type
      TCaja<T> = class
      private
        FV: T;
        function Lee(I: Integer): T;
      public
        property Valor: T read FV write FV;
        property Cosas[I: Integer]: T read Lee; default;
      end;
    implementation
    function TCaja<T>.Lee(I: Integer): T;
    begin
      Result := FV;
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UF in 'UF.pas';
    var
      C: TCaja<Integer>;
      S: TCaja<string>;
    begin
      C := TCaja<Integer>.Create;
      S := TCaja<string>.Create;
      C.Valor := 4;
      S.Valor := 'x';
      Writeln(S.Valor, C.Valor + C[0] + C.Cosas[1]);
    end.
    ''');
  Caso('c16/gen_prop', 'App/UF.pas', 'property Valor', 'Valor', 'Nuevo');
  Caso('c16/gen_defecto', 'App/UF.pas', 'property Cosas', 'Cosas', 'Nuevo');
  Caso('c16/gen_lector', 'App/UF.pas', 'function Lee', 'Lee', 'Nuevo');
  Caso('c16/gen_clase', 'App/UF.pas', 'TCaja<T> = class', 'TCaja', 'Nuevo');
  // ayudante de un alias
  Proyecto;
  F('App/UG.pas', '''
    unit UG;
    interface
    type
      TNum = Integer;
      TAyuda = record helper for TNum
        function Doble: TNum;
      end;
    implementation
    function TAyuda.Doble: TNum;
    begin
      Result := Self * 2;
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UG in 'UG.pas';
    var
      N: TNum;
    begin
      N := 4;
      Writeln(N.Doble + (N + 1).Doble);
    end.
    ''');
  Caso('c16/ayuda_metodo', 'App/UG.pas', 'function Doble: TNum;', 'Doble', 'Nuevo');
  Caso('c16/ayuda_alias', 'App/UG.pas', 'TNum = Integer', 'TNum', 'Nuevo');
  Caso('c16/ayuda_tipo', 'App/UG.pas', 'TAyuda = record', 'TAyuda', 'Nuevo');
  // los modificadores de una propiedad
  Proyecto;
  F('App/UH.pas', '''
    unit UH;
    interface
    type
      TCosa = class
      private
        FA: array[0..1] of Integer;
        FT: Integer;
        function Lee(K: Integer): Integer;
        procedure Pon(K: Integer; V: Integer);
        function Guarda: Boolean;
      published
        property Uno: Integer index 0 read Lee write Pon default 3;
        property Dos: Integer index 1 read Lee write Pon;
        property Tres: Integer read FT write FT stored Guarda;
      end;
    implementation
    function TCosa.Lee(K: Integer): Integer;
    begin
      Result := FA[K];
    end;
    procedure TCosa.Pon(K: Integer; V: Integer);
    begin
      FA[K] := V;
    end;
    function TCosa.Guarda: Boolean;
    begin
      Result := True;
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UH in 'UH.pas';
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      C.Uno := 2;
      C.Dos := 5;
      Writeln(C.Uno + C.Dos);
    end.
    ''');
  Caso('c16/prop_stored', 'App/UH.pas', 'function Guarda: Boolean;', 'Guarda', 'Nuevo');
  Caso('c16/prop_lector', 'App/UH.pas', 'function Lee(K', 'Lee', 'Nuevo');
  Caso('c16/prop_escritor', 'App/UH.pas', 'procedure Pon(K', 'Pon', 'Nuevo');
  // enumerado anidado, con y sin SCOPEDENUMS
  Proyecto;
  F('App/UI.pas', '''
    unit UI;
    interface
    type
      TCosa = class
      public type
        TModo = (Alto, Bajo);
        {$SCOPEDENUMS ON}
        TOtro = (Alto, Bajo);
        {$SCOPEDENUMS OFF}
      public
        M: TModo;
        O: TOtro;
      end;
    implementation

    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UI in 'UI.pas';
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      C.M := TCosa.TModo.Bajo;
      C.O := TCosa.TOtro.Bajo;
      if C.M = TCosa.TModo.Bajo then
        Writeln(Ord(C.O) + Ord(C.M));
    end.
    ''');
  Caso('c16/enum_anidado', 'App/UI.pas', 'TModo = (', 'Bajo', 'Nuevo');
  Caso('c16/enum_scoped', 'App/UI.pas', 'TOtro = (', 'Bajo', 'Nuevo');
  Caso('c16/enum_anidado_uso', 'App/P.dpr', 'C.M := TCosa.TModo.Bajo', 'Bajo', 'Nuevo');
  Caso('c16/enum_scoped_uso', 'App/P.dpr', 'C.O := TCosa.TOtro.Bajo', 'Bajo', 'Nuevo');
  // un metodo como valor, y con una rutina global de su nombre
  Proyecto;
  F('App/UJ.pas', '''
    unit UJ;
    interface
    type
      TFun = function(A: Integer): Integer of object;
      TCosa = class
        function Suma(A: Integer): Integer;
        function Usa: Integer;
      end;
    function Suma(A: Integer): Integer;
    implementation
    function Suma(A: Integer): Integer;
    begin
      Result := A + 100;
    end;
    function TCosa.Suma(A: Integer): Integer;
    begin
      Result := A + 1;
    end;
    function TCosa.Usa: Integer;
    var
      F: TFun;
    begin
      F := Suma;
      Result := F(1) + UJ.Suma(1) + Suma(2);
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UJ in 'UJ.pas';
    var
      C: TCosa;
    begin
      C := TCosa.Create;
      Writeln(C.Usa + Suma(3));
    end.
    ''');
  Caso('c16/metodo_valor', 'App/UJ.pas', '    function Suma', 'Suma', 'Nuevo');
  Caso('c16/global_valor', 'App/UJ.pas', 'function Suma(A: Integer): Integer;', 'Suma', 'Nuevo');
  // atributos en capas, usados en su forma corta ([Marca]): el rename no los cambia, la clase los pierde y el programa
  // los cuenta. DICHO
  Proyecto;
  F('App/UK.pas', '''
    unit UK;
    interface
    type
      MarcaAttribute = class(TCustomAttribute)
        constructor Create(A: Integer = 0);
      end;
      OtraAttribute = class(TCustomAttribute)
      end;
      [Marca, Otra]
      [Marca(2)]
      TCosa = class
        [Marca(3)] F: Integer;
      end;
    function Cuantos: Integer;
    implementation
    uses System.Rtti;
    constructor MarcaAttribute.Create(A: Integer);
    begin
    end;
    function Cuantos: Integer;
    begin
      Result := Length(TRttiContext.Create.GetType(TCosa).GetAttributes);
    end;
    end.
    ''');
  F('App/P.dpr', '''
    program P;
    {$APPTYPE CONSOLE}
    uses
      UK in 'UK.pas';
    begin
      Writeln(Cuantos);
    end.
    ''');
  Caso('c16/atributo_capas', 'App/UK.pas', 'MarcaAttribute = class', 'MarcaAttribute', 'SelloAttribute');
end;

initialization
  Casos([C9, C10, C11, C12, C13, C14, C15, C16]);

end.
