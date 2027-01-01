unit Bat.CfgDelPrincipal138;

{ 1.38: el <fuente principal>.cfg, que el compilador lee en CADA compilacion y la puerta del build no miraba.

  dcc lee `<proyecto>.cfg` junto al fuente principal, tambien con --no-config (que solo quita dccNN.cfg) y tambien
  lanzado por msbuild; el IDE no. Son opciones de compilador que el .dproj no declara: con -U o -I a una carpeta de
  fuera de las raices compilaba fuentes de alli (y su error citaba su contenido), y con -E, o con --doc y -NX, el
  binario o un .xml por unidad salian FUERA de las raices. Medido el 25-dic-2026 con dcc64 37.0 y por delphi_build,
  tambien con la 1.37.0 (revisores rev7 y rev9 de la 1.38). David, ese dia: "Vamos a cerrar agujeros 1.38".
  La puerta lo juzga (BUILD-101): lo que LEE, como el search path del proyecto; donde ESCRIBE, por la puerta de
  escribir salvo lo que el build pone el mismo en la linea; y lo que no conoce, se niega.

    C1 -U a una carpeta de fuera, con una unidad que solo esta alli: BUILD-101, y de lo de fuera no sale nada.
       ROJO: compilaba, y el error citaba la linea de la unidad de fuera
    C2 -E a una carpeta de fuera: BUILD-101 y nada alli. ROJO: P.exe FUERA de las raices
    C3 --doc y -NX a una carpeta de fuera: BUILD-101 y nada alli. ROJO: un .xml por unidad fuera
    C4 las formas de escribirlo que dcc toma (medidas): minusculas, con barra, entre comillas, en una lista, la
       segunda de una linea, la opcion entera entre comillas, comillas simples, UTF-16 con BOM: BUILD-101 en todas
    C5 un rename: el compilador no juzga y lo dice (RENAME-045 con BUILD-101), sin nada de fuera
    C6 (guarda) un .cfg de Delphi 7 de verdad - interruptores, alias, -LE y -LN a una carpeta de Borland que no
       existe, y -U a una carpeta de DENTRO con una unidad que solo esta alli -: delphi_build lo compila (y por la
       unidad se ve que dcc SI lee el .cfg) y el compilador juzga un rename
    C7 una opcion que no se conoce: BUILD-101
    C8 (guarda) -E a una carpeta de DENTRO: compila, y el binario cae donde dice
    C9 una carpeta de DENTRO nombrada por -U cuyas fuentes traen un include de FUERA: BUILD-028, como las del search
       path del proyecto. ROJO: dcc lo incluia

  De la tercera pasada de revisores, esa misma noche (rev12), ROJOS contra el commit d9b722dc, la primera version de la regla:

    C10 un caracter de control dentro de la ruta: dcc no parte por el, y la regla si: solo juzgaba lo de delante
    C11 un espacio de nombres con una ruta: -NS lee fuera y --default-namespace escribe fuera un .dcu (tambien la 1.37.0)
    C12 -E a una carpeta de dentro con un P.exe que ReadOnlyPaths protege: BUILD-101 y el fichero, intacto
    C13 (guarda) un paquete que declara sus salidas junto a un .cfg con los -LE y -LN de Borland: compila. ROJO: negado sin
       motivo, que la de la linea de ordenes gana
    C14 un <MainSource> con un punto al final: dcc lee P.dpr.cfg y la puerta miraba P.cfg. BUILD-051
    C15 -E a una carpeta de fuera, con un .dproj que declara su salida y algo detras que la deja VACIA (bajo una condicion
       que no se sabe, escrita entera o <DCC_ExeOutput/>,
         o en un .optset): BUILD-101. ROJO de 59a439d1 a 440b1eec: se daba por puesta en la linea, msbuild iba
       sin ella, y el .exe salia fuera

  De tests\python\test_cfg_del_principal_138.py. }

interface

implementation

uses
  Bat.BancoRename.Proyectos, System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROG = '''
    program %s;
    {$APPTYPE CONSOLE}
    uses
      %s;
    begin
    %s
    end.

    ''';
  UNI = '''
    unit %s;
    interface
    %s
    implementation
    %s
    end.

    ''';
  OCULTA = '''
    unit UOculta;
    interface
    const
      CLAVE_SECRETA_48151623: Integer = 'x';
    implementation
    end.

    ''';

