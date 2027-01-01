unit Bat.CompilacionAparte138;

{ 1.38: la compilacion APARTE - la que un rename le pide al compilador para comprobarlo - ni escribe ni ejecuta ni lee
  nada que un preview no deba, y no hace esperar a su cliente mas de lo que espera.

  Es un build de verdad (RunMsBuild, el de delphi_build) con sus salidas en la casa del servidor. La segunda pasada de
  revisores de la 1.38 (rev9, 25-dic-2026) encontro por donde se salia; cada caso se midio con el binario de esa tarde.

    T1 el proyecto DECLARA su carpeta de .dcu: un preview no crea nada en el proyecto. ROJO: Win64\Debug\ aparecia (el
       temporal del build iba a la carpeta declarada, sin puerta)
    T2 ...declarada en una raiz de SOLO LECTURA, y T3 fuera de toda raiz: un preview tampoco. ROJO: las creaba
    T4 con build scripts permitidos por el operador, un preview y un apply no corren los eventos del proyecto, y
       delphi_build si. ROJO: los corria, dos veces por apply
    T5 un recurso relativo que solo existe visto desde la casa del servidor (fuera de las raices): no se lee, y se dice
       (BUILD-028). ROJO: el compilador lo abria y el rename salia comprobado
    T6 un paquete que REQUIERE a otro de su grupo, con su .dcp en la carpeta que declaran los dos: el compilador juzga.
       ROJO: RENAME-045, E2202 Required package not found, de un paquete que delphi_build compila. Y con una carpeta por
       plataforma, la de este build; y un programa que usa ese paquete en ejecucion (ROJOS contra d9b722dc: se tomaba la
       primera escrita, y solo de un paquete); y escrita con $(Platform) y $(Config), como la escribe el IDE (ROJO con la
       1.38.0: no casaba nunca)
    T7 otro build tiene el compilador mas de lo que espera un cliente: el rename contesta a tiempo y lo dice, y el
       siguiente se vuelve a comprobar. ROJO: duraba cola + compilacion (64 s), y el proyecto quedaba apuntado como de
       64 s: no se comprobaba ningun rename suyo hasta reiniciar el servicio

  De tests\python\test_compilacion_aparte_138.py. }

interface

implementation

uses
  System.StrUtils, Bat.BancoRename.Proyectos, System.SysUtils, System.JSON, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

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

type
  TCompilacionAparte138 = class(TPrueba)
  strict private
    B: string;
    procedure EnDproj(const ADp, AMas: string);
    function Caso(const ACarpeta: string; const AMasDproj: string = ''; const AUa: string = ''): string;
    function Arbol(const ADonde: string): TArray<string>;
    function Renombra(C: TCliente; const ADonde: string; const AModo: string = 'preview'; const ARel: string = 'App/UA.pas'): string;
    function Juzgo(const R: string): Boolean;
    function Compila(const ADp: string): Boolean;
    procedure DelPaquete;
  public
    procedure Mide; override;
  end;

{ UA con lo de AUses detras de implementation, y ASuma lo que devuelve. }
function LaUA(const AUses: string = ''; const ASuma: string = 'A + B'): string;
begin
  Result := 'unit UA;'#10'interface'#10'function Suma(A, B: Integer): Integer;'#10'implementation'#10 + AUses +
    'function Suma(A, B: Integer): Integer;'#10'begin'#10'  Result := ' + ASuma + ';'#10'end;'#10'end.'#10;
end;

function ElPrograma(const ANombre: string): string;
begin
  Result := 'program ' + ANombre + ';'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  UA in ''UA.pas'';'#10'begin'#10'  Writeln(Suma(1, 2));'#10'end.'#10;
end;

procedure TCompilacionAparte138.EnDproj(const ADp, AMas: string);
begin
  var X := Crudo(ADp);
  Exige(X.Contains('        <DCC_Define>'), ADp);
  EscribeCrudo(ADp, StringReplace(X, '        <DCC_Define>', Crlf(AMas) + '        <DCC_Define>', []));
end;

