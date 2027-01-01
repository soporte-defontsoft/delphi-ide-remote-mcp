unit Bat.PaquetesDelMotor138;

{ Los paquetes con que compila un proyecto llegan al motor (-LU), 1.38, 24-dic-2026.

  David: "no hemos conseguido el 100%, por que?". En los paquetes de diseno de los ejemplos del IDE, delphi_diagnostics daba
  hasta 75 errores que dcc no da ("F2063 Could not compile used unit 'ToolsAPI'"), y definition, references y hover callaban
  en los cuerpos de sus unidades. No era el motor: no le dabamos los requires del .dpk. Medido a pelo: sin la opcion calla
  aunque se espere 12 s, y con ella contesta a la primera. La hermana de test_motor_salida_1231 (-NU).

    P1 los ajustes fabricados de un paquete llevan en -LU los requires de su .dpk (ROJA contra la 1.37.0)
    P2 diagnostics de una unidad que usa DesignIntf (solo viene en designide): sin errores (ROJA: F2063 y E2003)
    P3 ...y el compilador lo confirma: el paquete compila
    P4 definition dentro del cuerpo, en la PRIMERA llamada de un servidor recien arrancado
    P5 control: un error de verdad en esa unidad se sigue diciendo
    P6 control: los ajustes de un programa que no usa paquetes en ejecucion no llevan la opcion
    P7 los de uno que si (UsePackages), los suyos, y solo nombres: un trozo que no lo es no llega a la linea del motor
    P8 cada nivel del nombre de una unidad con puntos se declara en su cabecera
    U1 symbols de una unidad que ningun proyecto compila contesta (ROJA: -32603, y a la segunda el motor se caia): recibe
       los ajustes de una sin proyecto. Que nadie la compila se dice igual (LSP-021)
    U2 ...y definition de algo de la RTL desde ella (ROJA)
    U3 la posicion justo detras de un nombre es ese nombre (ROJA: salia el primero de la linea)
    U4 control: diagnostics de ella se niega como siempre
    U5 rename de algo de su interface: desde la 1.38 se renombra en su carpeta y lo DICE (RENAME-040 es un aviso; se
       negaba): solo se mira su carpeta, y quien lo use desde
       otra no se ve (RENAME-040)
    U7 references lo dice (LSP-064), aunque no quede nada sin verificar
    U8 lo que aconsejan: la unidad en el search path de un proyecto, y el rename cambia el uso de otra carpeta y compila
    U6 ...y el de una variable de una rutina, que no sale de ella, se aplica (ROJA: LSP-003)

  De tests\python\test_paquetes_del_motor_138.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  FUENTE = '''
    unit UEditores;

    interface

    uses
      System.Classes, DesignIntf, DesignEditors;

    type
      TNombreProperty = class(TStringProperty)
      public
        function GetAttributes: TPropertyAttributes; override;
      end;

    procedure Register;

    implementation

    function TNombreProperty.GetAttributes: TPropertyAttributes;
    begin
      Result := inherited GetAttributes + [paValueList];
    end;

    procedure Register;
    begin
      RegisterPropertyEditor(TypeInfo(string), TComponent, 'Name', TNombreProperty);
    end;

    end.

    ''';
  SUELTA = '''
    unit USola;

    interface

    uses
      System.SysUtils, System.Classes;

    function Une(const A: TArray<string>): string; overload;
    function Une(const A: string): string; overload;
    function Cuenta: Integer;

    implementation

    function Cuenta: Integer;
    begin
      Result := 1;
    end;

    function Une(const A: TArray<string>): string;
    begin
      Result := string.Join(',', A);
    end;

    function Une(const A: string): string;
    begin
      var L := TStringList.Create;
      L.Text := A;
      Result := Une(L.ToStringArray) + IntToStr(L.Count);
    end;

    end.

    ''';

type
  TPaquetesDelMotor138 = class(TPrueba)
  strict private
    Appdata: string;
    Unidad: string;
    function Servidor: TCliente;
    procedure Guarda(const ElTexto: string);
    function PaquetesDe(const Principal: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TPaquetesDelMotor138.Servidor: TCliente;
begin
  Result := Arranca(['LOCALAPPDATA=' + Appdata], 300);
end;

procedure TPaquetesDelMotor138.Guarda(const ElTexto: string);
begin
  EscribeDos(Unidad, ElTexto);
end;

function TPaquetesDelMotor138.PaquetesDe(const Principal: string): TArray<string>;
begin
  var F := AjustesFabricados(Principal, Appdata);
  var M: TMatch;
  if F <> '' then
    M := TRegEx.Match(TJson.Cargado(SinMarca(TextoUtf8(F))).Debe('settings').Debe('dccOptions').Txt, '(?:^|\s)-LU(\S*)')
  else
    M := Default(TMatch);
  if M.Success then
    Result := M.Groups[1].Value.ToLower.Split([';'])
  else
    Result := nil;
end;

procedure TPaquetesDelMotor138.Mide;
var
  C: Integer;
begin
  Appdata := Base + '\appdata';
  var D := Jaula + '\dis';
  var Dproj := D + '\Disenio.dproj';
  Unidad := D + '\UEditores.pas';
  var LS := FUENTE.Split([#10]);
  // dos sobrecargas que solo difieren en TArray<string>: sin NINGUNOS ajustes el motor revienta con ella (-32603)
  Servidor;
  var R := Llama('delphi_create', ['kind', 'project-package', 'name', 'Disenio', 'dir', D]);
  var A := Llama('delphi_config', ['command', 'set-active', 'project', Dproj, 'platform', 'Win32']);
  var Q := Llama('delphi_config', ['command', 'add-requires', 'project', Dproj, 'requires', 'designide']);
  Guarda(FUENTE);
  var U := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', Unidad]);
  var Dpk := TextoUtf8(D + '\Disenio.dpk');
  Check('fixture: un paquete de diseno en Win32, con designide en su requires y la unidad', Dpk.Contains('designide') and
    Dpk.Contains('UEditores'), Dice([Copy(R, 1, 160), Copy(A, 1, 160), Copy(Q, 1, 160), Copy(U, 1, 160)]));
  Servidor;
  var L := IndiceDe(LS, function(const X: string): Boolean
begin
  Result := X.Contains('RegisterPropertyEditor');
end);
  R := Llama('delphi_definition', ['path', Unidad, 'line', L, 'character', LS[L].IndexOf('TNombreProperty')]);
  var J := TJson.De(R);
  Check('P4 definition en un cuerpo, la primera llamada de todas',
    (J['line0'].Num = IndiceDe(LS, function(const X: string): Boolean
begin
  Result := X.Contains('class(TString');
end)) and (J['name'].Txt = 'TNombreProperty'), Copy(R, 1, 400));
  var P := PaquetesDe(D + '\Disenio.dpk');
  Check('P1 los ajustes del motor llevan los requires del paquete', (P <> nil) and
    (Menos(['rtl', 'designide'], Menos(P, nil)) = nil), Junta(P));
  R := Llama('delphi_diagnostics', ['path', Unidad]);
  J := TJson.De(R);
  Check('P2 diagnostics de una unidad que usa DesignIntf: sin errores', J['ok'].Si and (J['errors'].Num = 0), Copy(R, 1, 500));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32', 'config', 'Debug']);
  Check('P3 ...y el compilador lo confirma', TJson.De(R)['success'].Si, Copy(R, 1, 500));
  Guarda(FUENTE.Replace('[paValueList]', '[paNoExiste]'));
  R := Llama('delphi_diagnostics', ['path', Unidad]);
  J := TJson.De(R);
  Check('P5 control: un error de verdad se dice', (J['errors'].Num > 0) and R.Contains('paNoExiste') and
    not R.Contains('F2063'), Copy(R, 1, 500));
  var D2 := Jaula + '\prog';
  var P2 := D2 + '\Prog.dproj';
  R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Prog', 'dir', D2]);
  var Forma := LosQue(Nombres(D2), function(const X: string): Boolean
begin
  Result := X.ToLower.EndsWith('.pas');
end)[0];
  Llama('delphi_diagnostics', ['path', D2 + '\' + Forma]);
  Check('P6 control: un programa sin paquetes en ejecucion, sin la opcion',
    (AjustesFabricados(D2 + '\Prog.dpr', Appdata) <> '') and (PaquetesDe(D2 + '\Prog.dpr') = nil),
    Junta(PaquetesDe(D2 + '\Prog.dpr')));
  var X := TextoUtf8(P2);
  var N := StringReplace(X, '<DCC_ExeOutput>', '<UsePackages>true</UsePackages><DCC_UsePackage>rtl;vcl;mal ' +
      '-UC:\Windows;vclimg</DCC_UsePackage><DCC_ExeOutput>', []);
  Check('fixture: UsePackages en el .dproj', N <> X);
  EscribeCrudo(P2, #$EF#$BB#$BF + AUtf8(N));
  Llama('delphi_diagnostics', ['path', D2 + '\' + Forma]);
  P := PaquetesDe(D2 + '\Prog.dpr');
  Check('P7 los de uno que los usa, y solo nombres', Iguales(P, ['rtl', 'vcl', 'vclimg']), Junta(P));
  // el nombre de una unidad con puntos, en su cabecera: hover conoce el primer nivel si hay otra que lo lleva, y definition
  // decia "aun indexa" (LSP-025)
  EscribeCrudo(P2, #$EF#$BB#$BF + AUtf8(X));
  for var Una in ['Mi.Uno', 'Mi.Dos'] do
  begin
    EscribeDos(D2 + '\' + Una + '.pas', Format('unit %s;'#10#10'interface'#10#10'const'#10'  C = ' +
        '1;'#10#10'implementation'#10#10'end.'#10, [Una]));
    Llama('delphi_config', ['command', 'add-unit', 'project', P2, 'path', D2 + '\' + Una + '.pas']);
  end;
  var Da: TArray<string> := nil;
  for C in [6, 9] do
  begin
    J := TJson.De(Llama('delphi_definition', ['path', D2 + '\Mi.Dos.pas', 'line', 0, 'character', C]));
    Da := Da + [Junta([J['name'].Txt, J['line0'].Txt, J['character0'].Txt])];
  end;
  Check('P8 cada nivel del nombre de una unidad con puntos, en su cabecera',
    Iguales(Da, [Junta(['Mi', IntToStr(0), IntToStr(5)]), Junta(['Dos', IntToStr(0), IntToStr(8)])]), Junta(Da));
  // ...y una unidad que ningun proyecto compila
  var D3 := Base + '\suelta';
  CreaCarpeta(D3);
  var U3 := D3 + '\USola.pas';
  EscribeDos(U3, SUELTA);
  Arranca(['DELPHI_MCP_ROOTS=' + D3, 'LOCALAPPDATA=' + Appdata], 300);
  var LS3 := SUELTA.Split([#10]);
  R := Llama('delphi_symbols', ['path', U3]);
  Check('U1 symbols de una unidad sin proyecto, y que nadie la compila se dice', (Veces('Une', R) >= 4) and
    not Es(R, SR_LSP_ERROR_FMT) and Es(R, SN_LSP_NO_SETTINGS_WARNING), Copy(R, 1, 400));
  L := IndiceDe(LS3, function(const X: string): Boolean
begin
  Result := X.Contains('IntToStr');
end);
  // (detras del JSON va la nota de que nadie la compila)
  R := Llama('delphi_definition', ['path', U3, 'line', L, 'character', LS3[L].IndexOf('IntToStr') + 2]);
  J := TJson.De(R.Split([' [LSP-021]'])[0]);
  Check('U2 definition de algo de la RTL desde ella', (J['name'].Txt = 'IntToStr') and
    J['path'].Txt.ToLower.EndsWith('sysutils.pas'), Copy(R, 1, 400));
  C := LS3[L].IndexOf('L.Count');
  R := Llama('delphi_definition', ['path', U3, 'line', L, 'character', C + 1]);
  J := TJson.De(R.Split([' [LSP-021]'])[0]);
  var Lv := IndiceDe(LS3, function(const X: string): Boolean
begin
  Result := X.Contains('var L');
end);
  Check('U3 justo detras de un nombre es ese nombre, no el primero de la linea',
    Iguales([J['name'].Txt, J['line0'].Txt, J['character0'].Txt], ['L', IntToStr(Lv), IntToStr(LS3[Lv].IndexOf('L'))]),
    Copy(R, 1, 400));
  R := Llama('delphi_diagnostics', ['path', U3]);
  Check('U4 control: diagnostics de ella se niega como siempre (LSP-035)', Es(R, SR_LSP_LINT_SIN_AJUSTES_FMT), Copy(R, 1, 300));
  // quien use desde otra carpeta lo que declara no se ve: solo lo local de una rutina
  var G := IndiceDe(LS3, function(const X: string): Boolean
begin
  Result := X.StartsWith('function Cuenta');
end);
  R := Llama('delphi_rename_symbol', ['path', U3, 'line', G, 'character', 10, 'newname', 'Suma']);
  J := TJson.De(R);
  Check('U5 rename de algo de su interface: un fichero suelto se renombra, y dice que solo se ha mirado su carpeta ' +
      '(RENAME-040, un aviso; hasta la 1.37 se negaba)', J['applicable'].Si and
    Es(J['warnings'].Txt, SN_RENAME_SIN_PROYECTO_FMT) and not (J['blockers'].Algo), Copy(R, 1, 700));
  R := Llama('delphi_references', ['path', U3, 'line', G, 'character', 10]);
  J := TJson.De(R);
  Check('U7 references dice que solo ha mirado su carpeta, aunque no quede nada sin verificar',
    J['unverified'].Vacia and Es(J['noProjectNote'].Txt, SN_REFS_SIN_PROYECTO), Copy(R, 1, 700));
  R := Llama('delphi_rename_symbol', ['path', U3, 'line', Lv, 'character', LS3[Lv].IndexOf('L'), 'newname', 'Lineas', 'mode',
    'apply']);
  Check('U6 ...y el de una variable de una rutina se aplica', TJson.De(R)['applied'].Si and (Veces('Lineas', Texto(U3)) = 4),
    Copy(R, 1, 600));
  // lo que aconsejan RENAME-040 y LSP-064: en su proyecto, el uso de la otra carpeta cambia y compila
  var P4 := D3 + '\prg\Lleva.dproj';
  var U4 := D3 + '\otra\UUsa.pas';
  CreaCarpeta(ExtractFileDir(U4));
  EscribeDos(U4, '''
    unit UUsa;

    interface

    function Dos: Integer;

    implementation

    uses
      USola;

    function Dos: Integer;
    begin
      Result := Cuenta + 1;
    end;

    end.

    ''');
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Lleva', 'dir', ExtractFileDir(P4)]);
  Llama('delphi_config', ['command', 'add-unit', 'project', P4, 'path', U4]);
  A := Llama('delphi_config', ['command', 'add-searchpath', 'project', P4, 'path', '..']);
  Check('fixture: un proyecto que lista UUsa y busca en la carpeta de USola',
    TextoUtf8(D3 + '\prg\Lleva.dpr').Contains('UUsa') and
    Junta(Todas(TextoUtf8(P4), '<DCC_UnitSearchPath>([^<]*)')).Contains('..'), Copy(A, 1, 300));
  R := Llama('delphi_rename_symbol', ['path', U3, 'line', G, 'character', 10, 'newname', 'Suma', 'mode', 'apply']);
  var B := Llama('delphi_build', ['project', P4]);
  Check('U8 con ella en el search path de un proyecto se aplica, con el uso de la otra carpeta, y compila',
    TJson.De(R)['applied'].Si and Texto(U4).Contains('Result := Suma + 1') and TJson.De(B)['success'].Si,
    Dice([Copy(R, 1, 500), Copy(B, 1, 300)]));
end;

initialization
  Apunta('paquetes_del_motor_138', 'los paquetes del motor 1.38', TPaquetesDelMotor138);

end.
