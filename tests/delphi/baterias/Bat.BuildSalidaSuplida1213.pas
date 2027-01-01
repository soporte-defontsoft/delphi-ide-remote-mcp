unit Bat.BuildSalidaSuplida1213;

{ Las salidas que el proyecto no declara las SUPLE el build (1.21.3). Hasta la
  1.21.2 un proyecto sin DCC_DcuOutput (o un paquete sin DCC_BplOutput /
  DCC_DcpOutput) para la plataforma y config del build se rechazaba con
  BUILD-030: sin ellas dcc deja cada .dcu junto a su fuente - los de un
  componente instalado o de una referencia, FUERA del proyecto - y el .bpl y el
  .dcp en las carpetas globales del IDE. Medido el 21-oct-2026 en la VM 13.2:
  un proyecto real de veinte anos (sin DCC_DcuOutput desde siempre) compilaba en
  el IDE, que dejo 14 .dcu de un componente en Program Files, y aqui no. Desde la
  1.21.3 el build pone
  el mismo esas carpetas en la linea de msbuild (la del binario de ese build,
  dentro del proyecto; .\$(Platform)\$(Config) si tampoco la hay), sin tocar el
  .dproj, y la respuesta lo dice (outputSupplied, BUILD-054). Lo que el proyecto
  declara se respeta tal cual; la .hpp (salida C++) no se suple.

    S1  sin DCC_DcuOutput: compila, outputSupplied nombra DCC_DcuOutput con la
        carpeta del exe, el .dcu de la unidad cae ahi y no junto al fuente, y el
        .dproj queda byte a byte
    S2  con DCC_DcuOutput declarada (lo que escribe delphi_create): nada
        suplido, el .dcu donde dice el proyecto (el operador manda)
    S3  EL CASO: una unidad de una REFERENCIA de solo lectura, en el search
        path, compilada desde su fuente: su .dcu cae en el proyecto y la carpeta
        de la referencia queda intacta
    S4  por plataforma: Win32 y Win64 del mismo proyecto, cada uno en su carpeta
    S5  un paquete sin DCC_BplOutput ni DCC_DcpOutput: compila, el .bpl y el
        .dcp dentro, outputSupplied nombra las dos
    S6  un paquete con salida C++ (DCC_CBuilderOutput=All, como lo crea el IDE) sin
        DCC_HppOutput: desde la 1.30 compila, la .hpp suplida dentro (antes BUILD-030)
    S7  nada en ningun sitio (ni DCC_ExeOutput): .\$(Platform)\$(Config), el exe
        junto al .dpr
    S8  target=Clean con la carpeta suplida: borra lo que borra msbuild (el exe;
        el .dcu de una unidad referenciada se queda, como en el IDE) y deja el
        fuente
    S9  un paquete que declara DCC_BplOutput y algo detras que la deja VACIA (bajo una
        condicion que no se sabe, o en un .optset): se suple, como si no la declarara.
        ROJO hasta la 1.37.0: el .bpl iba a la carpeta global del IDE, fuera de las
        raices. Su unidad NO compila, a proposito: en rojo no se escribe alli nada

  S1, S3, S4, S5 y S7 son ROJAS contra 1.21.2 (pasar su exe como argumento).

  De tests\python\test_build_salida_suplida_1213.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  UNIDAD = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'function Dos: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Dos: Integer;'#13#10'begin'#13#10'  Result := ' +
      '2;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TBuildSalidaSuplida1213 = class(TPrueba)
  strict private
    procedure Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Kind: string = 'project-console'; const UnidadLeido: string = 'UUno');
    function Sin(Xml: string; const Tags: TArray<string>): string;
    procedure Guarda(const Proyecto: string; const Xml: string; const Payload: string = '');
    function Sha(const Path: string): string;
    function Build(const Proyecto: string; const Plat: string = 'Win64'; const Target: string = 'Build'): string;
    function Compila(const R: string): Boolean;
    function Suplidas(const R: string): TJson;
    function Detalle(const R: string): string;
    function TerminaEn(const Ruta: TJson; const LaCola: string): Boolean;
    function Hay(const Dir: string; const Sub: TArray<string>): Boolean;
    function LaLista(const Dir: string; const Sub: TArray<string>): string;
  public
    procedure Mide; override;
  end;

{ Un proyecto nuevo (delphi_create) con una unidad registrada: (carpeta, .dproj, xml). }
procedure TBuildSalidaSuplida1213.Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Kind: string = 'project-console'; const UnidadLeido: string = 'UUno');
var
  Xml: string;