{ App/P.dpr con UA y su .dproj en esa carpeta, con eso en su grupo Base. Su .dproj. }
function TCompilacionAparte138.Caso(const ACarpeta, AMasDproj, AUa: string): string;
begin
  B := Jaula + '\' + ACarpeta;
  Esc(B + '\App\P.dpr', ElPrograma('P'));
  Esc(B + '\App\UA.pas', UnoUOtro(AUa, LaUA));
  EscribeElDproj(B, 'App/P.dpr', nil);
  Result := B + '\App\P.dproj';
  if AMasDproj <> '' then
    EnDproj(Result, AMasDproj);
end;

{ Ficheros Y carpetas: una carpeta vacia que alguien deja tambien cuenta. }
function TCompilacionAparte138.Arbol(const ADonde: string): TArray<string>;
begin
  Result := Debajo(ADonde) + Cada(Debajo(ADonde, True), function(D: string): string
    begin
      Result := D + '\';
    end);
end;

function TCompilacionAparte138.Renombra(C: TCliente; const ADonde, AModo, ARel: string): string;
begin
  Result := C.Call('delphi_rename_symbol', Con(DondeEsta(ADonde, ARel, 'function Suma', 'Suma'), ['newname', 'Total', 'mode', AModo]), 200);
end;

function TCompilacionAparte138.Juzgo(const R: string): Boolean;
begin
  Result := TJson.De(R)['applicable'].Si and not TJson.De(R)['compilerChecked'].No and not Es(R, SN_RENAME_SIN_COMPILAR_FMT);
end;

function TCompilacionAparte138.Compila(const ADp: string): Boolean;
begin
  Result := TJson.De(Llama('delphi_build', ['project', ADp, 'platform', 'Win64'], 200))['success'].Si;
end;

