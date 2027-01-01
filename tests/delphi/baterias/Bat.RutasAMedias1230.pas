unit Bat.RutasAMedias1230;

{ Una ruta LEIDA de un fichero se resuelve como la lee quien la lee (A9 de la 1.23).

  Una ruta escrita en un .dproj, un .groupproj, un .rc o un form puede venir "a
  medias": "\x" (la raiz de la unidad ACTUAL de quien la lea) o "C:x" (la
  carpeta actual de esa unidad). TPath.IsPathRooted las da por completas y
  GetFullPath las resolvia contra el PROCESO del servidor - su unidad y su
  carpeta, que nadie nombro - mientras msbuild, el motor y el ayudante del
  renderizador corren en la carpeta del proyecto o del form. Con el servidor en
  otra unidad (en produccion, el servicio en C:\Windows\system32 y las raices en
  D:), el juez de los literales del render miraba en una unidad lo que el
  ayudante lee en otra, y los buscadores no veian lo que el build si. Ahora UN
  resolutor (Lsp.Rutas.RutaDesde) aplica la regla de Windows desde la carpeta de
  quien lee, y lo que no se resuelve ("X:y" de otra unidad) no se usa.

  El servidor de la bateria corre con su carpeta actual en OTRA unidad que la
  jaula (la carpeta de las baterias, en el disco del repo): sin dos unidades no
  hay roja que medir y la bateria lo dice (GUARDA); y esa carpeta sale como
  estaba.

    M1  delphi_projects: compilesAgainst sigue "\x" y "<unidad>:x" del search
        path desde la carpeta del .dproj (control: el relativo de siempre)
    M2  delphi_config view de un .groupproj: sus proyectos "\x" y "<unidad>:x",
        en su sitio y existentes (no outsideWorkspace)
    M3  delphi_styles lint: los ficheros "\x" y "<unidad>:x" de un .rc estan;
        ni faltan ni se niegan (controles: el relativo esta, y uno que falta
        de verdad sale)
    M4  delphi_designer set before=: un Caption "\x" que nombra el sistema, lo
        unico de fuera que lee el contenedor del ayudante, es DSGN-115 desde la
        unidad de su carpeta, y el form no cambia; uno de una carpeta cualquiera
        se ordena (V65 de la 1.24)
    M5  la carpeta actual del servidor sale como estaba
    M6  la puerta del build juzga un search path "\x" donde lo lee dcc, desde
        la carpeta del .dproj (en la que corre msbuild): era la unidad del
        PROCESO, y un proyecto legitimo se negaba (BUILD-050)
    M7  ...una salida "\x" (DCC_ExeOutput): se aprueba y el binario cae alli
    M8  ...un ($I \x): el fuente lo nombra desde su carpeta, "\x" desde la de
        dcc (BUILD-028 en la unidad del proceso)
    M9  ...un <Import> "\x" del .dproj: se escanea el que lee msbuild (era
        "no esta", el de la unidad del proceso)

  De tests\python\test_rutas_a_medias_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  XML_VACIO = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"></Project>'#10;

type
  TRutasAMedias1230 = class(TPrueba)
  strict private
    DPR: string;
    Dproj: string;
    Dproj0: string;
    DPR0: string;
    function SinUnidad(const P: string): string;
    procedure Guarda(const P: string; const ElTexto: string; const Nl: string = #13#10);
    function NombreDe(const Virtual_: string): string;
    procedure Paso(out ASale1: TJson; out ASale2: string; const DprLeido, DprojLeido: TFunc<string, string>);
    function EnGrupoPropio(const Xml: string): TFunc<string, string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRutasAMedias1230.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ La ruta "a medias" de raiz: \x, sin su unidad. }
function TRutasAMedias1230.SinUnidad(const P: string): string;
begin
  Result := P.Substring(Length(ExtractFileDrive(P)));
end;

