unit Bat.Paisaje137Build;

{ 1.37.0: lo del build y los proyectos que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault),
  medido el 22-dic-2026 y rojo contra la 1.36.2.

    C1 la SEGUNDA plataforma Android de un proyecto recibe sus claves y sus jars: su Deploy sale (caia en E8712). NOTA si
       esta maquina no despliega la primera (sin SDK de Android)
    C2 un hermano que compila con <SharedLib> y $(SharedLib) de ruta, y otro con %20: references los ve (rename los rompia)
    C4 set-output de un paquete mueve tambien su .bpl y su .dcp (decia que si y no)
    C7 una configuracion con acento (Produccion) compila (BUILD-015)
    C8 add-project de "Ventas (copia).dproj": el grupo sigue cargando en msbuild (MSB5016)

  De tests\python\test_paisaje_137_build.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPaisaje137Build = class(TPrueba)
  strict private
    J: string;
    procedure Crea(out ASale1: string; out ASale2: string; const Kind: string; const N: string);
    function LeeUno(const P: string): string;
    procedure Pon_(const P: string; const X: string);
    function Cfg(const K: array of const): string;
    function Build(const P: string; const K: array of const): string;
    function Bien(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

procedure TPaisaje137Build.Crea(out ASale1: string; out ASale2: string; const Kind: string; const N: string);
begin
  var D := J + '\' + N;
  var R := Llama('delphi_create', ['kind', Kind, 'name', N, 'dir', D], 180);
  var P := D + '\' + N + '.dproj';
  if not Existe(P) then
  begin
    raise EBateria.Create(Format('no se creo %s: %s', [N, Copy(R, 1, 300)]));
  end;
  ASale1 := D;
  ASale2 := P;
end;

function TPaisaje137Build.LeeUno(const P: string): string;
begin
  Result := TextoUtf8(P);
end;

procedure TPaisaje137Build.Pon_(const P: string; const X: string);
begin
  EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(X));
end;

function TPaisaje137Build.Cfg(const K: array of const): string;
begin
  Result := Llama('delphi_config', K, 300);
end;

function TPaisaje137Build.Build(const P: string; const K: array of const): string;
begin
  Result := Llama('delphi_build', Con(Dic(['project', P, 'platform', 'Win64']), K), 1200);
end;

