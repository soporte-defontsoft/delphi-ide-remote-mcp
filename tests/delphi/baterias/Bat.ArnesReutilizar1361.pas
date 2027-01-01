unit Bat.ArnesReutilizar1361;

{ Lo que mira la puerta de publicar (Bat.Publica) antes de dar por buena una pasada, reutilizar la de antes o publicar un zip. Los casos son los de la
  auditoria diferencial de la 1.36.0 (D06, D07 y D12), contra los MISMOS jueces que pregunta la puerta, no contra una copia.

    B1 (D06) una pasada escribe una linea BINARIO por cada uno de los OCHO binarios del zip, los cuatro de node\ incluidos, por su ruta en el zip
    B2 control: un zip con los bytes de la pasada no tiene nada sin probar
    B3 cada binario cambiado de uno en uno se echa en falta, los cuatro de node\ tambien
    B4 un registro sin las lineas de node\ no vale para un zip que los lleva
    B5 un ejecutable que no esta en la tabla (MZ o ELF, lo dice su cabecera) no viaja sin linea; un texto, si
    I1 control: el registro de una pasada de este mismo programa se puede reutilizar
    I2 (D07) el de otro programa de baterias, no; ni uno que no lo diga; y con dos pasadas pegadas manda la ULTIMA
    V1 una pasada vale si es verde: ni un fallo, ni diez, ni una roja sin fallos (murio a medias), ni una que no acabo
    V2 ...y si midio lo de siempre: una que mide mucho menos, una que no corrio o no tener con que comparar no valen, aunque sea verde
    C1 un [Unreleased] encima de la version es la primera cabecera del CHANGELOG (se publico asi en la 1.39.0 y en la 1.40.0)
    Z1 (D12) un enlace relativo de un .md del zip a algo que no viaja se echa en falta; uno a un miembro o a una carpeta del zip, uno absoluto, un
       ancla y lo de dentro de un bloque de codigo, no
    R1 (1.38) una bateria roja deja su carpeta, con otro nombre, y el final de un detalle largo; una verde, nada

  La de Python es tests\python\test_arnes_reutilizar_1361.py: los mismos casos, con release_check.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Bat.Pasada, Bat.Publica, Bat.Lanzador;

type
  TArnesReutilizar1361 = class(TPrueba)
  strict private
    FMiembros: TMiembros;
    FLog: string;
    procedure LosBinarios;
    procedure LasBaterias;
    procedure LasQueValen;
    procedure LosEnlaces;
    procedure LaRoja;
  public
    procedure Mide; override;
  end;

const
  ROJA_LARGA = '_roja_larga';
  AUTO_VERDE = '_verde';
  FINAL_LARGO = 'EL FINAL';

procedure TArnesReutilizar1361.LosBinarios;

  { Uno de mas en el zip. }
  procedure Ajeno(const AArc, ADatos: string; ASeVe: Boolean);
  begin
    FMiembros.Add(AArc, ABytes(ADatos));
    var Faltan := BinariosSinProbar(FMiembros, FLog);
    FMiembros.Remove(AArc);
    Check(Format('B5 %s: %s', [AArc, IfThen(ASeVe, 'se echa en falta, fuera de la tabla', 'no es ejecutable')]),
      Junta(Faltan) = IfThen(ASeVe, AArc), Junta(Faltan));
  end;

begin
  var Suyos := LosDelZip;
  var DeNode := LosQue(Suyos, function(const A: string): Boolean
    begin
      Result := A.StartsWith('node/');
    end);
  Check(Format('B1 una linea BINARIO por cada uno de los %d binarios del zip, los %d de node/ incluidos', [Length(Suyos), Length(DeNode)]),
    (Length(Suyos) = 8) and (Length(DeNode) = 4) and Todos(Suyos, function(const A: string): Boolean
      begin
        Result := HuellaEnElLog(FLog, A) <> '';
      end), FLog);
  for var A in Suyos do
    FMiembros.Add(A, TFile.ReadAllBytes(ExtractFilePath(ExeBajoPrueba) + A.Replace('/', '\')));
  FMiembros.Add('README.md', ABytes('# texto'#13#10));
  Check('B2 control: el zip con los bytes de la pasada no tiene nada sin probar', BinariosSinProbar(FMiembros, FLog) = nil,
    Junta(BinariosSinProbar(FMiembros, FLog)));
  for var A in Suyos do
  begin
    var Buenos := FMiembros[A];
    FMiembros[A] := Buenos + [0];
    Check(Format('B3 %s cambiado tras la pasada: se echa en falta', [A]), Iguales(BinariosSinProbar(FMiembros, FLog), [A]),
      Junta(BinariosSinProbar(FMiembros, FLog)));
    FMiembros[A] := Buenos;
  end;
  var SinNode := string.Join(#13#10, LosQue(FLog.Split([#13#10]), function(const L: string): Boolean
    begin
      Result := not L.StartsWith('BINARIO node/');
    end));
  Check('B4 un registro sin las lineas de node/ no vale para el zip que los lleva', Mismos(BinariosSinProbar(FMiembros, SinNode), DeNode),
    Junta(BinariosSinProbar(FMiembros, SinNode)));
  Ajeno('node/Nuevo.exe', 'MZ'#$90#0'resto', True);
  Ajeno('node/Nuevo', #$7F'ELF'#2#1, True);
  Ajeno('docs/nota.txt', 'MZ no es esto, es texto?', True);
  Ajeno('docs/otra.txt', 'texto', False);
end;

procedure TArnesReutilizar1361.LasBaterias;
begin
  Check('I1 control: el registro de una pasada de este mismo programa se reutiliza', LasMismasBaterias(FLog));
  var Suya := HuellaEnElLog(FLog, ExtractFileName(ParamStr(0)));
  var Otra := FLog.Replace(Suya, StringOfChar('0', 64));
  Check('I2 el de otro programa de baterias, con el mismo nombre y el mismo numero: no', (Suya <> '') and not LasMismasBaterias(Otra));
  Check('I2 ...ni el que no dice cual fue', not LasMismasBaterias('') and not LasMismasBaterias(FLog.Replace('BINARIO ' + ExtractFileName(ParamStr(0)), 'NADA')));
  Check('I2 con dos pasadas pegadas manda la ULTIMA', not LasMismasBaterias(FLog + #13#10 + Otra) and LasMismasBaterias(Otra + #13#10 + FLog));
end;

procedure TArnesReutilizar1361.LasQueValen;

  function Vale(ABien, AMal, ARojas: Integer; const AAntes: string = ''): Boolean;
  begin
    Result := PorQueNoVale('OK    una   5 bien   0 mal    4,3 s'#13#10 + AAntes + #13#10 + LineaDeResumen(592, ABien, AMal, ARojas, 6480) + #13#10) = '';
  end;

begin
  Check('V1 control: verde y entera, vale', Vale(13000, 0, 0));
  Check('V1 con un fallo, con diez, con una roja sin fallos o sin acabar: no', not Vale(13000, 1, 1) and not Vale(13000, 10, 1) and not Vale(13000, 0, 1) and
    (PorQueNoVale('OK    una   5 bien   0 mal') <> ''));
  // lo que escribe de verdad quien compara una pasada con la anterior
  var Pasada := TPasada.Create;
  try
    var M := Default(TMedida);
    M.Nombre := 'una';
    M.Bien := 5;
    M.Verde := True;
    var Dice := string.Join(#13#10, Pasada.Compara([M], True));
    Check('V2 sin una pasada entera anterior: verde, y no vale', (Dice <> '') and not Vale(13000, 0, 0, Dice), Dice);
    Pasada.Recuerda('una', 100);
    Dice := string.Join(#13#10, Pasada.Compara([M], True));
    Check('V2 una que mide mucho menos: verde, y no vale', Dice.Contains('una') and not Vale(13000, 0, 0, Dice), Dice);
    M.Bien := 100;
    Pasada.Recuerda('otra', 7);
    Dice := string.Join(#13#10, Pasada.Compara([M], True));
    Check('V2 una que la vez anterior corrio y esta no: verde, y no vale', Dice.Contains('otra') and not Vale(13000, 0, 0, Dice), Dice);
    M.Nombre := 'otra';
    M.Bien := 7;
    Dice := string.Join(#13#10, Pasada.Compara([M], False));
    Check('V2 control: con todo como la vez anterior, vale', (Dice = '') and Vale(13000, 0, 0, Dice), Dice);
  finally
    Pasada.Free;
  end;
  Check('C1 un [Unreleased] encima de la version es la primera cabecera del CHANGELOG', (CabezaDelChangelog('# Changelog'#10#10'## [Unreleased]'#10#10 +
    '## [1.40.0] - 2026-12-28'#10) = 'Unreleased') and (CabezaDelChangelog('# Changelog'#10#10'## [1.40.0] - 2026-12-28'#10#10'## [1.39.0] - x'#10) = '1.40.0'));
end;

procedure TArnesReutilizar1361.LosEnlaces;
begin
  var Zip := TMiembros.Create;
  try
    Zip.Add('README.md', ABytes('[a](src/DesktopNode/README.md) y [b](docs/T.md#uso) y [c](https://github.com/x/y/blob/main/src/README.md) y [d](#ancla)'#13#10 +
      '```markdown'#13#10'- [e](conventions/delphi.md)'#13#10'```'#13#10'[f](MCP-delphi.groupproj)'#13#10));
    Zip.Add('docs/T.md', ABytes('[g](../node/README.md) [h](../examples/vault/)'#10));
    Zip.Add('node/README.md', ABytes('(sources: [i](../src/RunJob))'#10));
    Zip.Add('examples/vault/MEMORY.md', nil);
    var Rotos := EnlacesQueNoLlegan(Zip);
    Check('Z1 (D12) los enlaces relativos que no llegan a un miembro del zip, y solo esos', Mismos(Rotos, ['README.md:1 -> src/DesktopNode/README.md',
      'README.md:5 -> MCP-delphi.groupproj', 'node/README.md:1 -> ../src/RunJob']), Junta(Rotos));
  finally
    Zip.Free;
  end;
end;

{ Este mismo programa, para una sola, con OTRO temporal: lo que deja no se mezcla con lo de aqui. }
procedure TArnesReutilizar1361.LaRoja;

  function Quedo(const ABateria: string; out ASalida: TSalida): string;
  begin
    var T := Base + '\t';
    CreaCarpeta(T);
    ASalida := Ejecuta([ParamStr(0), ExeBajoPrueba, OPCION_UNA, ABateria], '', ['TEMP=' + T, 'TMP=' + T]);
    Result := string.Join(' ', Menos(Nombres(T + '\' + ExtractFileName(RaizDeLasBaterias)), [ExtractFileName(CacheDelServidor)])); // su cache es de todas
    Borra(T);
  end;

var
  Verde, Roja: TSalida;
begin
  var DeVerde := Quedo(AUTO_VERDE, Verde);
  var DeRoja := Quedo(ROJA_LARGA, Roja);
  Check('R1 una bateria roja deja su carpeta apartada y el final de un detalle largo; una verde, nada', (Verde.Codigo = 0) and (DeVerde = '') and
    not Verde.Texto.Contains('NOTA') and (Roja.Codigo = 1) and (DeRoja = APARTADA + 'd_' + ROJA_LARGA) and Roja.Texto.Contains(FINAL_LARGO) and
    Roja.Texto.Contains('NOTA'), Dice([Verde.Codigo.ToString, DeVerde, Verde.Texto, Roja.Codigo.ToString, DeRoja, Cola(Roja.Texto, 400)]));
end;

procedure TArnesReutilizar1361.Mide;
begin
  FMiembros := TMiembros.Create;
  try
    FLog := string.Join(#13#10, Binarios);
    LosBinarios;
    LasBaterias;
    LasQueValen;
    LosEnlaces;
    LaRoja;
  finally
    FMiembros.Free;
  end;
end;

type
  { Una roja de verdad, para R1: con su carpeta y un detalle largo. No sale en la lista. }
  TRojaLarga = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRojaLarga.SitioDelExe: string;
begin
  Result := '\srv';
end;

procedure TRojaLarga.Mide;
begin
  Check('uno', False, StringOfChar('z', 3000) + FINAL_LARGO);
end;

type
  TVerde = class(TRojaLarga)
  public
    procedure Mide; override;
  end;

procedure TVerde.Mide;
begin
  Check('uno', True);
end;

initialization
  Apunta('arnes_reutilizar_1361', 'lo que mira la puerta de publicar antes de reutilizar una pasada o publicar un zip', TArnesReutilizar1361);
  Apunta(ROJA_LARGA, 'roja', TRojaLarga);
  Apunta(AUTO_VERDE, 'verde', TVerde);

end.
