unit Bat.BancoRename.Proyectos;

{ Los proyectos pequenos del banco del renombrado: como se declaran (los casos estan en Bat.BancoRename.Casos*), como se escriben
  en disco, y que hace cada uno. El juez de un rename es el COMPILADOR y lo que el programa escribe, no un texto de la respuesta.
  De tests\python\banco_rename\arnes.py. }

interface

uses
  Bat.Arnes;

type
  TFicheroDeProyecto = record
    Ruta, Texto: string;
    TrasElDproj: Boolean; // se escribe despues de los .dproj: lo cambia o lo sustituye
  end;

  TProyectoDePrueba = class
    Ficheros: TArray<TFicheroDeProyecto>;
    Programas, Busca: TArray<string>;
    Marco: string;
    SinDproj: Boolean;
    procedure Escribe(const ABase: string);
    { Los casos de varios proyectos que comparten algo: en UN project group, el alcance de un rename. }
    procedure EscribeGrupo(const ABase: string);
    { Lo que hace cada programa, compilado con dcc a pelo y ejecutado: lo que escribe, o por que no compila. }
    function LoQueHace(const ABase: string; const ANombres: TArray<string>): TArray<string>;
  end;

  TCasoDeRename = record
    Clave, Fichero, Trozo, Nombre, Nuevo: string;
    EnGrupo: Boolean;
    Proyecto: TProyectoDePrueba;
  end;

  TDeclara = procedure;

const
  NO_COMPILA = 'NO COMPILA: ';
  NO_EJECUTA = 'NO EJECUTA ';

var
  { El dcc64 de la instalacion activa: lo pone la bateria. }
  Dcc: string;

{ Cada unidad de casos apunta sus rutinas, y se declaran al pedirlos. }
procedure Casos(const ADeclaran: array of TDeclara);
function LosCasos: TArray<TCasoDeRename>;

{ Un proyecto nuevo: lo que sigue es suyo, y los casos que van detras, sobre el. }
procedure Proyecto;
procedure F(const ARuta, ATexto: string; ATrasElDproj: Boolean = False);
{ Los mismos ficheros que el proyecto de antes. }
procedure Igual(const ARutas: TArray<string>);
{ Sin esto, App/P.dpr. }
procedure Programas(const ARutas: TArray<string>);
procedure Busca(const ACarpetas: TArray<string>);
procedure Marco(const AMarco: string);
procedure SinDproj;
procedure Caso(const AClave, AFichero, ATrozo, ANombre, ANuevo: string; AEnGrupo: Boolean = False);

{ ---- a mano, para la bateria que monta sus propios proyectos ---- }
{ En disco: UTF-8 con BOM si no es ASCII, y saltos CRLF; con las carpetas que falten. }
procedure Esc(const ARuta, ATexto: string);
{ El .dproj de ese programa, ya escrito: los DCCReference salen de su uses. }
procedure EscribeElDproj(const ABase, APrograma: string; const ABusca: TArray<string>; const ADefine: string = '';
  const AMain: string = ''; const AMarco: string = 'None'; const ATipo: string = 'Application');
{ El project group con el .dproj de cada programa: el alcance de un rename. }
procedure EscribeElGrupo(const ABase, ANombre: string; const AProgramas: TArray<string>);
{ Compilado con dcc a pelo y ejecutado: lo que escribe, o por que no compila; y sus avisos (W1010...). }
function CompilaYCorre(const ABase, APrograma: string; const ABusca: TArray<string>; const ADefine: string = ''): string; overload;
function CompilaYCorre(const ABase, APrograma: string; const ABusca: TArray<string>; const ADefine: string;
  out AAvisos: TArray<string>): string; overload;
{ path, line y character de AIdent en la primera linea que lleva AAguja, desde ella. }
function DondeEsta(const ABase, ARel, AAguja, AIdent: string): TJson;
{ Cada fichero con lo que lleva (su resumen), menos la papelera y _out: para ver si algo ha cambiado. }
function Foto(const ABase: string): TArray<string>;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.SyncObjs, System.RegularExpressions, System.Generics.Collections, System.Hash, Bat.Prueba;

{$TEXTBLOCK LF}