{ T6: un paquete que requiere a otro. }
procedure TCompilacionAparte138.DelPaquete;
begin
  B := Jaula + '\t6';
  Esc(B + '\A\PaqA.dpk', 'package PaqA;'#10'requires rtl;'#10'contains U1 in ''U1.pas'';'#10'end.'#10);
  Esc(B + '\A\U1.pas', 'unit U1;'#10'interface'#10'const Uno = 1;'#10'implementation'#10'end.'#10);
  Esc(B + '\B\PaqB.dpk', 'package PaqB;'#10'requires rtl, PaqA;'#10'contains UA in ''UA.pas'';'#10'end.'#10);
  Esc(B + '\B\UA.pas', LaUA('uses U1;'#10, 'A + B + Uno'));
  var LosDp: TArray<string> := [B + '\A\PaqA.dproj', B + '\B\PaqB.dproj'];
  EscribeElDproj(B, 'A/PaqA.dpk', nil);
  EscribeElDproj(B, 'B/PaqB.dpk', nil);
  var Hechos := True;
  for var Dp in LosDp do
  begin
    EnDproj(Dp, '        <GenPackage>true</GenPackage>'#10'        <DCC_DcpOutput>..\los dcp</DCC_DcpOutput>'#10 +
      '        <DCC_BplOutput>..\bpl</DCC_BplOutput>'#10);
    Hechos := Compila(Dp) and Hechos;
  end;
  var R := Renombra(Srv, B, 'preview', 'B/UA.pas');
  Check('T6 un paquete que requiere a otro de su grupo (su .dcp en la carpeta que declaran): el compilador juzga', Hechos and Juzgo(R),
    Dice([Hechos, R]));
  // ...una carpeta de .dcp por plataforma (la de Win32, la primera escrita), y un programa con el paquete en ejecucion
  var X := Crudo(LosDp[1]);
  var Porta := '        <DCC_DcpOutput Condition="''$(Platform)''==''%s''">%s</DCC_DcpOutput>'#13#10;
  X := X.Replace('        <DCC_DcpOutput>..\los dcp</DCC_DcpOutput>'#13#10, Format(Porta, ['Win32', '..\dcp32']) + Format(Porta, ['Win64',
    '..\los dcp']));
  EscribeCrudo(LosDp[1], X);
  Hechos := Compila(LosDp[1]);
  R := Renombra(Srv, B, 'preview', 'B/UA.pas');
  Check('T6 ...con una carpeta de .dcp por plataforma: la de este build', (Veces('<DCC_DcpOutput Condition', X) = 2) and Hechos and Juzgo(R),
    Dice([Hechos, R]));
  Esc(B + '\C\PC.dpr', ElPrograma('PC'));
  Esc(B + '\C\UA.pas', LaUA('uses U1;'#10, 'A + B + Uno'));
  EscribeElDproj(B, 'C/PC.dpr', nil);
  EnDproj(B + '\C\PC.dproj', '        <DCC_DcpOutput>..\los dcp</DCC_DcpOutput>'#10'        <UsePackages>true</UsePackages>'#10 +
    '        <DCC_UsePackage>rtl;PaqA;$(DCC_UsePackage)</DCC_UsePackage>'#10);
  Hechos := Compila(B + '\C\PC.dproj');
  R := Renombra(Srv, B, 'preview', 'C/UA.pas');
  Check('T6 ...y un programa que usa ese paquete en ejecucion', Hechos and Juzgo(R), Dice([Hechos, R]));
  Hechos := True;
  for var Dp in LosDp do
  begin
    EscribeCrudo(Dp, Crudo(Dp).Replace('..\los dcp<', '..\de\$(Platform)\$(Config)<'));
    Hechos := Compila(Dp) and Hechos;
  end;
  R := Renombra(Srv, B, 'preview', 'B/UA.pas');
  Check('T6 ...y escrita con $(Platform) y $(Config), como el IDE (ROJO con la 1.38.0)', Hechos and TDirectory.Exists(B + '\de\Win64') and
    Juzgo(R), Dice([Hechos, R]));
end;

procedure TCompilacionAparte138.Mide;
const
  { Un .res vacio, bien hecho. }
  RES_VACIO = #0#0#0#0#$20#0#0#0#$FF#$FF#0#0#$FF#$FF#0#0#0#0#0#0#0#0#0#0#0#0#0#0#0#0#0#0;
var
  Dicho: string;
begin
  var RO := Base + '\ro';
  var Fuera := Base + '\fuera';
  CreaCarpeta(RO);
  CreaCarpeta(Fuera);
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + RO, 'LOCALAPPDATA=' + Base + '\casa'], 240, '', '', 'aparte');
  // T1, T2 y T3: la carpeta de .dcu que declara el proyecto
  Caso('t1', '        <DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>'#10);
  var Antes := Arbol(B);
  var R := Renombra(Srv, B);
  Check('T1 con su carpeta de .dcu declarada, un preview comprueba el rename y no crea nada en el proyecto', Juzgo(R) and
    Iguales(Arbol(B), Antes), Dice([Junta(Menos(Arbol(B), Antes)), Copy(R, 1, 300)]));
  for var N := 2 to 3 do
  begin
    var Carpeta_ := (if N = 2 then RO else Fuera);
    Caso(Format('t%d', [N]), '        <DCC_DcuOutput>' + ExtractRelativePath(Jaula + Format('\t%d\App\', [N]), Carpeta_ + '\nueva\dcu') +
      '</DCC_DcuOutput>'#10);
    R := Renombra(Srv, B);
    Check(Format('T%d ...declarada en %s: el preview contesta y alli no aparece nada', [N, IfThen(N = 2, 'una raiz de solo lectura',
      'una carpeta de fuera')]), TJson.De(R)['applicable'].Si and (Arbol(Carpeta_) = nil), Dice([Junta(Arbol(Carpeta_)), Copy(R, 1, 300)]));
  end;
  // T5: un recurso relativo que solo esta visto desde la casa del servidor
  Caso('a\b\c\d', '', LaUA('{$R ..\..\..\..\marca.res}'#10));
  R := Renombra(Srv, B);
  var Sin := TJson.De(R)['compilerChecked'].No;
  EscribeCrudo(ExtractFileDir(Exe) + '\marca.res', RES_VACIO);
  R := Renombra(Srv, B);
  Check('T5 un recurso relativo que solo existe desde la casa del servidor: no se lee, y se dice (BUILD-028)', Sin and
    TJson.De(R)['compilerChecked'].No and Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT), Dice([Sin, R]));
  DelPaquete;
  Cierra(Srv);
  // T4: los eventos del proyecto, con build scripts permitidos
  Arranca(['DELPHI_MCP_ALLOW_BUILD_SCRIPTS=1', 'LOCALAPPDATA=' + Base + '\casa2'], 240, '', '', 'aparte-eventos');
  var Dp := Caso('t4', '        <PreBuildEvent>echo pre&gt;&gt;huella_pre.txt</PreBuildEvent>'#10 +
    '        <PostBuildEvent>echo post&gt;&gt;huella_post.txt</PostBuildEvent>'#10);
  R := Renombra(Srv, B);
  var R2 := Renombra(Srv, B, 'apply');
  var Huellas := Ficheros(B, '*huella*', True);
  Compila(Dp);
  Check('T4 con build scripts permitidos: ni un preview ni un apply corren los eventos del proyecto, y delphi_build si', (Huellas = nil) and
    TJson.De(R)['applicable'].Si and TJson.De(R2)['applied'].Si and (Length(Ficheros(B, '*huella*', True)) = 2), Dice([Junta(Huellas),
    Copy(R2, 1, 300)]));
  Cierra(Srv);
  // T7: la cola. Un build de otro proyecto que tiene el compilador mas de lo que espera un cliente (su evento de antes de compilar
  // duerme; build scripts permitidos), y un rename mientras
  var Puerto := PuertoLibre;
  var Exe2 := CopiaExe(Base + '\srv2', []);
  EscribeDos(ExtractFileDir(Exe2) + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Aparte]'#10 +
    'Token=aparte-cola'#10'Roots=%s'#10'AllowBuildScripts=1'#10, [Puerto, Jaula]));
  ArrancaHttp(Puerto, ['LOCALAPPDATA=' + Base + '\casa3'], Exe2, True);
  var Uno: TCliente := Cliente(Puerto, 'aparte-cola', 400, 'aparte-uno');
  var Dos: TCliente := Cliente(Puerto, 'aparte-cola', 400, 'aparte-dos');
  var Dpl := Caso('t7lento', '        <PreBuildEvent>echo empieza&gt;empieza.txt&amp;ping -n 62 127.0.0.1&gt;nul</PreBuildEvent>'#10);
  var Marca := B + '\App\empieza.txt';
  Caso('t7');
  var R0 := Renombra(Dos, B);
  Dicho := '';
  var H := EnHilo(procedure
    begin
      Dicho := Uno.Call('delphi_build', ['project', Dpl, 'platform', 'Win64'], 300);
    end);
  H.Start;
  var T0 := Segundos;
  while not Existe(Marca) and H.Vivo and (Segundos - T0 < 60) do
    Sleep(200);
  T0 := Segundos;
  var R1 := Renombra(Dos, B);
  var Tardo := Segundos - T0;
  H.Espera(200);
  Check('T7 otro build tiene el compilador: el rename contesta en lo que espera un cliente, y dice por que no se comprobo', Existe(Marca) and
    Juzgo(R0) and (Tardo < 56) and TJson.De(R1)['applicable'].Si and TJson.De(R1)['compilerChecked'].No and
    TRegEx.IsMatch(R1, PatronDeFormato(SF_BUILD_COLA_SIN_PLAZO_FMT)), Dice([Format('%.1f s', [Tardo]), Copy(Dicho, 1, 400), Cola(R1, 300)]));
  R2 := Renombra(Dos, B);
  Check('T7 ...y el siguiente rename de ese proyecto se comprueba', Juzgo(R2), Copy(R2, 1, 500));
end;

initialization
  Apunta('compilacion_aparte_138', '1.38: la compilacion aparte de un rename', TCompilacionAparte138);

end.
