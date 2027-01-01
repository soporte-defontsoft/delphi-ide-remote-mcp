unit Bat.RecursosBuscados135;

{ W41/W42 del cierre de la 1.35 (H7 y H8 de la ronda 4, MEDIDOS): donde buscan un recurso dcc y brcc32, y donde lo
  buscaba la puerta del build.

    R1 (H8) un ($R ..\fuera\s.res) que no esta junto al fuente, con <DCC_ResourcePath>..\</DCC_ResourcePath>: dcc lo
       busca en su ResourcePath y lo encuentra fuera de la jaula: negado (BUILD-028) y la marca no va al exe (ROJO: va)
    R2 (H7) <BRCC_OutputDir>..</BRCC_OutputDir> y un senuelo bajo Condition="Exists('no_existe')" que la puerta leia el
       ultimo; <Icon_MainIcon>..\x.ico</Icon_MainIcon>: desde el proyecto y desde el senuelo queda dentro, desde la carpeta
       del .vrc que aplica msbuild, fuera: negado (BUILD-050) y la marca no va al .res (ROJO: va)
    C1 control (regla 7): un ($R sub\r.res) que dcc encuentra por <DCC_ResourcePath> dentro de la jaula compila
    R3 (ronda 6, MEDIDO) ($L ..\fuera\secreto.obj) con <DCC_ObjPath>..</DCC_ObjPath>: dcc lo busca por su ObjPath y
       abre el de fuera de toda raiz: negado (BUILD-028) (ROJO: E2045, lo abrio)
    R4 ...lo mismo SIN extension: la puerta prueba las de un objeto (.obj de Windows, .o de Android y Linux)
    R5 (ronda 7, MEDIDO) un ($R) relativo que dcc encuentra por la BIBLIOTECA de la plataforma ($(DelphiLibraryPath)),
       fuera de toda raiz: negado (BUILD-028) (ROJO: la marca en el exe)
    R6 ...lo mismo con un ($I) (ROJO: dcc abrio el .inc de fuera)

  De tests\python\test_recursos_buscados_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRecursosBuscados135 = class(TPrueba)
  strict private
    Marca: string;
    function ResCon(const Datos: string): string;
    function IcoCon(const Datos: string): string;
    procedure Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Extra: string = '');
    procedure ConR(const D: string; const Nombre: string; const Directiva: string);
    function MarcaEn(const D: string): string;
    function Entrada(Tipo: Integer; Nombre: Integer; const Cuerpo: string; Banderas: Integer; Idioma: Integer): string;
  public
    procedure Mide; override;
  end;

{ Un .res con un RCDATA 1 de esos datos (el formato de un .res de 32 bits). }
function TRecursosBuscados135.ResCon(const Datos: string): string;
begin
  // la primera, la nula que abre todo .res de 32 bits: banderas e idioma a cero
  Result := Entrada(0, 0, '', 0, 0) + Entrada(10, 1, Datos, 48, 1033);
end;

{ Un .ico de 1x1 de 32 bits con los datos de la marca detras de su mapa de bits (cuenta en su tamano). }
function TRecursosBuscados135.IcoCon(const Datos: string): string;
begin
  var Bmp := Empaqueta('<IiiHHIIiiII', [40, 1, 2, 1, 32, 0, 0, 0, 0, 0, 0]) + #0#0#0#0 + #0#0#0#0 + Datos;
  Result := Empaqueta('<HHH', [0, 1, 1]) + Empaqueta('<BBBBHHII', [1, 1, 0, 0, 1, 32, Length(Bmp), 22]) + Bmp;
end;

