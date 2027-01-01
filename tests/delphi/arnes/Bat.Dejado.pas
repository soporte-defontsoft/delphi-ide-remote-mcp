unit Bat.Dejado;

{ Lo que las baterias dejan en su carpeta del temporal (la de cada roja, la de una que murio a medias): verlo, leer el log de su servidor y
  quitarlo. En otra maquina no hay otra forma: por el MCP se corre este programa y nada mas, y su temporal ni se lee ni se borra desde fuera. }

interface

uses
  System.SysUtils;

const
  OPCION_DEJADO = '--dejado'; // Baterias --dejado: que hay, y que se llevaria --limpia. No toca nada
  OPCION_LOG = '--log';       // Baterias --log <bateria>: el log de los servidores de una roja, entero
  OPCION_LIMPIA = '--limpia'; // Baterias --limpia: quita lo de estas baterias. Con una en marcha, no empieza

{ Si lo que se pide es una de esas; y hacerla. ACual, la bateria de --log. }
function EsDeLoDejado(const AOpcion: string): Boolean;
procedure HazConLoDejado(const AOpcion, ACual: string);
{ Una pasada entera empieza sin lo que dejo la anterior: una que mide "sin la tabla" sale verde apoyada en la de ayer. Solo lo de estas baterias y la
  cache de sus servidores; lo de las de Python se queda. }
procedure EmpiezaLimpia;
{ Con ARaiz (la carpeta de todas las baterias) para uno solo: una pasada, o quien la limpia. Si la tiene otro, una excepcion con ASiNo. }
procedure EnExclusiva(const ARaiz: string; AHaz: TProc; const ASiNo: string);

implementation

uses
  System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

const
  SUYA = 'd_'; // delante del nombre de cada bateria, su carpeta

{ Las de estas baterias: la de una en marcha o que murio a medias, y las apartadas por rojas. Las de Python se llaman de otra manera. }
function Dejadas: TArray<string>;
begin
  Result := nil;
  if not TDirectory.Exists(RaizDeLasBaterias) then
    Exit;
  for var Cabeza in [SUYA, APARTADA + SUYA] do
    for var D in TDirectory.GetDirectories(RaizDeLasBaterias, Cabeza + '*') do
      if ExtractFileName(D).StartsWith(Cabeza, True) then // la mascara tambien casa con el nombre corto (8.3)
        Result := Result + [D];
end;

{ Con una bateria viva entre ellas no se empieza. El freno lo pone Borra, que pregunta por cada una. Una que no se deja no frena a las demas: da las que
  siguen ahi. }
function Quita(const ACuales: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var D in ACuales do
    if EstaEnUso(ExtractFileName(D)) then
      raise EBateria.CreateFmt('no se quita nada: hay una bateria en marcha, en %s', [D]);
  for var D in ACuales do
    if EstaElNombre(D) then
    begin
      Borra(D);
      if EstaElNombre(D) then
        Result := Result + [D];
    end;
end;

procedure DiceLasQueQuedan(const ACuales: TArray<string>);
begin
  if ACuales <> nil then
    raise EBateria.Create('no puedo quitar, de una pasada anterior (algo las tiene abiertas): ' + string.Join(', ', ACuales));
end;

procedure EmpiezaLimpia;
begin
  DiceLasQueQuedan(Quita([CacheDelServidor] + Dejadas));
end;

procedure EnExclusiva(const ARaiz: string; AHaz: TProc; const ASiNo: string);
begin
  // por su ruta, en su forma larga: cada raiz es la suya, y la misma con su nombre corto es la misma
  var Una := Larga(ExtractFileDir(ARaiz)) + '\' + ExtractFileName(ARaiz);
  DeUnoEnUno('pasada-' + Sha256De(AUtf8(Una.ToLower)).Substring(0, 16), AHaz, ASiNo);
end;

function Peso(const ACarpeta: string): string;
begin
  if EsEnlace(ACarpeta) then
    Exit('un enlace');
  try
    var Bytes: Int64 := 0;
    var Suyos := Debajo(ACarpeta);
    for var F in Suyos do
      Bytes := Bytes + TFile.GetSize(ParaWindows(F));
    Result := Format('%d ficheros, %.1f MB', [Length(Suyos), Bytes / 1024 / 1024]);
  except
    on E: Exception do // una que una bateria dejo cerrada
      Result := 'no se deja leer: ' + E.Message;
  end;
end;

procedure DiceLoDejado;
begin
  Writeln(RaizDeLasBaterias);
  if not TDirectory.Exists(RaizDeLasBaterias) then
  begin
    Writeln('  no hay nada');
    Exit;
  end;
  var Suyas := Dejadas;
  for var D in Suyas do
    Writeln('  se quitaria: ', ExtractFileName(D), IfThen(EstaEnUso(ExtractFileName(D)), ' (EN MARCHA)'), ' (', Peso(D), ')');
  for var N in Nombres(RaizDeLasBaterias) do
    if not MatchText(RaizDeLasBaterias + '\' + N, Suyas) then
      Writeln('  se queda: ', N, IfThen(TDirectory.Exists(RaizDeLasBaterias + '\' + N), ' (' + Peso(RaizDeLasBaterias + '\' + N) + ')'));
  Writeln(Format('== %d que quitaria %s ==', [Length(Suyas), OPCION_LIMPIA]));
end;

procedure DiceElLog(const ABateria: string);
begin
  var Hay: TArray<string> := nil;
  for var D in Dejadas do
  begin
    var N := ExtractFileName(D);
    if MatchText(N, [SUYA + ABateria, APARTADA + SUYA + ABateria]) then // se elige entre las que hay: el nombre no compone una ruta
    begin
      var Logs := 0;
      for var F in Debajo(D) do
        if ContainsText(F.Substring(Length(D)), '\logs\') then
        begin
          Inc(Logs);
          Writeln('==== ', N, F.Substring(Length(D)));
          Writeln(TextoUtf8(F));
        end;
      Writeln(Format('== %d logs en %s ==', [Logs, N]));
      Exit;
    end;
    Hay := Hay + [N];
  end;
  raise EBateria.CreateFmt('no hay carpeta de "%s". Hay: %s', [ABateria, IfThen(Hay = nil, 'ninguna', string.Join(' ', Hay))]);
end;

procedure Limpia;
begin
  EnExclusiva(RaizDeLasBaterias,
    procedure
    begin
      var Van := Dejadas;
      var Quedan := Quita(Van);
      for var D in Menos(Van, Quedan) do
        Writeln('quitada: ', ExtractFileName(D));
      DiceLoDejado;
      DiceLasQueQuedan(Quedan);
    end, 'hay una pasada de estas baterias en marcha: no se quita nada');
end;

function EsDeLoDejado(const AOpcion: string): Boolean;
begin
  Result := MatchStr(AOpcion, [OPCION_DEJADO, OPCION_LOG, OPCION_LIMPIA]);
end;

procedure HazConLoDejado(const AOpcion, ACual: string);
begin
  if AOpcion = OPCION_DEJADO then
    DiceLoDejado
  else if AOpcion = OPCION_LOG then
    DiceElLog(ACual)
  else
  begin
    Exige(AOpcion = OPCION_LIMPIA, 'no es una orden de lo dejado: ' + AOpcion);
    Limpia;
  end;
end;

end.