begin
  var Dir := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Kind, 'name', 'Fixture', 'dir', Dir]);
  Check(Nombre + ': fixture creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Proyecto := Dir + '\Fixture.dproj';
  if UnidadLeido <> '' then
  begin
    R := Llama('delphi_create', ['kind', 'unit', 'name', UnidadLeido, 'project', Proyecto, 'content',
      Format(UNIDAD, [UnidadLeido])]);
    Check(Nombre + ': unidad registrada', not Fallo(R), Copy(R, 1, 200));
  end;
  Xml := TextoUtf8(Proyecto);
  ASale1 := Dir;
  ASale2 := Proyecto;
  ASale3 := Xml;
end;

{ El .dproj sin esas propiedades, en el grupo que esten. }
function TBuildSalidaSuplida1213.Sin(Xml: string; const Tags: TArray<string>): string;
begin
  for var Tag in Tags do
    Xml := TRegEx.Replace(Xml, '\s*<' + Tag + '>[^<]*</' + Tag + '>', '');
  Result := Xml;
end;

procedure TBuildSalidaSuplida1213.Guarda(const Proyecto: string; const Xml: string; const Payload: string = '');
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8((if (Payload <> '') then Xml.Replace('</Project>', Payload +
    '</Project>') else Xml)));
end;

function TBuildSalidaSuplida1213.Sha(const Path: string): string;
begin
  Exit(HuellaDe(Path));
end;

function TBuildSalidaSuplida1213.Build(const Proyecto: string; const Plat: string = 'Win64'; const Target: string = 'Build'): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', Plat, 'config', 'Debug', 'target', Target], 600);
end;

function TBuildSalidaSuplida1213.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

{ {propiedad: carpeta) de outputSupplied, vacio si no va. }
function TBuildSalidaSuplida1213.Suplidas(const R: string): TJson;
begin
  Result := PorClave(TJson.De(R)['outputSupplied'].Lista, 'property', 'dir');
end;

function TBuildSalidaSuplida1213.Detalle(const R: string): string;
begin
  var J := TJson.De(R);
  Result := Copy(IfThen(J['errors'].Algo, J['errors'].Txt, IfThen(J['error'].Algo, J['error'].Txt, Copy(R, 1, 300))), 1, 400);
end;