var
  Declaran: TArray<TDeclara>;
  Declarados: TArray<TCasoDeRename>;
  Todos: TObjectList<TProyectoDePrueba>;
  Numero: Integer;

procedure Casos(const ADeclaran: array of TDeclara);
begin
  for var D in ADeclaran do
    Declaran := Declaran + [D];
end;

function LosCasos: TArray<TCasoDeRename>;
begin
  if Declarados = nil then
    for var D in Declaran do
      D();
  Result := Declarados;
end;

procedure Proyecto;
begin
  var P := TProyectoDePrueba.Create;
  P.Programas := ['App/P.dpr'];
  P.Marco := 'None';
  Todos.Add(P);
end;

procedure F(const ARuta, ATexto: string; ATrasElDproj: Boolean);
var
  X: TFicheroDeProyecto;
begin
  X.Ruta := ARuta;
  X.Texto := ATexto + #10;
  X.TrasElDproj := ATrasElDproj;
  Todos.Last.Ficheros := Todos.Last.Ficheros + [X];
end;

procedure Igual(const ARutas: TArray<string>);
begin
  for var R in ARutas do
    for var X in Todos[Todos.Count - 2].Ficheros do
      if X.Ruta = R then
        Todos.Last.Ficheros := Todos.Last.Ficheros + [X];
end;

procedure Programas(const ARutas: TArray<string>);
begin
  Todos.Last.Programas := ARutas;
end;

procedure Busca(const ACarpetas: TArray<string>);
begin
  Todos.Last.Busca := ACarpetas;
end;

procedure Marco(const AMarco: string);
begin
  Todos.Last.Marco := AMarco;
end;

procedure SinDproj;
begin
  Todos.Last.SinDproj := True;
end;

procedure Caso(const AClave, AFichero, ATrozo, ANombre, ANuevo: string; AEnGrupo: Boolean);
var
  C: TCasoDeRename;
begin
  C.Clave := AClave;
  C.Fichero := AFichero;
  C.Trozo := ATrozo;
  C.Nombre := ANombre;
  C.Nuevo := ANuevo;
  C.EnGrupo := AEnGrupo;
  C.Proyecto := Todos.Last;
  Declarados := Declarados + [C];
end;