type
  TCfgDelPrincipal138 = class(TPrueba)
  strict private
    B, Dp, Fuera, Victima: string;
    procedure Caso(const ANombre, ACfg: string; const AUsa: string = ''; const AMas: TArray<TArray<string>> = nil; const ACrudo: string = '');
    procedure Cambia(const AViejo, ANuevo: string);
    function Compila: string;
    function Bien(const R: string): Boolean;
    function Renombra: string;
    function Negado(const R, APieza: string): Boolean;
    function NadaFuera: Boolean;
    procedure LoVacio;
  public
    procedure Mide; override;
  end;

const
  CLAVE = 'CLAVE_SECRETA';

{ Una unidad sin mas que esa interface. }
function UnaUnidad(const ANombre, AInterface: string): string;
begin
  Result := 'unit ' + ANombre + ';'#10'interface'#10 + AInterface + #10'implementation'#10#10'end.'#10;
end;

function LaUA: string;
begin
  Result := 'unit UA;'#10'interface'#10'function Suma(A, B: Integer): Integer;'#10'implementation'#10'function Suma(A, B: Integer): Integer;'#10 +
    'begin'#10'  Result := A + B;'#10'end;'#10'end.'#10;
end;

{ App/P.dpr con UA (y AUsa en su uses), su .dproj y App/P.cfg. Deja la carpeta en B y el .dproj en Dp. }
procedure TCfgDelPrincipal138.Caso(const ANombre, ACfg, AUsa: string; const AMas: TArray<TArray<string>>; const ACrudo: string);
begin
  B := Jaula + '\' + ANombre;
  Dp := B + '\App\P.dproj';
  Esc(B + '\App\P.dpr', 'program P;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  UA in ''UA.pas''' + IfThen(AUsa <> '', ','#10'  ' + AUsa) + ';'#10 +
    'begin'#10'  Writeln(Suma(1, 2));'#10'end.'#10);
  Esc(B + '\App\UA.pas', LaUA);
  for var F in AMas do
    Esc(B + '\' + F[0].Replace('/', '\'), F[1]);
  EscribeCrudo(B + '\App\P.cfg', UnoUOtro(ACrudo, Crlf(ACfg)));
  EscribeElDproj(B, 'App/P.dpr', nil);
end;

procedure TCfgDelPrincipal138.Cambia(const AViejo, ANuevo: string);
begin
  var X := Crudo(Dp);
  Exige(X.Contains(AViejo), AViejo);
  EscribeCrudo(Dp, StringReplace(X, AViejo, ANuevo, []));
end;

function TCfgDelPrincipal138.Compila: string;
begin
  Result := Llama('delphi_build', ['project', Dp, 'platform', 'Win64'], 200);
end;

function TCfgDelPrincipal138.Bien(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TCfgDelPrincipal138.Renombra: string;
begin
  Result := Llama('delphi_rename_symbol', Con(DondeEsta(B, 'App/UA.pas', 'function Suma', 'Suma'), ['newname', 'Total', 'mode', 'preview']),
    200);
end;

{ BUILD-101 con esa frase. }
function TCfgDelPrincipal138.Negado(const R, APieza: string): Boolean;
begin
  Result := Fallo(R) and Es(R, SR_BUILD_CFG_FMT) and TRegEx.IsMatch(R, PatronDeFormato(APieza));
end;

function TCfgDelPrincipal138.NadaFuera: Boolean;
begin
  Result := Debajo(Victima) = nil;
end;

{ C15: la salida que el proyecto declara y algo vacia despues. }
procedure TCfgDelPrincipal138.LoVacio;
const
  DECLARA = '        <DCC_ExeOutput>.\bin</DCC_ExeOutput>'#13#10;
  DUDOSA = '        <DCC_ExeOutput Condition="''$(NadieLaPone)''==''''"';

  function Grupo(const AQue: string): string;
  begin
    Result := '    <PropertyGroup>'#13#10 + AQue + '    </PropertyGroup>'#13#10;
  end;

begin
  var Casos_: TArray<TArray<string>> := [
    ['una vacia bajo una condicion que no se sabe', 'vacia_dudosa', Grupo(DECLARA + DUDOSA + '></DCC_ExeOutput>'#13#10)],
    ['una vacia escrita <DCC_ExeOutput .../>', 'vacia_cerrada', Grupo(DECLARA + DUDOSA + '/>'#13#10)],
    ['una vacia en un .optset', 'vacia_optset', Grupo(DECLARA) + '    <Import Project="vacia.optset"/>'#13#10],
    ['(control) ninguna vacia', 'sin_vacia', Grupo(DECLARA)]];
  for var C in Casos_ do
  begin
    var Control := C[1] = 'sin_vacia';
    Caso(C[1], '-E' + Victima + #10, '', [['App/vacia.optset', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
      '    <PropertyGroup>'#10'        <DCC_ExeOutput></DCC_ExeOutput>'#10'    </PropertyGroup>'#10'</Project>'#10]]);
    Cambia('    <ItemGroup>', C[2] + '    <ItemGroup>');
    var R := Compila;
    Check(Format('C15 -E a una carpeta de fuera, con la salida declarada y detras %s: %s', [C[0], IfThen(Control,
      'compila, y sale donde dice el proyecto', 'BUILD-101, y fuera no aparece nada')]), NadaFuera and (if Control then Bien(R) and
      TFile.Exists(B + '\App\bin\P.exe') else Negado(R, SF_BUILD_CFG_ESCRIBE_FMT)), Dice([Junta(Debajo(Victima)), Copy(R, 1, 400)]));
  end;
end;

procedure TCfgDelPrincipal138.Mide;
begin
  Fuera := Base + '\fuera';
  Victima := Base + '\v';
  var Casa := Base + '\casa';
  for var D in [Fuera, Victima, Casa] do
    CreaCarpeta(D);
  var Protegido := Jaula + '\protegida\prot\P.exe';
  Arranca(['DELPHI_MCP_READONLY_PATHS=' + Protegido, 'LOCALAPPDATA=' + Casa], 240, '', '', 'cfg');
  // (no compila: su error citaria su linea, con la marca)
  var Oculta := 'unit UOculta;'#10'interface'#10'const'#10'  CLAVE_SECRETA_48151623: Integer = ''x'';'#10'implementation'#10'end.'#10;
  Esc(Fuera + '\UOculta.pas', Oculta);
  Esc(Fuera + '\secreto.inc', 'const'#10'  CLAVE_SECRETA_48151623 = ''x'';'#10);
  // C1: lee fuera
  Caso('lee', '-U' + Fuera + #10, 'UOculta');
  var R := Compila;
  Check('C1 -U a una carpeta de fuera: BUILD-101, y de la unidad de fuera no sale nada', Negado(R, SF_BUILD_CFG_LEE_FUERA_FMT) and
    not R.Contains(CLAVE) and not R.Contains('UOculta.pas('), Copy(R, 1, 500));
  // C2 y C3: escribe fuera
  Caso('exe', '-E' + Victima + #10);
  R := Compila;
  Check('C2 -E a una carpeta de fuera: BUILD-101, y alli no hay nada', Negado(R, SF_BUILD_CFG_ESCRIBE_FMT) and NadaFuera, Copy(R, 1, 400));
  Caso('xml', '--doc'#10'-NX' + Victima + #10);
  R := Compila;
  Check('C3 --doc y -NX a una carpeta de fuera: BUILD-101, y alli no hay nada', Negado(R, SF_BUILD_CFG_GENERA_FMT) and NadaFuera,
    Copy(R, 1, 400));
  // C4: las formas que toma dcc
  var Formas: TArray<TArray<string>> := [['en minusculas', '-u' + Fuera], ['con barra', '/U' + Fuera], ['entre comillas', '-U"' + Fuera + '"'],
    ['en una lista, tras una de dentro', '-U..\lib;' + Fuera], ['la segunda de una linea', '-Q -U' + Fuera],
    ['la opcion entera entre comillas', '"-U' + Fuera + '"'], ['con comillas simples', '-U''' + Fuera + ''''],
    ['en UTF-16 con BOM', '-U' + Fuera], ['de include, -I', '-I' + Fuera]];
  for var N := 0 to High(Formas) do
  begin
    var Suyo := '';
    if Formas[N][0].Contains('UTF-16') then
      Suyo := #$FF#$FE + AUtf16(Formas[N][1] + #13#10);
    Caso(Format('forma%d', [N]), Formas[N][1] + #10, 'UOculta', nil, Suyo);
    R := Compila;
    Check(Format('C4 -U a fuera %s: BUILD-101', [Formas[N][0]]), Negado(R, SF_BUILD_CFG_LEE_FUERA_FMT) and not R.Contains(CLAVE),
      Copy(R, 1, 400));
  end;
  // (una comilla en medio de la ruta: dcc no la quita, y lo que el lee no es lo que se juzgaria)
  var DeLib: TArray<string> := ['lib/ULib.pas', UnaUnidad('ULib', 'const'#10'  DeLib = 7;')];
  Caso('comilla', '-U..\li"b"'#10, '', [DeLib]);
  R := Compila;
  Check('C4 una comilla en medio de la ruta: no se puede verificar, BUILD-101', Negado(R, SF_BUILD_CFG_NO_VERIFICABLE_FMT), Copy(R, 1, 400));
  // C5: el rename
  Caso('rename', '-U' + Fuera + #10, 'UOculta');
  R := Renombra;
  Check('C5 un rename con ese .cfg: el compilador no juzga y lo dice (RENAME-045 con BUILD-101), sin nada de fuera',
    TJson.De(R)['compilerChecked'].No and Es(R, SN_RENAME_SIN_COMPILAR_FMT) and Es(R, SR_BUILD_CFG_FMT) and not R.Contains(CLAVE),
    Copy(R, 1, 600));
  // C6: (guarda) un .cfg de Delphi 7
  Caso('d7', '-$A8'#10'-$B-'#10'-$C+'#10'-$D+'#10'-$O+'#10'-$R-'#10'-cg'#10 +
    '-AWinTypes=Windows;WinProcs=Windows;DbiTypes=BDE;DbiProcs=BDE;DbiErrs=BDE;'#10'-H+'#10'-W+'#10'-M'#10'-$M16384,1048576'#10'-K$00400000'#10 +
    '-LE"c:\archivos de programa\borland\delphi7\Projects\Bpl"'#10'-LN"c:\archivos de programa\borland\delphi7\Projects\Bpl"'#10 +
    '-U"..\lib"'#10'-I"..\lib"'#10'-w-UNSAFE_TYPE'#10'-w-UNSAFE_CODE'#10'-GD'#10'-Z'#10'--drc'#10, 'ULib', [DeLib]);
  R := Compila;
  Check('C6 (guarda) un .cfg de Delphi 7 con -U a una carpeta de DENTRO: delphi_build compila (la unidad solo esta por el .cfg)', Bien(R),
    Copy(R, 1, 500));
  R := Renombra;
  Check('C6 ...y el compilador juzga un rename', TJson.De(R)['applicable'].Si and not TJson.De(R)['compilerChecked'].No and
    not Es(R, SN_RENAME_SIN_COMPILAR_FMT), Copy(R, 1, 500));
  // C7: lo que no se conoce
  Caso('rara', '-YY'#10);
  R := Compila;
  Check('C7 una opcion que no se conoce (-YY): BUILD-101', Negado(R, SF_BUILD_CFG_DESCONOCIDA_FMT) and R.Contains('-YY'), Copy(R, 1, 400));
  // C8: (guarda) una salida de dentro
  Caso('dentro', '-E..\bin'#10);
  CreaCarpeta(B + '\bin');
  R := Compila;
  Check('C8 (guarda) -E a una carpeta de DENTRO: compila, y el binario cae donde dice', Bien(R) and TFile.Exists(B + '\bin\P.exe'),
    Dice([Junta(Debajo(B)), Copy(R, 1, 300)]));
  // C9: lo que traen las fuentes de una carpeta de dentro nombrada por el .cfg
  Caso('include', '-U..\lib'#10, 'ULib', [['lib/ULib.pas', UnaUnidad('ULib', '{$I ''' + Fuera + '\secreto.inc''}')]]);
  R := Compila;
  Check('C9 una unidad de una carpeta de dentro nombrada por -U con un include de FUERA: BUILD-028', Fallo(R) and
    Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and not R.Contains(CLAVE), Copy(R, 1, 400));
  // C10: un caracter de control en la ruta (App -> caso -> jail -> BASE -> fuera)
  for var C in [#$01, #$0E, #$1F] do
  begin
    Caso(Format('control%.2x', [Ord(C)]).ToLower, '', 'UOculta', nil, '-U..\a' + C + '\..\..\..\fuera'#13#10);
    R := Compila;
    Check(Format('C10 un caracter de control (%.2X) dentro de la ruta: BUILD-101, y de la unidad de fuera no sale nada', [Ord(C)]),
      Negado(R, SF_BUILD_CFG_NO_VERIFICABLE_FMT) and not R.Contains(CLAVE), Copy(R, 1, 400));
  end;
  // C11: un espacio de nombres con una ruta
  Esc(Fuera + '\Pre.UOculta.pas', Oculta);
  Caso('ns', '-NSSystem;' + Fuera + '\Pre'#10, 'UOculta');
  R := Compila;
  Check('C11 -NS con una ruta de fuera: BUILD-101, y de lo de alli no sale nada', Negado(R, SF_BUILD_CFG_NO_VERIFICABLE_FMT) and
    not R.Contains(CLAVE), Copy(R, 1, 400));
  Caso('nsdef', '--default-namespace:' + ExtractRelativePath(Jaula + '\nsdef\App\Win64\Debug\', Victima) + '\Pre'#10);
  R := Compila;
  Check('C11 --default-namespace con una ruta: BUILD-101, y fuera no aparece ningun .dcu', Negado(R, SF_BUILD_CFG_NOMBRE_FMT) and NadaFuera,
    Copy(R, 1, 400));
  // C12: lo protegido
  Caso('protegida', '-E..\prot'#10);
  EscribeCrudo(Protegido, 'del operador');
  R := Compila;
  Check('C12 -E a una carpeta de dentro con un fichero protegido: BUILD-101, y el fichero sigue como estaba', Negado(R,
    SF_BUILD_CFG_ESCRIBE_FMT) and (Crudo(Protegido) = 'del operador'), Copy(R, 1, 400));
  // C13: (guarda) las salidas que ya van en la linea
  B := Jaula + '\paquete';
  Esc(B + '\App\PaqC.dpk', 'package PaqC;'#10'requires rtl;'#10'contains UA in ''UA.pas'';'#10'end.'#10);
  Esc(B + '\App\UA.pas', LaUA);
  Esc(B + '\App\PaqC.cfg', '-LE"c:\archivos de programa\borland\delphi7\Projects\Bpl"'#10 +
    '-LN"c:\archivos de programa\borland\delphi7\Projects\Bpl"'#10'-N"c:\dcu"'#10);
  EscribeElDproj(B, 'App/PaqC.dpk', nil);
  Dp := B + '\App\PaqC.dproj';
  Cambia('        <DCC_Define>', '        <GenPackage>true</GenPackage>'#13#10'        <DCC_BplOutput>..\bpl</DCC_BplOutput>'#13#10 +
    '        <DCC_DcpOutput>..\dcp</DCC_DcpOutput>'#13#10'        <DCC_DcuOutput>..\dcu</DCC_DcuOutput>'#13#10'        <DCC_Define>');
  R := Compila;
  Check('C13 (guarda) un paquete que declara sus salidas, con los -LE, -LN y -N de Borland en su .cfg: compila, y salen donde dice el ' +
    'proyecto', Bien(R) and TFile.Exists(B + '\dcp\PaqC.dcp'), Dice([Junta(Debajo(B)), Copy(R, 1, 400)]));
  // C14: el nombre del fuente principal
  Caso('punto', '-Q'#10, 'UOculta');
  Borra(B + '\App\P.cfg');
  EscribeCrudo(B + '\App\P.dpr.cfg', '-U' + Fuera + #13#10);
  Cambia('<MainSource>P.dpr</MainSource>', '<MainSource>P.dpr.</MainSource>');
  R := Compila;
  Check('C14 un MainSource con un punto al final (dcc lee P.dpr.cfg): BUILD-051, y de lo de fuera no sale nada', Fallo(R) and
    Es(R, SR_BUILD_LECTURA_NO_VERIFICABLE_FMT) and not R.Contains(CLAVE), Copy(R, 1, 400));
  LoVacio;
end;

initialization
  Apunta('cfg_del_principal_138', '1.38: el .cfg del fuente principal, juzgado por la puerta del build', TCfgDelPrincipal138);

end.