function TBuildSalidaSuplida1213.TerminaEn(const Ruta: TJson; const LaCola: string): Boolean;
begin
  Result := Ruta.Txt.Replace('/', '\').ToLower.TrimRight(['\']).EndsWith(LaCola.ToLower);
end;

function TBuildSalidaSuplida1213.Hay(const Dir: string; const Sub: TArray<string>): Boolean;
begin
  Result := TFile.Exists(Dir + '\' + string.Join('\', Sub));
end;

function TBuildSalidaSuplida1213.LaLista(const Dir: string; const Sub: TArray<string>): string;
begin
  var D := Dir + '\' + string.Join('\', Sub);
  if TDirectory.Exists(D) then
    Result := Junta(Nombres(D))
  else
    Result := '(no existe) ' + D;
end;

procedure TBuildSalidaSuplida1213.Mide;
begin
  // raiz de SOLO LECTURA, hermana de BASE
  var REF := OtraCarpeta('build-salida-suplida-ref');
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_READONLY_ROOTS=' + REF], 600);
  try
    // S1: sin DCC_DcuOutput
    var Carpeta1: string;
    var Proyecto1: string;
    var Xml: string;
    Fixture(Carpeta1, Proyecto1, Xml, 's1');
    Guarda(Proyecto1, Sin(Xml, ['DCC_DcuOutput']));
    var Antes := Sha(Proyecto1);
    var R := Build(Proyecto1);
    Check('S1 sin DCC_DcuOutput compila', Compila(R), Detalle(R));
    var Sup := Suplidas(R);
    Check('S1 outputSupplied nombra DCC_DcuOutput con la carpeta del exe (s1\Win64\Debug)',
      Iguales(Sup.Textos, ['DCC_DcuOutput']) and TerminaEn(Sup['DCC_DcuOutput'], '\s1\Win64\Debug'), Sup.Txt);
    Check('S1 ...y la nota BUILD-054', Es(R, SN_BUILD_OUTPUT_SUPPLIED), Copy(R, 1, 300));
    Check('S1 el .dcu cae en la carpeta del exe, no junto al fuente', Hay(Carpeta1, ['Win64', 'Debug', 'UUno.dcu']) and
      not Hay(Carpeta1, ['UUno.dcu']), LaLista(Carpeta1, []));
    Check('S1 el .dproj no se ha tocado', Sha(Proyecto1) = Antes);
    // S2: declarada, el operador manda
    var Dir: string;
    var Proyecto: string;
    Fixture(Dir, Proyecto, Xml, 's2');
    R := Build(Proyecto);
    Check('S2 con DCC_DcuOutput declarada compila', Compila(R), Detalle(R));
    Check('S2 ...nada suplido: lo declarado se respeta', (Suplidas(R).Txt = TJson.De('{}').Txt) and
      not Es(R, SN_BUILD_OUTPUT_SUPPLIED), Copy(R, 1, 300));
    Check('S2 el .dcu donde dice el proyecto (Win64\Debug\dcu)', Hay(Dir, ['Win64', 'Debug', 'dcu', 'UUno.dcu']),
      LaLista(Dir, ['Win64', 'Debug']));
    // S3: EL CASO, una unidad de una referencia de solo lectura
    var Lib := REF + '\lib';
    CreaCarpeta(Lib);
    Escribe(Lib + '\ULib.pas', Format(UNIDAD, ['ULib']));
    var AntesRef := Nombres(Lib);
    Fixture(Dir, Proyecto, Xml, 's3', 'project-console', '');
    R := Llama('delphi_edit', ['path', Dir + '\Fixture.dpr', 'adduses', 'ULib']);
    Check('S3 fixture: el .dpr usa ULib', not Fallo(R), Copy(R, 1, 200));
    // el search path por la tool (escribe DCC_UnitSearchPath en el grupo base, antes de los Import: un PropertyGroup al final
    // del .dproj ya no llega a dcc)
    R := Llama('delphi_config', ['project', Proyecto, 'command', 'add-searchpath', 'path', Lib]);
    Check('S3 fixture: la referencia en el search path', not Fallo(R), Copy(R, 1, 300));
    Xml := TextoUtf8(Proyecto);
    Guarda(Proyecto, Sin(Xml, ['DCC_DcuOutput']));
    R := Build(Proyecto);
    Check('S3 una unidad de una referencia de solo lectura, compilada desde su fuente: compila', Compila(R), Detalle(R));
    Check('S3 su .dcu cae en el proyecto', Hay(Dir, ['Win64', 'Debug', 'ULib.dcu']), LaLista(Dir, ['Win64', 'Debug']));
    Check('S3 ...y la carpeta de la referencia queda INTACTA (ningun .dcu junto a su fuente)', Iguales(Nombres(Lib), AntesRef),
      LaLista(Lib, []));
    // S4: por plataforma
    R := Build(Proyecto1, 'Win32');
    Check('S4 Win32 del mismo proyecto compila', Compila(R), Detalle(R));
    Check('S4 ...en SU carpeta (s1\Win32\Debug), y la de Win64 sigue',
      TerminaEn(Suplidas(R)['DCC_DcuOutput'], '\s1\Win32\Debug') and Hay(Carpeta1, ['Win32', 'Debug', 'UUno.dcu']) and
      Hay(Carpeta1, ['Win64', 'Debug', 'UUno.dcu']), Suplidas(R).Txt + ' ' + LaLista(Carpeta1, ['Win32', 'Debug']));
    // S5: un paquete sin DCC_BplOutput ni DCC_DcpOutput
    Fixture(Dir, Proyecto, Xml, 's5', 'project-package', 'UPk');
    Guarda(Proyecto, Sin(Xml, ['DCC_BplOutput', 'DCC_DcpOutput']));
    R := Build(Proyecto);
    Check('S5 un paquete sin DCC_BplOutput ni DCC_DcpOutput compila', Compila(R), Detalle(R));
    Sup := Suplidas(R);
    Check('S5 outputSupplied nombra las dos', Iguales(Ordena(Sup.Textos), ['DCC_BplOutput', 'DCC_DcpOutput']), Sup.Txt);
    Check('S5 el .bpl y el .dcp dentro del proyecto', Hay(Dir, ['Win64', 'Debug', 'Fixture.bpl']) and
      Hay(Dir, ['Win64', 'Debug', 'Fixture.dcp']), LaLista(Dir, ['Win64', 'Debug']));
    // S6: salida C++ sin DCC_HppOutput: desde la 1.30 tambien se suple (un paquete NUEVO del IDE trae DCC_CBuilderOutput=All y
    // BUILD-030 lo paraba sin tocar su .dproj: informe de Fable en la VM, 27-nov-2026; David, 30-nov)
    Fixture(Dir, Proyecto, Xml, 's6', 'project-package', 'UPk6');
    Guarda(Proyecto, Xml, '<PropertyGroup><DCC_CBuilderOutput>All</DCC_CBuilderOutput></PropertyGroup>');
    R := Build(Proyecto);
    Check('S6 un paquete con salida C++ y sin DCC_HppOutput compila. ROJO antes: BUILD-030', Compila(R), Detalle(R));
    Check('S6 outputSupplied nombra la .hpp', Suplidas(R).Trae('DCC_HppOutput'), Suplidas(R).Txt);
    Check('S6 la .hpp de su unidad, dentro del proyecto; ninguna junto al fuente',
      Hay(Dir, ['Win64', 'Debug', 'UPk6.hpp']) and (LosQue(Nombres(Dir), function(const F: string): Boolean
begin
  Result := F.ToLower.EndsWith('.hpp');
end) = nil), LaLista(Dir, ['Win64', 'Debug']) + ' | ' + LaLista(Dir, []));
    // S7: nada en ningun sitio
    Fixture(Dir, Proyecto, Xml, 's7');
    Guarda(Proyecto, Sin(Xml, ['DCC_ExeOutput', 'DCC_DcuOutput']));
    R := Build(Proyecto);
    Check('S7 nada en ningun sitio compila', Compila(R), Detalle(R));
    Check('S7 ...los .dcu a .\Win64\Debug (lo del IDE) y el exe junto al .dpr',
      TerminaEn(Suplidas(R)['DCC_DcuOutput'], '\s7\Win64\Debug') and Hay(Dir, ['Win64', 'Debug', 'UUno.dcu']) and
      Hay(Dir, ['Fixture.exe']), Suplidas(R).Txt + ' ' + LaLista(Dir, []));
    // S8: Clean con la carpeta suplida
    R := Build(Proyecto1, 'Win64', 'Clean');
    Check('S8 target=Clean con la carpeta suplida: borra el exe (lo que borra msbuild) y deja el fuente', Compila(R) and
      not Hay(Carpeta1, ['Win64', 'Debug', 'Fixture.exe']) and Hay(Carpeta1, ['UUno.pas']), Detalle(R) + ' ' +
      LaLista(Carpeta1, ['Win64', 'Debug']));
    // S9: la salida de un paquete, declarada y vaciada despues
    var Filas1: TArray<TArray<string>> := [
      ['s9a', 'bajo una condicion que no se sabe', '    <PropertyGroup Condition="''$(NadieLaPone)''==''''">'#13#10'    ' +
          '    <DCC_BplOutput></DCC_BplOutput>'#13#10'    </PropertyGroup>'#13#10],
      ['s9b', 'en un .optset', '    <Import Project="vacia.optset"/>'#13#10],
      ['s9d', 'escrita <DCC_BplOutput/>', '    <PropertyGroup Condition="''$(NadieLaPone)''==''''">'#13#10'        ' +
          '<DCC_BplOutput/>'#13#10'    </PropertyGroup>'#13#10],
      ['s9c', '', '']];
    for var Fila in Filas1 do
    begin
      var Nombre := Fila[0];
      var Que := Fila[1];
      var Detras := Fila[2];
      Fixture(Dir, Proyecto, Xml, Nombre, 'project-package', 'UPk9');
      Check(Nombre + ': (control) la fixture declara DCC_BplOutput', Xml.Contains('<DCC_BplOutput>') and
        Xml.Contains('    <ItemGroup>'), Copy(Xml, 1, 300));
      Escribe(Dir + '\UPk9.pas', 'unit UPk9;'#13#10'interface'#13#10'implementation'#13#10'const'#13#10'  X: Integer = ' +
          'NoExiste;'#13#10'end.'#13#10);
      Escribe(Dir + '\vacia.optset', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'    ' +
          '<PropertyGroup>'#13#10'        <DCC_BplOutput></DCC_BplOutput>'#13#10'    </PropertyGroup>'#13#10'</Project>'#13#10);
      Guarda(Proyecto, StringReplace(Xml, '    <ItemGroup>', Detras + '    <ItemGroup>', []));
      R := Build(Proyecto);
      Sup := Suplidas(R);
      Check(Format('S9 un paquete que declara DCC_BplOutput%s: %s',
        [IfThen((Que <> ''), ' y la vacia ' + Que, ''),
        IfThen((Que <> ''), 'la suple el build, dentro del proyecto', 'no se suple')]), R.Contains('NoExiste') and
        (if (Que <> '') then TerminaEn(Sup['DCC_BplOutput'], '\' + Nombre +
        '\Win64\Debug') else (Sup.Txt = TJson.De('{}').Txt)), Sup.Txt + ' ' + Copy(R, 1, 300));
    end;
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('build_salida_suplida_1213', 'build salida suplida 1213', TBuildSalidaSuplida1213);

end.