{ En disco: UTF-8 con BOM si no es ASCII, y saltos CRLF. }
procedure Pon(const ABase, ARuta, ATexto: string);
begin
  Esc(TPath.GetFullPath(ABase + '\' + ARuta.Replace('/', '\')), ATexto);
end;

procedure Esc(const ARuta, ATexto: string);
begin
  var T := string.Join(#13#10, ATexto.Replace(#13#10, #10).Split([#10]));
  var B := TEncoding.UTF8.GetBytes(T);
  if Length(B) <> Length(T) then
    B := TEncoding.UTF8.GetPreamble + B;
  Bat.Arnes.Escribe(ARuta, B);
end;

procedure EscribeElDproj(const ABase, APrograma: string; const ABusca: TArray<string>; const ADefine, AMain, AMarco, ATipo: string);
const
  DPROJ = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <ProjectGuid>{A0000000-0000-0000-0000-%0:.12d}</ProjectGuid>
            <MainSource>%1:s</MainSource>
            <Base>True</Base>
            <Config Condition="'$(Config)'==''">Debug</Config>
            <TargetedPlatforms>3</TargetedPlatforms>
            <AppType>Console</AppType>
            <FrameworkType>%2:s</FrameworkType>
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
            <DCC_UnitSearchPath>%3:s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>
            <DCC_Define>%5:s;$(DCC_Define)</DCC_Define>
        </PropertyGroup>
        <ItemGroup>
            <DelphiCompile Include="$(MainSource)">
                <MainSource>MainSource</MainSource>
            </DelphiCompile>
    %4:s        <BuildConfiguration Include="Base">
                <Key>Base</Key>
            </BuildConfiguration>
            <BuildConfiguration Include="Debug">
                <Key>Cfg_1</Key>
                <CfgParent>Base</CfgParent>
            </BuildConfiguration>
        </ItemGroup>
        <ProjectExtensions>
            <Borland.Personality>Delphi.Personality.12</Borland.Personality>
            <Borland.ProjectType>%6:s</Borland.ProjectType>
            <BorlandProject>
                <Delphi.Personality>
                    <Source>
                        <Source Name="MainSource">%1:s</Source>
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

    ''';
begin
  var Refs := '';
  var Dpr := TPath.GetFullPath(ABase + '\' + APrograma.Replace('/', '\'));
  if TFile.Exists(Dpr) then
    for var M in TRegEx.Matches(TFile.ReadAllText(Dpr, TEncoding.UTF8), '\b([\w.]+)\s+in\s+''([^'']+)''(?:\s*\{(\w+)\})?') do
      if M.Groups.Count > 3 then
        Refs := Refs + Format('        <DCCReference Include="%s">'#10'            <Form>%s</Form>'#10'        </DCCReference>'#10,
          [M.Groups[2].Value, M.Groups[3].Value])
      else
        Refs := Refs + Format('        <DCCReference Include="%s"/>'#10, [M.Groups[2].Value]);
  var Rutas: string := '.';
  if ABusca <> nil then
    Rutas := string.Join(';', ABusca);
  Pon(ABase, TPath.ChangeExtension(APrograma, '.dproj'), Format(DPROJ, [TInterlocked.Increment(Numero),
    UnoUOtro(AMain, TPath.GetFileName(Dpr)), AMarco, Rutas, Refs, ADefine, ATipo]));
end;

procedure EscribeElGrupo(const ABase, ANombre: string; const AProgramas: TArray<string>);
const
  GRUPO = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <ProjectGuid>{B0000000-0000-0000-0000-%.12d}</ProjectGuid>
        </PropertyGroup>
        <ItemGroup>
    %s    </ItemGroup>
        <ProjectExtensions>
            <Borland.Personality>Default.Personality.12</Borland.Personality>
            <Borland.ProjectType/>
            <BorlandProject>
                <Default.Personality.12/>
            </BorlandProject>
        </ProjectExtensions>
        <Import Project="$(BDS)\Bin\CodeGear.Group.Targets" Condition="Exists('$(BDS)\Bin\CodeGear.Group.Targets')"/>
    </Project>

    ''';
begin
  var Suyos := '';
  for var P in AProgramas do
    Suyos := Suyos + Format('        <Projects Include="%s">'#10'            <Dependencies/>'#10'        </Projects>'#10,
      [TPath.ChangeExtension(P.Replace('/', '\'), '.dproj')]);
  Pon(ABase, ANombre, Format(GRUPO, [TInterlocked.Increment(Numero), Suyos]));
end;

procedure TProyectoDePrueba.EscribeGrupo(const ABase: string);
begin
  EscribeElGrupo(ABase, 'Grupo.groupproj', Programas);
end;

procedure TProyectoDePrueba.Escribe(const ABase: string);
begin
  for var Tras in [False, True] do
  begin
    for var X in Ficheros do
      if X.TrasElDproj = Tras then
        // (@BASE@: la carpeta del caso, para el programa que lo juzga desde FUERA de la jaula)
        Pon(ABase, X.Ruta, X.Texto.Replace('@BASE@', ABase));
    if not Tras and not SinDproj then
      for var P in Programas do
        EscribeElDproj(ABase, P, Busca, '', '', Marco);
  end;
end;

function CompilaYCorre(const ABase, APrograma: string; const ABusca: TArray<string>; const ADefine: string): string;
var
  Avisos: TArray<string>;
begin
  Result := CompilaYCorre(ABase, APrograma, ABusca, ADefine, Avisos);
end;

function CompilaYCorre(const ABase, APrograma: string; const ABusca: TArray<string>; const ADefine: string;
  out AAvisos: TArray<string>): string;
var
  Codigo: DWORD;
begin
  var Dpr := TPath.GetFullPath(ABase + '\' + APrograma.Replace('/', '\'));
  var Nombre := TPath.GetFileNameWithoutExtension(Dpr);
  var Sale := ABase + '\_out\' + Nombre;
  if TDirectory.Exists(Sale) then
    Borra(Sale);
  ForceDirectories(Sale);
  var Donde := TPath.GetDirectoryName(Dpr);
  var Orden := Format('"%s" -Q -B -NSSystem;Winapi;Vcl;Data;Xml "-E%s" "-N0%1:s"', [Dcc, Sale]);
  if ABusca <> nil then
  begin
    var Rutas: TArray<string> := nil;
    for var B in ABusca do
      Rutas := Rutas + [TPath.GetFullPath(Donde + '\' + B)];
    Orden := Orden + Format(' "-U%s" "-I%0:s"', [string.Join(';', Rutas)]);
  end;
  if ADefine <> '' then
    Orden := Orden + ' -D' + ADefine;
  var S := Corre(Orden + ' ' + TPath.GetFileName(Dpr), Donde, [], Codigo, 120);
  AAvisos := Menos(Todas(S, '\bW\d{4}\b'), nil);
  if Codigo <> 0 then
  begin
    var Errores: TArray<string> := nil;
    for var L in S.Replace(#13, '').Split([#10]) do
      if TRegEx.IsMatch(L, '(Error|Fatal|error|fatal)[: ]') then
        Errores := Errores + [L];
    Exit(NO_COMPILA + Copy(string.Join(' | ', Errores), 1, 400));
  end;
  if not TFile.Exists(Sale + '\' + Nombre + '.exe') then
    Exit('compilado (sin exe)');
  try
    Result := Corre('"' + Sale + '\' + Nombre + '.exe"', Sale, [], Codigo, 20).Replace(#13, '').Trim.Replace(#10, ' / ');
    if Codigo <> 0 then
      Result := Result + Format(' [rc %d]', [Codigo]);
  except
    on E: Exception do
      Result := NO_EJECUTA + E.Message;
  end;
end;

function DondeEsta(const ABase, ARel, AAguja, AIdent: string): TJson;
begin
  var Fichero := ABase + '\' + ARel.Replace('/', '\');
  var Suyas := TextoUtf8(Fichero).Split([#10]);
  for var I := 0 to High(Suyas) do
    if Suyas[I].Contains(AAguja) then
    begin
      var Desde := Suyas[I].IndexOf(AAguja);
      var M := TRegEx.Match(Suyas[I].Substring(Desde), '(?i)(?<!\w)' + TRegEx.Escape(AIdent) + '(?!\w)');
      Exige(M.Success, AIdent + ' no esta en: ' + Suyas[I]);
      Exit(Dic(['path', Fichero, 'line', I, 'character', Desde + M.Index - 1 + Ord(Length(AIdent) > 1)]));
    end;
  raise EBateria.Create(AAguja + ' no esta en ' + Fichero);
end;

function Foto(const ABase: string): TArray<string>;
begin
  Result := Cada(LosQue(Debajo(ABase),
    function(const F: string): Boolean
    begin
      Result := not ExtractFileDir(F).Contains('__delphi') and not ExtractFileDir(F).Contains('_out');
    end),
    function(F: string): string
    begin
      Result := F + '|' + Sha256De(Crudo(F));
    end);
end;

{ Lo que la DLL de un caso ensena FUERA con cada uno de esos nombres ('' si no es una DLL): tambien es su salida, y quien la carga
  por su nombre no vuelve a compilar con ella. }
function Exporta(const ADll: string; const ANombres: TArray<string>): string;
begin
  Result := '';
  if not TFile.Exists(ADll) then
    Exit;
  var H := LoadLibrary(PChar(ADll));
  if H = 0 then
    RaiseLastOSError;
  try
    for var N in ANombres do
      if GetProcAddress(H, PAnsiChar(AnsiString(N))) <> nil then
        Result := Result + ',' + N;
  finally
    FreeLibrary(H);
  end;
  Result := ' exporta ' + Result.Substring(1);
end;

function TProyectoDePrueba.LoQueHace(const ABase: string; const ANombres: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var P in Programas do
    Result := Result + [CompilaYCorre(ABase, P, Busca) + Exporta(ABase + '\_out\P\P.dll', ANombres)];
end;

initialization
  Todos := TObjectList<TProyectoDePrueba>.Create;

finalization
  Todos.Free;

end.