procedure TRutasAMedias1230.Guarda(const P: string; const ElTexto: string; const Nl: string = #13#10);
begin
  CreaCarpeta(ExtractFileDir(P));
  Escribe(P, ElTexto.Replace(#10, Nl));
end;

function TRutasAMedias1230.NombreDe(const Virtual_: string): string;
begin
  Result := ExtractFileName(RutaReal(Virtual_).TrimRight(['\', '/']));
end;

{ El proyecto original con un cambio, y su build: (el JSON, su texto - una negativa llega como texto). }
procedure TRutasAMedias1230.Paso(out ASale1: TJson; out ASale2: string; const DprLeido, DprojLeido: TFunc<string, string>);
begin
  Escribe(DPR, Crlf(if Assigned(DprLeido) then DprLeido(DPR0) else DPR0));
  Escribe(Dproj, Crlf(if Assigned(DprojLeido) then DprojLeido(Dproj0) else Dproj0));
  var Rb := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 300);
  ASale1 := TJson.De(Rb);
  ASale2 := Rb;
end;

function TRutasAMedias1230.EnGrupoPropio(const Xml: string): TFunc<string, string>;
begin
  // tras TODOS los PropertyGroup y antes del primer ItemGroup: manda sobre lo que pone el IDE en Base, y antes de los Import
  // (tras ellos no llega a dcc)
  Result := function(S: string): string
begin
  Result := StringReplace(S, '<ItemGroup>', Format('<PropertyGroup>'#10'        %s'#10'    </PropertyGroup>'#10'    ' +
      '<ItemGroup>', [Xml]), []);
end;
end;

procedure TRutasAMedias1230.Mide;
var
  N: string;
begin
  var Unidad := ExtractFileDrive(Jaula);
  // la carpeta actual del servidor, en OTRA unidad si la hay, y siempre una vacia y suya. Era la raiz del otro disco (lo que alguien
  // dejara alli esos minutos ponia roja M5) o, con un solo disco, la de la bateria, donde el servidor crea su appdata: roja en la
  // maquina virtual (29-dic-2026)
  var Otra := EnOtraUnidad('rutas_a_medias_1230');
  var DOSUnidades := Otra <> '';
  if not DOSUnidades then
    Otra := Base + '\aqui';
  CreaCarpeta(Otra);
  if not DOSUnidades then
  begin
    // NOTA, que run_all lista entre lo que NO se midio: con 'GUARDA:' salia verde sin decirlo (revisor de baterias de la 1.27)
    Writeln(Format('NOTA M1-M9 no discriminan: la jaula y la carpeta actual del servidor estan en la misma unidad (%s); ' +
        'los checks pasan, pero no hay roja que medir', [Unidad]));
  end;
  // M1: un .dproj cuyo search path lleva las dos formas a medias y un relativo
  var Proy := Jaula + '\Proy';
  for var D in ['libA', 'libB', 'libC'] do
    CreaCarpeta(Proy + '\' + D);
  Guarda(Proy + '\P.dproj', Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  ' +
      '<PropertyGroup>'#10'    <DCC_UnitSearchPath>%s;%slibB;libC;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#10'  ' +
      '</PropertyGroup>'#10'</Project>'#10, [SinUnidad(Proy + '\libA'), Unidad]));
  // M2: un grupo con sus dos proyectos escritos a medias
  var Grupo := Jaula + '\Grupo';
  var Gproj := Grupo + '\G.groupproj';
  for N in ['P2', 'P3'] do
    Guarda(Grupo + '\' + N + '.dproj', XML_VACIO);
  Guarda(Gproj, Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <ItemGroup>'#10'    ' +
      '<Projects Include="%s"><Dependencies/></Projects>'#10'    <Projects ' +
      'Include="%sP3.dproj"><Dependencies/></Projects>'#10'  </ItemGroup>'#10'</Project>'#10,
    [SinUnidad(Grupo + '\P2.dproj'), Unidad]));
  // M3: una carpeta de estilos con un .rc que nombra sus tres ficheros
  var EST := Jaula + '\Est';
  Guarda(EST + '\Uno.style', '''
    object TStyleContainer
      object TLayout
        StyleName = 'uno'
      end
    end

    ''');
  for N in ['a.bin', 'b.bin', 'c.bin'] do
    EscribeCrudo(EST + '\' + N, 'x');
  Guarda(EST + '\Estilos.rc', Format('A RCDATA "%s"'#10'B RCDATA "%sb.bin"'#10'C RCDATA "c.bin"'#10'D RCDATA "falta.bin"'#10,
    [SinUnidad(EST + '\a.bin'), Unidad]));
  // M4: un form cuyo Caption nombra, a medias, un fichero de FUERA de la jaula
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  EscribeDos(Fuera + '\x.txt', 'x');
  var Forms := Jaula + '\Forms';
  var DFM := Forms + '\UMedias.dfm';
  Guarda(DFM, Format('object FormMedias: TFormMedias'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''%s'''#10'  ' +
      'ClientHeight = 200'#10'  ClientWidth = 300'#10'  object Button1: TButton'#10'    Left = 8'#10'    Top = 8'#10'   ' +
      ' TabOrder = 0'#10'  end'#10'  object Button2: TButton'#10'    Left = 8'#10'    Top = 40'#10'    TabOrder = ' +
      '1'#10'  end'#10'end'#10, [SinUnidad(Fuera + '\x.txt')]));
  Guarda(Forms + '\UMedias.pas', '''
    unit UMedias;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

    type
      TFormMedias = class(TForm)
        Button1: TButton;
        Button2: TButton;
      end;

    var
      FormMedias: TFormMedias;

    implementation

    {$R *.dfm}

    end.

    ''');
  // ...y otro, en su carpeta, que nombra lo que el contenedor del ayudante si lee
  var DFMSistema := Jaula + '\FormsSis\USistema.dfm';
  Guarda(DFMSistema, Format('object FormSis: TFormSis'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''%s'''#10'  ' +
      'ClientHeight = 200'#10'  ClientWidth = 300'#10'  object Button1: TButton'#10'    Left = 8'#10'    Top = 8'#10'   ' +
      ' TabOrder = 0'#10'  end'#10'  object Button2: TButton'#10'    Left = 8'#10'    Top = 40'#10'    TabOrder = ' +
      '1'#10'  end'#10'end'#10, [SinUnidad(GetEnvironmentVariable('WINDIR') + '\win.ini')]));
  Guarda(Jaula + '\FormsSis\USistema.pas', '''
    unit USistema;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

    type
      TFormSis = class(TForm)
        Button1: TButton;
        Button2: TButton;
      end;

    var
      FormSis: TFormSis;

    implementation

    {$R *.dfm}

    end.

    ''');
  var AntesOtra := Nombres(Otra);
  Arranca(['LOCALAPPDATA=' + Base + '\appdata'], 300, Otra);
  // M1
  var J := TJson.De(Llama('delphi_projects', ['root', Jaula]));
  var Contra: TArray<string> := nil;
  var Proys := DeCadaGrupo(J, 'projects');
  for var E in Proys do
  begin
    if E['name'].Txt = 'P.dproj' then
      Contra := Ordena(Cada(E['compilesAgainst'].Textos, function(C: string): string
begin
  Result := NombreDe(C);
end));
  end;
  Check('M1 (control) delphi_projects lista el .dproj de la prueba',
    Alguno(Proys, function(const E: TJson): Boolean
begin
  Result := E['name'].Txt = 'P.dproj';
end), Copy(J.Txt, 1, 400));
  Check(Format('M1 delphi_projects: compilesAgainst sigue "\x" y "%s:x" desde la carpeta del .dproj, y el relativo de siempre',
    [Unidad[1]]), Iguales(Contra, ['libA', 'libB', 'libC']), Dice([Junta(Contra), Copy(J.Txt, 1, 400)]));
  // M2
  J := TJson.De(Llama('delphi_config', ['project', Gproj]));
  var Ps := J['projects'];
  var Vistos := Cada(Ps.Lista, function(const P: TJson): string
begin
  Result := Junta([ExtractFileName(RutaReal(P['path'].Txt)), P['exists'].Txt, P['outsideWorkspace'].Txt]);
end);
  Check(Format('M2 view de un .groupproj: sus proyectos "\x" y "%s:x", en su sitio y existentes', [Unidad[1]]),
    Iguales(Vistos, [Junta(['P2.dproj', 'true', '']), Junta(['P3.dproj', 'true', ''])]),
    Dice([Junta(Vistos), Copy(J.Txt, 1, 400)]));
  // M3
  J := TJson.De(Llama('delphi_styles', ['command', 'lint', 'path', EST], 180));
  var Malos := Cada(J['rcMissingFiles'].Lista, function(const E: TJson): string
begin
  Result := Junta([E['resource'].Txt, E['missing'].Txt, Copy(E['refused'].Txt, 1, 60)]);
end);
  Check(Format('M3 delphi_styles lint: los ficheros "\x" y "%s:x" del .rc estan; ni faltan ni se niegan (y el que falta ' +
      'de verdad, si: el lint miro)', [Unidad[1]]), Iguales(Malos, [Junta(['D', 'falta.bin', ''])]),
    Dice([Junta(Malos), Copy(J.Txt, 1, 400)]));
  // M4 las tablas del disenador, antes: esta bateria tiene su propia cache (LOCALAPPDATA) y las genera desde cero; M4 esperaba
  // a la que se generaba como mucho 30 s (DSGN-051) y la generacion paso de ~14 a ~30 s (medido el 7-dic-2026, tambien con el
  // build anterior): una carrera, no una medida
  var Listas := Tablas(Srv);
  Check('M4 (preparacion) las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  var Antes := Crudo(DFMSistema);
  var R := Llama('delphi_designer', ['command', 'set', 'path', DFMSistema, 'component', 'Button2', 'before', 'Button1'], 240);
  Check('M4 un Caption "\x" que nombra el sistema: DSGN-115 (lo que el contenedor leeria desde la unidad de su carpeta) ' +
      'y el form no cambia', Abre(R, SR_DESIGNER_LITERAL_FUERA_FMT) and (Crudo(DFMSistema) = Antes), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'Button2', 'before', 'Button1'], 240);
  Check('M4b ...y uno que nombra una carpeta cualquiera se ordena: el contenedor no la lee (V65)',
    TJson.De(R)['ordered'].Txt = 'Button2', Copy(R, 1, 300));
  // M6-M9 un proyecto de consola que el servidor crea, y lo que su build lee escrito a medias
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'PMedias', 'dir', Jaula]);
  var Dprs := Ficheros(Jaula, 'PMedias.dpr', True);
  Check('M6 (preparacion) el proyecto de consola nace', Dprs <> nil, Copy(R, 1, 300));
  if Dprs <> nil then
  begin
    DPR := Dprs[0];
    Dproj := DPR.Substring(0, Length(DPR) - 4) + '.dproj';
    var Pdir := ExtractFileDir(DPR);
    Guarda(Pdir + '\lib\UMediasLib.pas', '''
      unit UMediasLib;

      interface

      function Dame: Integer;

      implementation

      function Dame: Integer;
      begin
        Result := 1;
      end;

      end.

      ''');
    Guarda(Pdir + '\inc\medias.inc', '// incluido a medias'#10);
    Guarda(Pdir + '\imp\medias.targets', '''
      <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup><MediasMarca>1</MediasMarca></PropertyGroup>
      </Project>

      ''');
    // cada paso parte del proyecto como nacio y cambia UNA cosa: la negativa de un paso no tapa la del siguiente
    DPR0 := TextoUtf8(DPR);
    Dproj0 := TextoUtf8(Dproj);
    Exige(Dproj0.Contains('<ItemGroup>') and DPR0.Contains('{$APPTYPE CONSOLE}') and DPR0.Contains('uses'),
      '''<ItemGroup>'' in DPROJ_0 and ''{$APPTYPE CONSOLE}'' in DPR_0 and (''uses'' in DPR_0)');
    var Rb: string;
    Paso(J, Rb, function(S: string): string
begin
  Result := StringReplace(S, 'uses', 'uses'#10'  UMediasLib,', []);
end, EnGrupoPropio(Format('<DCC_UnitSearchPath>%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', [SinUnidad(Pdir + '\lib')])));
    Check('M6 un search path "\x" se juzga donde lo lee dcc: el build compila (no BUILD-050)', J['success'].Si,
      Copy(Rb, 1, 400));
    Paso(J, Rb, function(S: string): string
begin
  Result := S;
end, EnGrupoPropio(Format('<DCC_ExeOutput>%s</DCC_ExeOutput>', [SinUnidad(Pdir + '\salida')])));
    Check('M7 ...una salida "\x": se aprueba y el binario cae en la carpeta del proyecto (no BUILD-029)', J['success'].Si and
      Existe(Pdir + '\salida\PMedias.exe'), Copy(Rb, 1, 400));
    Paso(J, Rb, function(S: string): string
begin
  Result := StringReplace(S, '{$APPTYPE CONSOLE}',
    Format('{$APPTYPE CONSOLE}'#10'{$I %s}', [SinUnidad(Pdir + '\inc\medias.inc')]), []);
end, nil);
    Check('M8 ...un {$I \x}: el fichero que abre dcc, dentro: compila (no BUILD-028)', J['success'].Si, Copy(Rb, 1, 400));
    Paso(J, Rb, function(S: string): string
begin
  Result := S;
end, function(S: string): string
begin
  Result := StringReplace(S, '</Project>', Format('    <Import Project="%s"/>'#10'</Project>',
    [SinUnidad(Pdir + '\imp\medias.targets')]), []);
end);
    Check('M9 ...un <Import> "\x": se escanea el que importa msbuild y compila (era "no esta")', J['success'].Si,
      Copy(Rb, 1, 400));
  end;
  // M5
  Check('M5 la carpeta actual del servidor sale como estaba', Iguales(Nombres(Otra), AntesOtra),
    Dice([Junta(AntesOtra), Junta(Nombres(Otra)), Otra]));
  Cierra(Srv); // es su carpeta actual: con el en marcha no se quita
  QuitaCarpeta(Otra);
  // con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
end;

initialization
  Apunta('rutas_a_medias_1230', 'rutas a medias 1.23.0 battery', TRutasAMedias1230);

end.