function TPaisaje137Build.Bien(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

procedure TPaisaje137Build.Mide;
var
  D: string;
  F: string;
  I: Integer;
  P: string;
  R: string;
  T: string;
begin
  var LA_BASE := Larga(Base);
  J := LA_BASE + '\jail';
  CreaCarpeta(J);
  Arranca(['DELPHI_MCP_ROOTS=' + J], 1500);
  // C2
  for var Dir in ['Shared', 'Con Blanco'] do
    CreaCarpeta(J + '\' + Dir);
  var U := J + '\Shared\UComun.pas';
  var Fuente := 'unit %s;'#13#10'interface'#13#10'function %s(A: Integer): ' +
      'Integer;'#13#10'implementation'#13#10'function %s(A: Integer): Integer;'#13#10'begin'#13#10'  Result := ' +
      'A;'#13#10'end;'#13#10'end.'#13#10;
  var U2 := J + '\Con Blanco\UBlanco.pas';
  EscribeCrudo(U, AUtf8(Format(Fuente, ['UComun', 'Suma', 'Suma'])));
  EscribeCrudo(U2, AUtf8(Format(Fuente, ['UBlanco', 'Resta', 'Resta'])));
  var Filas1: TArray<TArray<string>> := [
    ['PUno', '', '..\Shared', 'UComun', 'Suma'],
    ['PDos', '<SharedLib>..\Shared</SharedLib>', '$(SharedLib)', 'UComun', 'Suma'],
    ['PTres', '', '..\Con%20Blanco', 'UBlanco', 'Resta']];
  for var Fila in Filas1 do
  begin
    var N := Fila[0];
    var Props := Fila[1];
    var Ruta := Fila[2];
    var Unidad := Fila[3];
    var Fn := Fila[4];
    Crea(D, P, 'project-console', N);
    T := LeeUno(P);
    I := T.IndexOf('<Import ');
    Pon_(P, Copy(T, 1, I) + Format('<PropertyGroup>%s<DCC_UnitSearchPath>%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>'#13#10'    ', [Props, Ruta]) + T.Substring(I));
    F := D + '\' + Format('U%s.pas', [N]);
    EscribeCrudo(F, AUtf8(Format('unit U%s;'#13#10'interface'#13#10'uses %s;'#13#10'function F: ' +
        'Integer;'#13#10'implementation'#13#10'function F: Integer;'#13#10'begin'#13#10'  Result := ' +
        '%s(1);'#13#10'end;'#13#10'end.'#13#10, [N, Unidad, Fn])));
    Cfg(['command', 'add-unit', 'project', P, 'path', F]);
    Check(Format('C2 (preparacion) %s compila', [N]), Bien(Build(P, [])), '');
  end;
  var LosUni2: TArray<string> := [U, U2];
  var LosQuien2: TArray<TArray<string>> := [['UPUno.pas', 'UPDos.pas'], ['UPTres.pas']];
  for var N2 := 0 to 1 do
  begin
    var Uni := LosUni2[N2];
    var Quien := LosQuien2[N2];
    R := '';
    for var X_2 := 0 to 5 do
    begin
      R := Llama('delphi_references', ['path', Uni, 'line', 2, 'character', 10], 600);
      // el motor, parado a medias: repetir
      if not Es(R, SR_LSP_ENGINE_STOPPED) then
        Break;
    end;
    Check(Format('C2 references de %s ve a sus consumidores: %s (ROJO: el de la propiedad y el del %%20, no)',
      [ExtractFileName(Uni), string.Join(', ', Quien)]), TraeTodas(TJson.De(R)['confirmed'].Txt, Quien), Copy(R, 1, 700));
  end;
  // ...y fix-references no da por perdida una ruta con $(Platform) y $(Config) que existe
  Crea(D, P, 'project-console', 'PRutas');
  for var Pl in ['Win32', 'Win64'] do
    CreaCarpeta(J + '\libp\' + Pl + '\Debug');
  T := LeeUno(P);
  I := T.IndexOf('<Import ');
  Pon_(P, Copy(T, 1, I) + '<PropertyGroup><LibP>..\libp\Win32;..\nohay</LibP><DCC_UnitSearchPath>..\libp\$(Platform)\$(Config);$(LibP);..\perdida;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>'#13#10'    ' + T.Substring(I));
  R := Cfg(['command', 'fix-references', 'project', P]);
  Check('C2 control: fix-references nombra solo la ruta que no existe', Es(R, SN_ARREGLA_RUTAS_FMT) and
    R.Contains('perdida') and not R.Contains('$(Platform)') and not R.Contains('$(LibP)'), Copy(R, 1, 500));
  // C4
  Crea(D, P, 'project-package', 'PPaq');
  R := Cfg(['command', 'set-output', 'project', P, 'output', 'Compiled']);
  var Ok := Bien(Build(P, []));
  var Donde := Ordena(Cada(Ficheros(D, '*.bpl', True) + Ficheros(D, '*.dcp', True), function(F: string): string
begin
  Result := F.Substring(Length(D) + 1).ToLower;
end));
  Check('C4 set-output de un paquete: el .bpl y el .dcp en su carpeta nueva, y lo dice (ROJO: en Win64\Debug)', Ok and
    Iguales(Donde, ['compiled\win64\debug\ppaq.bpl', 'compiled\win64\debug\ppaq.dcp']) and R.Contains('DCC_BplOutput'),
    Dice([Junta(Donde), Copy(R, 1, 500)]));
  // C7
  var CFG_2 := 'Producción';
  Crea(D, P, 'project-console', 'PConf');
  Pon_(P, LeeUno(P).Replace('Include="Release"', Format('Include="%s"', [CFG_2])).Replace('''$(Config)''==''Release''',
    Format('''$(Config)''==''%s''', [CFG_2])));
  R := Build(P, ['config', CFG_2]);
  Check('C7 una configuracion con acento compila (ROJO: BUILD-015)', Bien(R) and
    (Ficheros(D + '\Win64\' + CFG_2, '*.exe') <> nil), Copy(R, 1, 400));
  R := Build(P, ['config', 'Mala"; calc']);
  Check('C7 control: una con comillas y punto y coma, negada', Abre(R, SR_BUILD_CONFIG_FMT), Copy(R, 1, 300));
  // C8
  Crea(D, P, 'project-console', 'Ventas');
  var Q := D + '\Ventas (copia).dproj';
  Pon_(Q, LeeUno(P));
  var G := J + '\G.groupproj';
  Escribe(G, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'    <PropertyGroup>'#13#10'  ' +
      '      <ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid>'#13#10'    </PropertyGroup>'#13#10'    ' +
      '<ItemGroup>'#13#10'    </ItemGroup>'#13#10 + string.Join('', Cada(['Build', 'Clean', 'Make'], function(X: string): string
begin
  Result := Format('    <Target Name="%s">'#13#10'        <CallTarget Targets=""/>'#13#10'    </Target>'#13#10, [X]);
end)) + '</Project>'#13#10);
  R := Cfg(['command', 'add-project', 'project', G, 'path', Q]);
  var LosNombres := Todas(LeeUno(G), '<Target Name="([^"]+)"');
  Check('C8 add-project de "Ventas (copia)": ningun target con un caracter que msbuild niega (ROJO: MSB5016)',
    not Fallo(R) and (Length(LosNombres) = 6) and not Alguno(LosNombres, function(const N: string): Boolean
begin
  Result := N.IndexOfAny(['$', '@', '(', ')', '%', '*', '?', '.']) >= 0;
end),
    Dice([Junta(LosNombres), Copy(R, 1, 300)]));
  R := Cfg(['command', 'remove-project', 'project', G, 'path', Q]);
  Check('C8 ...y remove-project lo quita con sus targets', not Fallo(R) and
    (Length(Todas(LeeUno(G), '<Target Name=')) = 3) and not LeeUno(G).Contains('Ventas'),
    Dice([Copy(R, 1, 300), Cola(LeeUno(G), 700)]));
  // C1
  Crea(D, P, 'project-fmx', 'PAnd');
  Cfg(['command', 'add-platform', 'project', P, 'platform', 'Android']);
  R := Build(P, ['platform', 'Android', 'target', 'Deploy']);
  // si no hay SDK de Android, no se mide; con el, el primer Deploy tiene que salir: "esta maquina no despliega" lo decia el
  // propio servidor que se prueba (revisor de baterias de la 1.38)
  if SdkPorDefecto(Srv, 'Android') = '' then
    Writeln('NOTA: C1 no se mide: esta maquina no tiene un SDK de Android')
  else if not Bien(R) then
    Check('C1 (preparacion) el Deploy de Android sale', False, Copy(R, 1, 400))
  else
  begin
    Cfg(['command', 'add-platform', 'project', P, 'platform', 'Android64']);
    R := Build(P, ['platform', 'Android64', 'target', 'Deploy']);
    Check('C1 el Deploy de la segunda plataforma Android sale, con sus jars (ROJO: E8712)', Bien(R) and
      (Length(Todas(LeeUno(P), '<EnabledSysJars')) = 2), Copy(R, 1, 600));
  end;
  // ...y con unas claves del proyecto sin minSdkVersion, un grupo nuestro, no uno por Deploy
  Crea(D, P, 'project-fmx', 'PClaves');
  Cfg(['command', 'add-platform', 'project', P, 'platform', 'Android']);
  T := LeeUno(P);
  I := T.IndexOf('<Import ');
  Pon_(P, Copy(T, 1, I) + '<PropertyGroup ' +
      'Condition="''$(Platform)''==''Android''"><VerInfo_Keys>package=com.prueba.claves;apiKey=</VerInfo_Keys></PropertyGroup>'#13#10'    ' + T.Substring(I));
  var Grupos: TArray<string> := nil;
  for var X_2 := 0 to 1 do
  begin
    R := Build(P, ['platform', 'Android', 'target', 'Deploy']);
    Grupos := Grupos + [IntToStr(Veces('<EnabledSysJars', LeeUno(P)))];
  end;
  Check('C1 control: dos Deploy con claves propias sin minSdkVersion, un solo grupo',
    Iguales(Grupos, [IntToStr(1), IntToStr(1)]), Dice([Junta(Grupos), Copy(R, 1, 300)]));
end;

initialization
  Apunta('paisaje_137_build', '1.37.0: el build y los proyectos, de la pasada del paisaje sobre todo src', TPaisaje137Build);

end.