{ Un proyecto de consola con extra (XML) ANTES del primer Import: el ResourcePath de dcc y la carpeta del .vrc se componen en grupos estaticos de los targets, por orden de documento (lo de detras llega tarde). }
procedure TRecursosBuscados135.Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Extra: string = '');
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D], 180);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var P := D + '\' + Nombre + '.dproj';
  if Extra <> '' then
  begin
    var X := TextoUtf8(P);
    var I := X.IndexOf('<Import ');
    EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(Copy(X, 1, I) + Extra + #13#10'    ' + X.Substring(I)));
  end;
  ASale1 := D;
  ASale2 := P;
end;

procedure TRecursosBuscados135.ConR(const D: string; const Nombre: string; const Directiva: string);
begin
  var Dpr := D + '\' + Nombre + '.dpr';
  var T := TextoUtf8(Dpr);
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(T, '{$APPTYPE CONSOLE}', '{$APPTYPE CONSOLE}'#13#10 + Directiva, [])));
end;

function TRecursosBuscados135.MarcaEn(const D: string): string;
begin
  for var F in Ficheros(D, '*.*', True) do
  begin
    if (F.ToLower.EndsWith('.exe') or F.ToLower.EndsWith('.res')) and Crudo(F).Contains(Marca) then
      Exit(F);
  end;
  Result := '';
end;

function TRecursosBuscados135.Entrada(Tipo: Integer; Nombre: Integer; const Cuerpo: string; Banderas: Integer; Idioma: Integer): string;
begin
  var Cab := Empaqueta('<IIHHHHIHHII', [Length(Cuerpo), 32, 65535, Tipo, 65535, Nombre, 0, Banderas, Idioma, 0, 0]);
  Result := Cab + Cuerpo + StringOfChar(#0, (4 - (Length(Cuerpo) mod 4)) mod 4);
end;

procedure TRecursosBuscados135.Mide;
var
  Caso: string;
  Directiva: string;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  Marca := 'MARCA-W41-W42-NO-DEBE-SALIR';
  Arranca([], 600);
  EscribeCrudo(Fuera + '\s.res', ResCon(Marca));
  var D: string;
  var P: string;
  Proyecto(D, P, 'R1', '<PropertyGroup><DCC_ResourcePath>..\</DCC_ResourcePath></PropertyGroup>');
  ConR(D, 'R1', '{$R ..\fuera\s.res}');
  var R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 600);
  Check('R1 (H8) {$R ..\fuera\s.res} por el ResourcePath de dcc: negado (BUILD-028) y la marca no va al exe (ROJO: va)',
    Abre(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
  EscribeCrudo(Base + '\x.ico', IcoCon(Marca));
  Proyecto(D, P, 'R2', '<PropertyGroup><BRCC_OutputDir>..</BRCC_OutputDir><Icon_MainIcon>..\x.ico</Icon_MainIcon></PropertyGroup><PropertyGroup Condition="Exists(''no_existe'')"><BRCC_OutputDir>deco</BRCC_OutputDir></PropertyGroup>');
  CreaCarpeta(D + '\deco');
  EscribeCrudo(D + '\x.ico', IcoCon('inocente'));
  R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 600);
  Check('R2 (H7) el icono desde la carpeta del .vrc que aplica msbuild, no la del senuelo: negado (BUILD-050) y la ' +
      'marca no va al .res (ROJO: va)', Abre(R, SR_BUILD_LECTURA_FUERA_FMT) and (MarcaEn(Jaula) = ''),
    Dice([Copy(R, 1, 300), MarcaEn(Jaula)]));
  Proyecto(D, P, 'C1', '<PropertyGroup><DCC_ResourcePath>sub;$(DCC_ResourcePath)</DCC_ResourcePath></PropertyGroup>');
  CreaCarpeta(D + '\sub');
  EscribeCrudo(D + '\sub\r.res', ResCon('dentro'));
  ConR(D, 'C1', '{$R r.res}');
  R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 600);
  Check('C1 control: un {$R r.res} que dcc encuentra por DCC_ResourcePath dentro de la jaula compila',
    TJson.De(R)['success'].Si, Copy(R, 1, 300));
  // R3/R4 (ronda 6): un {$L} relativo que no esta junto al fuente lo busca dcc por su ObjPath (DCC_ObjPath y la biblioteca,
  // CodeGear.Delphi.Targets 49-50): desde el proyecto ..\fuera\secreto.obj cae en la jaula (y no existe); desde DCC_ObjPath=..
  // cae fuera. dcc lo ABRE: E2045 Bad object file format, citandolo
  EscribeCrudo(Fuera + '\secreto.obj', Marca + ' no es un objeto');
  var Filas1: TArray<TArray<string>> := [
    ['R3', '{$L ..\fuera\secreto.obj}'],
    ['R4', '{$L ..\fuera\secreto}']];
  for var Fila in Filas1 do
  begin
    Caso := Fila[0];
    Directiva := Fila[1];
    Proyecto(D, P, Caso, '<PropertyGroup><DCC_ObjPath>..</DCC_ObjPath></PropertyGroup>');
    ConR(D, Caso, Directiva);
    R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 600);
    Check(Format('%s (ronda 6) %s por el ObjPath de dcc (DCC_ObjPath=..), fuera de toda raiz: negado (BUILD-028) (ROJO: ' +
        'dcc lo abria, E2045 lo cita)', [Caso, Directiva]), Abre(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and not R.Contains('E2045'),
      Copy(R, 1, 300));
  end;
  // R5/R6 (ronda 7, revisor del diff): dcc busca un {$R} / {$I} relativo que no esta junto al fuente tambien en la BIBLIOTECA
  // de la plataforma ($(DelphiLibraryPath) en su ResourcePath e IncludePath: <raiz del IDE>\lib\<plat>\ <config>). Un nombre
  // que sube tantos niveles como tiene esa carpeta cae, desde el fuente, DENTRO de la jaula (y no existe) y, desde la
  // biblioteca, FUERA de toda raiz, donde si existe. La profundidad, de la raiz del IDE (el registro, mc.raiz_del_ide), no
  // tecleada
  var Raiz := RaizInstalada;
  var Subidas := Length(Raiz.Split(['\'])) - 1 + 3;
  var MismoDisco := (ExtractFileDrive(Raiz).ToLower = ExtractFileDrive(Fuera).ToLower);
  EscribeCrudo(Fuera + '\lib7.res', ResCon(Marca));
  EscribeDos(Fuera + '\inc7.inc', 'const SecretoR6 = 7;'#13#10);
  if not MismoDisco then
    Writeln('NOTA: R5 y R6 no se miden: el IDE y la carpeta temporal estan en discos distintos')
  else
    for var Letra in ['R', 'I'] do
    begin
      Caso := (if Letra = 'R' then 'R5' else 'R6');
      var Sube := Jaula + '\' + Caso.ToLower;
      for var K := 0 to Subidas - 3 do
        Sube := Sube + Format('\n%d', [K]);
      CreaCarpeta(Sube);
      D := Sube + '\' + Caso;
      Llama('delphi_create', ['kind', 'project-console', 'name', Caso, 'dir', D], 180);
      Directiva := '{$' + Letra + ' ' + DupeString('..\', Subidas) +
        (Fuera + (if Letra = 'R' then '\lib7.res' else '\inc7.inc')).Substring(Length(ExtractFileDrive(Fuera)) + 1) + '}';
      ConR(D, Caso, Directiva);
      R := Llama('delphi_build', ['project', D + '\' + Caso + '.dproj', 'platform', 'Win64'], 600);
      Check(Format('%s (ronda 7) un {$%s } relativo que dcc encuentra por la BIBLIOTECA de la plataforma, fuera de toda raiz: ' +
        'negado (BUILD-028) (ROJO: la marca en el exe / dcc abrio el .inc de fuera)', [Caso, Letra]),
        Abre(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and (MarcaEn(D) = ''), Dice([Copy(R, 1, 300), MarcaEn(D)]));
    end;
end;

initialization
  Apunta('recursos_buscados_135', '1.35 (W41/W42): donde buscan un recurso dcc y brcc32, la puerta tambien',
    TRecursosBuscados135);

end.
