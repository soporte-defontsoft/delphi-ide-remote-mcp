unit Bat.BuildInFuera1230;

{ Lo que el build lee por el IN de la fuente principal se juzga (V14 de la 1.23).

  Un uses X in '...' de un .dpr (o un contains X in '...' de un .dpk) lo abre
  dcc como un ($I): con el permiso del servidor, y lo que entra vuelve a salir
  (dentro del binario, citado en los errores). La puerta del build juzgaba los
  ($I)/($R) y todo lo que lee el .dproj, pero no esto: un uses X in '<fuera>'
  COMPILABA (medido en vivo contra r1222bp, 25-oct-2026). Se juzga la ruta,
  exista o no: si no, "existe / no existe" seria un bit de fuera.

    I1  uses UFuera in '<fuera, existe>' -> BUILD-061, sin compilar
    I2  ...una de fuera que NO existe -> la MISMA negativa (no hay oraculo)
    I3  ...relativa que sale por ..\ -> BUILD-061
    I4  (control) uses UDentro in 'UDentro.pas' -> compila
    I5  un .dpk con contains UFuera in '<fuera>' -> BUILD-061
    I6  una unidad DENTRO de la jaula pero fuera de la carpeta del proyecto,
        alcanzada por su in, con un ($I) de fuera -> BUILD-028 (su directiva se
        juzga como las de la carpeta del proyecto)
    I7  una entrada que no se lee (una comilla abierta) -> USES-026, sin compilar
    I8  "X:y" de otra unidad -> BUILD-062
    I9  la salida: delphi_config remove-unit de la entrada de fuera la quita y
        el build compila
    I10 (guarda) una DCCReference de fuera en el .dproj, exista o no -> BUILD-050
    I11 una unidad de un search path de la jaula (fuera de la carpeta del
        proyecto) con un ($I) de fuera -> BUILD-028
    I12 (22-dic-2026) la fuente principal en una subcarpeta: dcc abre el in desde la carpeta del .dproj, y se juzgaba desde
        la de la fuente; uno que visto desde alli quedaba dentro metia en el exe un fichero de fuera -> BUILD-061
    I13 otra fuente que la del <MainSource> escrito: un DelphiCompile con su Include, un $(X) o un %2E en el nombre, un
        .optset. dcc compilaba esa y se leia la otra
    I14 un in que no esta en la primera clausula: la otra rama de un condicional, un ($I) de su carpeta o del search path

  De tests\python\test_build_in_fuera_1230.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TBuildInFuera1230 = class(TPrueba)
  strict private
    DPR: string;
    Dproj: string;
    Dproj0: string;
    DPR0: string;
    procedure Guarda(const P: string; const ElTexto: string; const Nl: string = #13#10);
    function Unidad(const Nombre: string; const Extra: string = ''): string;
    procedure Paso(out ASale1: TJson; out ASale2: string; const DprLeido: TFunc<string, string>;
      const DprojLeido: TFunc<string, string> = nil);
    function ConUses(const Entrada: string): TFunc<string, string>;
    function SinCompilar(const J: TJson): Boolean;
  public
    procedure Mide; override;
  end;

procedure TBuildInFuera1230.Guarda(const P: string; const ElTexto: string; const Nl: string = #13#10);
begin
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, AUtf8(ElTexto.Replace(#10, Nl)));
end;

function TBuildInFuera1230.Unidad(const Nombre: string; const Extra: string = ''): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'function Dame%s: Integer;'#10#10'implementation'#10#10'%sfunction ' +
      'Dame%s: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10#10'end.'#10, [Nombre, Nombre, Extra, Nombre]);
end;

{ El proyecto como nacio con UN cambio, y su build: (el JSON, su texto). }
procedure TBuildInFuera1230.Paso(out ASale1: TJson; out ASale2: string; const DprLeido, DprojLeido: TFunc<string, string>);
begin
  Escribe(DPR, Crlf(DprLeido(DPR0)));
  if Assigned(DprojLeido) then
    Escribe(Dproj, Crlf(DprojLeido(Dproj0)))
  else
    Escribe(Dproj, Crlf(Dproj0));
  var Rb := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 300);
  ASale1 := TJson.De(Rb);
  ASale2 := Rb;
end;

function TBuildInFuera1230.ConUses(const Entrada: string): TFunc<string, string>;
begin
  Result := function(S: string): string
begin
  Result := StringReplace(S, 'uses', Format('uses'#10'  %s,', [Entrada]), []);
end;
end;

function TBuildInFuera1230.SinCompilar(const J: TJson): Boolean;
begin
  Result := not J['success'].Si;
end;

procedure TBuildInFuera1230.Mide;
var
  J13: TJson;
  J14: TJson;
  Que: string;
  R13: string;
  R14: string;
begin
  var Fuera := Base + '\fuera';
  var Unidad_2 := ExtractFileDrive(Jaula).ToUpper;
  var OtraUnidad := IfThen((Unidad_2 = 'Z:'), 'Y:', 'Z:');
  Guarda(Fuera + '\UFuera.pas', Unidad('UFuera'));
  Guarda(Fuera + '\secreto.inc', '// de fuera'#10);
  var Otra := Jaula + '\otra';
  Guarda(Otra + '\UOtra.pas', Unidad('UOtra', Format('{$I %s}'#10#10, [Fuera + '\secreto.inc'])));
  var LIB := Jaula + '\lib';
  Guarda(LIB + '\ULib.pas', Unidad('ULib', Format('{$I %s}'#10#10, [Fuera + '\secreto.inc'])));
  Arranca(['LOCALAPPDATA=' + Base + '\appdata'], 300);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'PIn', 'dir', Jaula + '\PIn']);
  var Dprs := Ficheros(Jaula + '\PIn', 'PIn.dpr', True);
  Check('I0 (preparacion) el proyecto de consola nace', Dprs <> nil, Copy(R, 1, 300));
  DPR := Dprs[0];
  Dproj := DPR.Substring(0, Length(DPR) - 4) + '.dproj';
  var Pdir := ExtractFileDir(DPR);
  Guarda(Pdir + '\UDentro.pas', Unidad('UDentro'));
  DPR0 := TextoUtf8(DPR);
  Dproj0 := TextoUtf8(Dproj);
  Exige(DPR0.Contains('uses') and Dproj0.Contains('<ItemGroup>'), '''uses'' in DPR_0 and ''<ItemGroup>'' in DPROJ_0');
  var FueraLeido := Fuera + '\UFuera.pas';
  var J1: TJson;
  var R1: string;
  Paso(J1, R1, ConUses(Format('UFuera in ''%s''', [FueraLeido])));
  Check('I1 uses UFuera in <fuera, existe>: BUILD-061 y no se compila', Abre(R1, SR_BUILD_IN_FUERA_FMT) and SinCompilar(J1),
    Copy(R1, 1, 400));
  var NoExiste := Fuera + '\NoExiste.pas';
  var J2: TJson;
  var R2: string;
  Paso(J2, R2, ConUses(Format('UNoExiste in ''%s''', [NoExiste])));
  // (la ruta llega enmascarada, srvc:\...: se compara con el nombre del fichero cambiado)
  Check('I2 ...una de fuera que NO existe: la misma negativa (no hay oraculo de existencia)',
    Abre(R2, SR_BUILD_IN_FUERA_FMT) and SinCompilar(J2) and
    (R2.Replace('NoExiste.pas', 'X.pas').Replace('UNoExiste', 'X') = R1.Replace('UFuera.pas', 'X.pas').Replace('UFuera', 'X')),
    Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  var Rel := ExtractRelativePath(Pdir + '\', FueraLeido);
  var J3: TJson;
  var R3: string;
  Paso(J3, R3, ConUses(Format('UFuera in ''%s''', [Rel])));
  Check('I3 ...relativa que sale por ..\: BUILD-061', Abre(R3, SR_BUILD_IN_FUERA_FMT) and SinCompilar(J3),
    Dice([Rel, Copy(R3, 1, 400)]));
  var J4: TJson;
  var R4: string;
  Paso(J4, R4, ConUses('UDentro in ''UDentro.pas'''));
  Check('I4 (control) uses UDentro in ''UDentro.pas'': compila', J4['success'].Si, Copy(R4, 1, 400));
  var J6: TJson;
  var R6: string;
  Paso(J6, R6, ConUses(Format('UOtra in ''%s''', [ExtractRelativePath(Pdir + '\', Otra + '\UOtra.pas')])));
  Check('I6 una unidad de la jaula fuera de la carpeta del proyecto, por su in, con un {$I} de fuera: BUILD-028 (su ' +
      'directiva se juzga)', Abre(R6, SR_BUILD_INCLUDE_OUTSIDE_FMT) and SinCompilar(J6), Copy(R6, 1, 400));
  var J7: TJson;
  var R7: string;
  Paso(J7, R7, ConUses('UMal in ''abierto.pas'));
  Check('I7 una entrada con la comilla abierta: USES-026 y no se compila', Abre(R7, SR_USES_ENTRADA_ILEGIBLE_FMT) and
    SinCompilar(J7), Copy(R7, 1, 400));
  var J8: TJson;
  var R8: string;
  Paso(J8, R8, ConUses(Format('UOtraUnidad in ''%sUOtraUnidad.pas''', [OtraUnidad])));
  Check(Format('I8 "%sx" (la carpeta actual de otra unidad): BUILD-062', [OtraUnidad]),
    Abre(R8, SR_BUILD_IN_NO_VERIFICABLE_FMT) and SinCompilar(J8), Copy(R8, 1, 400));
  // I12: la fuente principal en una subcarpeta. Visto desde ella, el mismo in quedaba DENTRO (y con un senuelo alli)
  var Hondo := Pdir + '\a\b\c\PIn.dpr';
  Guarda(Pdir + '\a\fuera\UFuera.pas', Unidad('UFuera'));
  Guarda(Hondo, ConUses(Format('UFuera in ''%s''', [Rel]))(DPR0));
  var J12: TJson;
  var R12: string;
  Paso(J12, R12, function(S: string): string
begin
  Result := S;
end, function(S: string): string
begin
  Result := S.Replace('<MainSource>PIn.dpr', '<MainSource>a\b\c\PIn.dpr');
end);
  Check('I12 un in relativo con la fuente principal en a\b\c: se juzga desde la carpeta del .dproj, como lo abre dcc: ' +
      'BUILD-061 (ROJO en 1.36.2: compilaba el de fuera de las raices)', Abre(R12, SR_BUILD_IN_FUERA_FMT) and SinCompilar(J12),
    Copy(R12, 1, 400));
  Guarda(Hondo, ConUses('UDentro in ''UDentro.pas''')(DPR0));
  Paso(J12, R12, function(S: string): string
begin
  Result := S;
end, function(S: string): string
begin
  Result := S.Replace('<MainSource>PIn.dpr', '<MainSource>a\b\c\PIn.dpr');
end);
  Check('I12 (control) ...y uno de la carpeta del .dproj compila', J12['success'].Si, Copy(R12, 1, 400));
  Borra(Pdir + '\a');
  // I13: otra fuente que la que se leia; I14: el in donde no se miraba. Todas compilaban el de fuera
  var Malo := ConUses(Format('UFuera in ''%s''', [FueraLeido]));
  var Otro := Pdir + '\Otro.dpr';
  Guarda(Otro, Malo(DPR0).Replace('program PIn', 'program Otro'));
  var OPT := Pdir + '\x.optset';
  Guarda(OPT, '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
     <PropertyGroup><MainSource>Otro.dpr</MainSource></PropertyGroup>
    </Project>

    ''');
  var Filas1: TArray<TArray<string>> := [
    ['<DelphiCompile Include="Otro.dpr">', 'Include="$(MainSource)"', 'Include="Otro.dpr"'],
    ['un $(X) en el <MainSource>', '<MainSource>PIn.dpr', '<MainSource>$(NoExiste)Otro.dpr'],
    ['un %2E en el <MainSource>', '<MainSource>PIn.dpr', '<MainSource>Otro%2Edpr'],
    ['el <MainSource> en un .optset importado', '</MainSource>',
      '</MainSource></PropertyGroup><Import Project="x.optset"/><PropertyGroup>']];
  for var Fila in Filas1 do
  begin
    Que := Fila[0];
    var De := Fila[1];
    var AQue := Fila[2];
    Paso(J13, R13, function(S: string): string
begin
  Result := S;
end, function(S: string): string
begin
  Result := StringReplace(S, De, AQue, []);
end);
    Check(Format('I13 %s: lo que nombra Otro.dpr se juzga, sin compilar (ROJO en 1.36.2: el de fuera en el exe)', [Que]),
      Abre(R13, SR_BUILD_IN_FUERA_FMT) and SinCompilar(J13) and Dproj0.Contains(De), Copy(R13, 1, 300));
  end;
  Guarda(Otro, DPR0.Replace('program PIn', 'program Otro').Replace('{$R *.res}', ''));
  Paso(J13, R13, function(S: string): string
begin
  Result := S;
end, function(S: string): string
begin
  Result := StringReplace(S, 'Include="$(MainSource)"', 'Include="Otro.dpr"', []);
end);
  Check('I13 (control) ...y otra fuente sana compila', J13['success'].Si, Copy(R13, 1, 300));
  Borra(Otro);
  Borra(OPT);
  Guarda(Pdir + '\usos.inc', Format('uses UFuera in ''%s'';'#10, [FueraLeido]));
  Guarda(LIB + '\usoslib.inc', Format('uses UFuera in ''%s'';'#10, [FueraLeido]));
  Guarda(Pdir + '\en.inc', 'in'#10);
  Guarda(Pdir + '\ruta.inc', Format('''%s'''#10, [FueraLeido]));
  Borra(LIB + '\ULib.pas');
  var Filas2: TArray<TArray<string>> := [
    ['en la otra rama de un condicional', '''
    {$IFDEF NADA}
    uses System.SysUtils;
    {$ELSE}
    uses UFuera in '
    ''' + FueraLeido + ''';'#10'{$ENDIF}', ''],
    ['en un {$I} de su carpeta', '{$I usos.inc}', ''],
    ['en un {$I} del search path', '{$I usoslib.inc}', ExtractRelativePath(Pdir + '\', LIB)],
    ['detras de otra ruta, la de la rama activa', '''
    {$IFDEF NADA}
    uses System.SysUtils;
    {$ENDIF}
    uses UFuera in {$IFDEF NADA} 'UDentro.pas' {$ELSE} '
    ''' + FueraLeido + ''' {$ENDIF};', ''],
    ['detras de un texto que acaba en "in"', '{$IFDEF NADA} const S = ''X in ''; {$ENDIF}'#10'uses UFuera in ''' +
      FueraLeido + ''';', ''],
    ['partido: la palabra en un {$I}', 'uses UFuera {$I en.inc} ''' + FueraLeido + ''';', ''],
    ['partido: la ruta en un {$I}', '''
    {$IFDEF NADA}
    uses System.SysUtils;
    {$ENDIF}
    uses UFuera in {$I ruta.inc};
    ''', '']];
  for var Fila in Filas2 do
  begin
    Que := Fila[0];
    var ElTexto := Fila[1];
    var Busca := Fila[2];
    Paso(J14, R14, function(S: string): string
begin
  Result := 'program PIn;'#10 + ElTexto + #10'begin'#10'end.'#10;
end, function(S: string): string
begin
  Result := StringReplace(S, '<MainSource>', Format('<DCC_UnitSearchPath>%s</DCC_UnitSearchPath><MainSource>', [Busca]), []);
end);
    Check(Format('I14 el in %s: negado (ROJO en 1.36.2)', [Que]), SinCompilar(J14) and
      Alguno([SR_BUILD_IN_FUERA_FMT, SR_BUILD_IN_NO_VERIFICABLE_FMT, SR_USES_ENTRADA_ILEGIBLE_FMT],
      function(const N: string): Boolean
begin
  Result := Abre(R14, N);
end), Copy(R14, 1, 300));
  end;
  Guarda(LIB + '\ULib.pas', Unidad('ULib', Format('{$I %s}'#10#10, [Fuera + '\secreto.inc'])));
  Paso(J14, R14, function(S: string): string
begin
  Result := 'program PIn;'#10'uses System.SysUtils;'#10'begin'#10'  // UVieja in ''C:\Vieja\UVieja.pas'''#10'  for var ' +
      'C in ''abc'' do'#10'    Write(C);'#10'  Writeln(''X in ''''C:\Temp\a.pas'''''');'#10'end.'#10;
end);
  Check('I14 (control) un in de un comentario, de una cadena o de un for no es una unidad: compila', J14['success'].Si,
    Copy(R14, 1, 300));
  // I9: la salida que dice la negativa
  Escribe(DPR, Crlf(ConUses(Format('UFuera in ''%s''', [FueraLeido]))(DPR0)));
  Escribe(Dproj, Crlf(Dproj0));
  var Rr := Llama('delphi_config', ['command', 'remove-unit', 'project', Dproj, 'path', FueraLeido]);
  var Rb := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 300);
  Check('I9 la salida: remove-unit de la entrada de fuera la quita del .dpr y el build compila',
    not TextoUtf8(DPR).Contains('UFuera') and TJson.De(Rb)['success'].Si, Dice([Copy(Rr, 1, 300), Copy(Rb, 1, 300)]));
  // I10: la DCCReference de fuera, exista o no (guarda: la juzga LecturasDelBuildDenegadas)
  for var Ruta in [FueraLeido, NoExiste] do
  begin
    var J: TJson;
    var Rd: string;
    Paso(J, Rd, function(S: string): string
begin
  Result := S;
end, function(S: string): string
begin
  Result := StringReplace(S, '<ItemGroup>', '<ItemGroup>'#10'        <DCCReference Include="' + Ruta + '"/>', []);
end);
    Check(Format('I10 una DCCReference de fuera (%s): BUILD-050', [IfThen((Ruta = FueraLeido), 'existe', 'no existe')]),
      Abre(Rd, SR_BUILD_LECTURA_FUERA_FMT) and SinCompilar(J), Copy(Rd, 1, 400));
  end;
  // I11: por un search path de la jaula, fuera de la carpeta del proyecto
  var J11: TJson;
  var R11: string;
  Paso(J11, R11, ConUses('ULib'), function(S: string): string
begin
  Result := StringReplace(S, '<ItemGroup>', Format('<PropertyGroup>'#10'        ' +
      '<DCC_UnitSearchPath>%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#10'    </PropertyGroup>'#10'    <ItemGroup>', [LIB]),
    []);
end);
  Check('I11 una unidad de un search path de la jaula con un {$I} de fuera: BUILD-028',
    Abre(R11, SR_BUILD_INCLUDE_OUTSIDE_FMT) and SinCompilar(J11), Copy(R11, 1, 400));
  // I5: un paquete con contains de fuera
  R := Llama('delphi_create', ['kind', 'project-package', 'name', 'PkIn', 'dir', Jaula + '\PkIn']);
  var Dpks := Ficheros(Jaula + '\PkIn', 'PkIn.dpk', True);
  Check('I5 (preparacion) el paquete nace', Dpks <> nil, Copy(R, 1, 300));
  if Dpks <> nil then
  begin
    var Dpk := TextoUtf8(Dpks[0]);
    if Dpk.Contains('contains') then
      Dpk := StringReplace(Dpk, 'contains', Format('contains'#10'  UFuera in ''%s'',', [FueraLeido]), [])
    else
      Dpk := StringReplace(Dpk, 'end.', Format('contains'#10'  UFuera in ''%s'';'#10#10'end.', [FueraLeido]), []);
    Escribe(Dpks[0], Crlf(Dpk));
    var Rp := Llama('delphi_build', ['project', Dpks[0].Substring(0, Length(Dpks[0]) - 4) + '.dproj', 'platform', 'Win64',
      'config', 'Debug'], 300);
    Check('I5 un .dpk con contains UFuera in <fuera>: BUILD-061', Abre(Rp, SR_BUILD_IN_FUERA_FMT) and
      SinCompilar(TJson.De(Rp)), Copy(Rp, 1, 400));
  end;
end;

initialization
  Apunta('build_in_fuera_1230', 'lo que lee el in de la fuente principal, V14 de la 1.23', TBuildInFuera1230);

end.
