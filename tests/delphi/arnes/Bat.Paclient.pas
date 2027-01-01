unit Bat.Paclient;

{ El paclient de mentira: remote-run y el escritorio, sin un PAServer. Es ESTE programa, copiado como paclient.exe fuera de la
  jaula (TPrueba.PaclientFalso). Traduce --put, --get y --Remove a copias en la carpeta MCP_STUB_SCRATCH; el nombre del perfil no
  lo mira. De tests\python\paclient_stub.py.

  Los FLAGS del --put SI cuentan, porque son como se ejecuta algo: PAServer ARRANCA el fichero subido, sin argumentos, y espera a
  que acabe (medido el 22-sep-2026 en Zorin, Fedora y Windows: el 3 arranca un ELF en Linux; el 5, un PE en Windows). Lo que sube
  el servidor es el LANZADOR nativo (McpRunJob) como run-<trabajo>, junto a run-<trabajo>.job. Aqui se arranca el lanzador DE
  VERDAD: con el 5, el PE tal cual; con el 3 llega el ELF, que aqui no corre, y en su lugar va el gemelo Win64
  (MCP_STUB_RUNJOB_EXE) con el mismo nombre, para que encuentre su .job. En la carpeta del nodo de un Linux el lanzador RESIDE
  (Q2 de la 1.40) y lo que se sube es un guion de una linea que lo llama: se lee a quien llama y se corre su gemelo.

  LO QUE ARRANCA CORRE EN EL ESCRITORIO REAL DE ESTA MAQUINA. El 18-dic-2026 los type de una bateria teclearon en la ventana con
  el foco y ENVIARON mensajes. Por eso son dos barreras: NodoJunto no pone el nodo de escritorio si no se le pide, y aqui no se
  arranca sin el fichero _nodo_de_escritorio en la carpeta de MCP_STUB_SCRATCH (David, 18-dic-2026).

  Lo que la bateria deja en esa carpeta para pedirle cosas:
    _espera               los segundos que espera a que el trabajo remate su salida (20 si no esta)
    _sin_paserver         nadie contesta
    _caido_<perfil>       ese perfil no contesta, y tarda en decirlo esos segundos; con 'suelta', hasta que haya un
                          _suelta_<perfil>, o 45 s
    _sin_trabajos         recibe ficheros, pero ahi nada arranca
    _nodo_de_escritorio   el nodo de escritorio puede arrancar
    _corta_al_volver      la conexion se corta despues de correr, una vez
  Con MCP_STUB_LOG, una linea por llamada con lo que se le pidio. Y con MCP_STUB_VOLCADO solo deja en ese fichero los NOMBRES de
  las variables DELPHI_MCP_* y MCP_STUB_* que ve, nunca un valor, y acaba con 1. }

interface

{ Si este programa se llama paclient.exe. }
function EsElPaclient: Boolean;
{ Hace lo que le piden por la linea de ordenes, y acaba el programa. }
procedure HazDePaclient;

implementation

uses
  Winapi.Windows, Winapi.ActiveX, System.SysUtils, System.Classes, System.IOUtils, System.StrUtils, System.Variants,
  System.Win.ComObj, System.Generics.Collections, Bat.Arnes, Bat.Prueba;

function EsElPaclient: Boolean;
begin
  Result := SameText(ExtractFileName(ParamStr(0)), 'paclient.exe');
end;

function DelEntorno(const AClave: string): string;
begin
  Result := GetEnvironmentVariable(AClave);
end;

{ Uno de los ficheros con los que la bateria le pide cosas. }
function Pedido(const ANombre: string): string;
begin
  Result := DelEntorno('MCP_STUB_SCRATCH') + '\' + ANombre;
end;

{ Una ruta del destino, aqui. Una ABSOLUTA de Linux (/etc/os-release) cae tambien dentro. }
function EnElDestino(const ARuta: string): string;
begin
  if ExtractFileDrive(ARuta) <> '' then
    Exit(ARuta);
  Result := DelEntorno('MCP_STUB_SCRATCH') + '\' + ARuta.TrimLeft(['/']).Replace('/', '\');
end;

{ Un fichero en uso (el vigia de un programa vivo) se queda, como alli; y ninguno que no sea de las baterias. }
procedure QuitaUno(const AFichero: string);
begin
  if FileExists(AFichero) and (PorQueNoSeBorra(AFichero) = '') then
    DeleteFile(PChar(AFichero));
end;

{ Lo que otro esta escribiendo tambien se lee. }
function LeeAunqueLoEscriban(const AFichero: string; ACuantos: Integer = MaxInt): string;
var
  B: TBytes;
begin
  Result := '';
  try
    var S := TFileStream.Create(AFichero, fmOpenRead or fmShareDenyNone);
    try
      if S.Size < ACuantos then
        ACuantos := S.Size;
      SetLength(B, ACuantos);
      SetLength(B, S.Read(B, ACuantos));
      Result := DeBytes(B);
    finally
      S.Free;
    end;
  except
    // en uso, o ya no esta
  end;
end;

procedure Apunta;
begin
  var Donde := DelEntorno('MCP_STUB_LOG');
  if Donde = '' then
    Exit;
  var Linea := '';
  for var I := 1 to ParamCount do
    Linea := Linea + IfThen(I > 1, ' ') + ParamStr(I);
  var B := TEncoding.UTF8.GetBytes(Linea + #13#10);
  // dos a la vez escriben una detras de otra: cada una al final
  var H := CreateFile(PChar(Donde), FILE_APPEND_DATA, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  var Escritos: DWORD;
  WriteFile(H, B[0], Length(B), Escritos, nil);
  CloseHandle(H);
end;

procedure SinConexion;
begin
  Writeln('Platform Assistant Client  Version 37.1.10.6');
  Writeln('Connecting to 192.0.2.1 on port 64211... ');
  Writeln('Error: E0003 Connection to ''192.0.2.1'' on port 64211 failed');
  Halt(1);
end;

{ Lo crea el proveedor de WMI y no este proceso: el servidor corre a paclient en un Job Object que mata a sus hijos al cerrarse, y
  en el destino de verdad el programa y su vigia siguen vivos cuando paclient vuelve. }
function LanzaPorWmi(const AOrden, ACarpeta: string): Boolean;
var
  Pid: Integer;
begin
  try
    CoInitialize(nil);
    var Sitio: Variant := CreateOleObject('WbemScripting.SWbemLocator');
    var Clase: Variant := Sitio.ConnectServer('.', 'root\cimv2').Get('Win32_Process');
    Pid := 0;
    var Rc: Integer := Clase.Create(AOrden, ACarpeta, Null, Pid);
    Result := Rc = 0;
  except
    Result := False;
  end;
end;

{ Lo que hace PAServer con un flag 3 o 5: arrancar el fichero y esperar. Se espera a que el trabajo remate su salida con su
  ___RC=; agotar la espera la deja a medias, que es el caso "sigue corriendo". }
procedure Ejecuta_(const ALanzador: string; const AArgumento: string = '');
var
  Antes: TDictionary<string, TDateTime>;

  { Las salidas de los trabajos: desde la 1.35 (W16) en la HERMANA de la carpeta del lanzador, <carpeta>.jobs; uno anterior, en
    la suya. }
  function Salidas: TDictionary<string, TDateTime>;
  begin
    Result := TDictionary<string, TDateTime>.Create;
    var Suya := ExtractFileDir(ALanzador);
    for var C in [Suya, Suya.TrimRight(['\', '/']) + '.jobs'] do
      for var N in Ficheros(C, '*.out') do
      begin
        var Cuando: TDateTime;
        if FileAge(N, Cuando) then // una que se borra mientras se mira no cuenta
          Result.AddOrSetValue(N, Cuando);
      end;
  end;

begin
  Antes := Salidas;
  var Carpeta := ExtractFileDir(ALanzador);
  if not LanzaPorWmi('"' + ALanzador + '"' + IfThen(AArgumento <> '', ' "' + AArgumento + '"'), Carpeta) then
    Ejecuta([ALanzador] + (if AArgumento <> '' then [AArgumento] else nil), Carpeta);
  // la espera la pone la bateria en un fichero: este proceso hereda el entorno del SERVIDOR, no el suyo
  var Tope := 20.0;
  if FileExists(Pedido('_espera')) then
    Tope := Flotante(LeeAunqueLoEscriban(Pedido('_espera')).Trim)
  else if DelEntorno('MCP_STUB_ESPERA') <> '' then
    Tope := Flotante(DelEntorno('MCP_STUB_ESPERA'));
  var Fin := Segundos + Tope;
  while Segundos < Fin do
  begin
    var Ahora := Salidas;
    try
      for var S in Ahora do
      begin
        var Era: TDateTime;
        if not (Antes.TryGetValue(S.Key, Era) and (Era = S.Value)) and LeeAunqueLoEscriban(S.Key).Contains('___RC=') then
          Exit;
      end;
    finally
      Ahora.Free;
    end;
    Sleep(200);
  end;
end;

{ LA SEGUNDA BARRERA: lo que va a arrancar es el nodo de escritorio (la primera linea de su .job, que el servidor sube antes) y la
  bateria no lo pidio. }
function NodoDeEscritorioSinPermiso(const ACarpeta, ALanzador: string): Boolean;
begin
  if FileExists(Pedido('_nodo_de_escritorio')) then
    Exit(False);
  var Suyo := ALanzador;
  if Suyo.EndsWith('.exe', True) then
    Suyo := Suyo.Substring(0, Length(Suyo) - 4);
  var Binario := LeeAunqueLoEscriban(ACarpeta + '\' + Suyo + '.job').Split([#10])[0].Trim.Replace('\', '/');
  Result := Binario.Substring(Binario.LastIndexOf('/') + 1).StartsWith('McpDesktopNode', True);
end;

{ Y no se calla: quien espera su salida la esperaria hasta su plazo. }
procedure NiegaElNodoDeEscritorio(const ALanzador: string);
begin
  QuitaUno(ALanzador);
  Writeln(ErrOutput, 'stub: el nodo de escritorio arrancaria en el escritorio REAL de esta maquina; la bateria que lo necesite pone ' +
    '_nodo_de_escritorio en la carpeta del stub y dice por que no mueve nada');
  SinConexion;
end;

{ Un fichero de un --put: 'origen,carpeta,flag,nombre'. }
procedure Sube(const AUno: string);
begin
  var P := AUno.Split([',']);
  var Carpeta := EnElDestino((if Length(P) > 1 then P[1] else ''));
  var Flag := (if Length(P) > 2 then P[2] else '0');
  var Nombre := (if Length(P) > 3 then P[3] else ExtractFileName(P[0].Replace('/', '\')));
  ForceDirectories(Carpeta);
  var Destino := Carpeta + '\' + Nombre;
  TFile.Copy(P[0], Destino, True);
  var Cabeza := LeeAunqueLoEscriban(Destino, 4);
  // un nodo de mentira para un Linux es un PE: Windows no lo arranca sin su extension
  if (Flag = '1') and Cabeza.StartsWith('MZ') and not Nombre.EndsWith('.exe', True) then
    MoveFileEx(PChar(Destino), PChar(Destino + '.exe'), MOVEFILE_REPLACE_EXISTING);
  if not MatchStr(Flag, ['3', '5']) then
    Exit;

  if (Flag = '5') and (Cabeza = 'exec') then
  begin
    // el guion del residente: a quien llama, junto a el, y con su propio nombre
    var Residente := Carpeta + '\McpRunJob';
    if not FileExists(Residente) then
    begin
      Writeln(Format('%s: 1: exec: %s: not found', [Nombre, Residente]));
      Halt(1);
    end;
    if NodoDeEscritorioSinPermiso(Carpeta, Nombre) then
      NiegaElNodoDeEscritorio(Destino);
    TFile.Copy(DelEntorno('MCP_STUB_RUNJOB_EXE'), Residente + '.exe', True);
    Ejecuta_(Residente + '.exe', Destino);
    if FileExists(Pedido('_corta_al_volver')) then
    begin
      QuitaUno(Pedido('_corta_al_volver'));
      Writeln('Error: la conexion se corto (stub)');
      Halt(1);
    end;
    Exit;
  end;

  if NodoDeEscritorioSinPermiso(Carpeta, Nombre) then
    NiegaElNodoDeEscritorio(Destino);
  var Corrido := Destino;
  if Cabeza = #$7F'ELF' then
  begin
    var Gemelo := DelEntorno('MCP_STUB_RUNJOB_EXE');
    if not FileExists(Gemelo) then
    begin
      Writeln(ErrOutput, 'stub: MCP_STUB_RUNJOB_EXE no apunta al lanzador Win64 (McpRunJob.exe)');
      Halt(2);
    end;
    Corrido := Destino + '.exe';
    TFile.Copy(Gemelo, Corrido, True);
  end;
  Ejecuta_(Corrido);
  // PAServer no deja el fichero arrancado
  QuitaUno(Destino);
  QuitaUno(Corrido);
end;

{ Un fichero de un --get: 'origen,carpeta'. O un arbol (<base>/**/*) o los de una carpeta (<base>/*), con el recuento que imprime
  paclient: lo de get-sdk. }
procedure Baja(const AUno: string);
begin
  var P := AUno.Split([',']);
  var Donde := (if Length(P) > 1 then P[1] else '.');
  var Hondo := P[0].EndsWith('/**/*');
  if Hondo or P[0].EndsWith('/*') then
  begin
    var De := EnElDestino(P[0].Substring(0, Length(P[0]) - IfThen(Hondo, '/**/*', '/*').Length));
    if not DirectoryExists(De) then
      Halt(1); // una base que el destino no tiene, como una variante de distro ausente
    var Cuantos := 0;
    var Bytes: Int64 := 0;
    for var F in (if Hondo then Debajo(De) else Ficheros(De, '*')) do
    begin
      var A := Donde + F.Substring(Length(De));
      ForceDirectories(ExtractFileDir(A));
      TFile.Copy(F, A, True);
      Inc(Cuantos);
      Inc(Bytes, TFile.GetSize(F));
    end;
    Writeln(Format('Total file(s) copied: %d file(s)  %d bytes', [Cuantos, Bytes]));
    Exit;
  end;
  // uno que no esta: el de verdad dice "0 file(s)", sale con 0 y trae los demas (medido contra el Zorin el 27-dic-2026)
  var De := EnElDestino(P[0]);
  if not FileExists(De) then
    Exit;
  ForceDirectories(Donde);
  TFile.Copy(De, Donde + '\' + ExtractFileName(De), True);
end;

procedure Quita(const AUno: string);
begin
  var Cual := EnElDestino(AUno);
  if Cual.Contains('*') then
    for var F in Ficheros(ExtractFileDir(Cual), ExtractFileName(Cual)) do
      QuitaUno(F)
  else
    QuitaUno(Cual);
end;

procedure Vuelca(const ADonde: string);
begin
  var Vistas: TArray<string> := nil;
  var P := GetEnvironmentStrings;
  var Q := P;
  while Q^ <> #0 do
  begin
    var Nombre := string(Q).Split(['='])[0].ToUpper;
    if Nombre.StartsWith('DELPHI_MCP_') or Nombre.StartsWith('MCP_STUB_') then
      Vistas := Vistas + ['"' + Nombre + '"'];
    Inc(Q, StrLen(Q) + 1);
  end;
  FreeEnvironmentStrings(P);
  TFile.WriteAllText(ADonde, '[' + string.Join(', ', Ordena(Vistas)) + ']');
  Halt(1);
end;

procedure HazDePaclient;
begin
  // PAServer corre en modo de error 0, y lo que arranca lo hereda (medido el 30-sep-2026 contra uno de verdad)
  SetErrorMode(0);
  Apunta;
  if DelEntorno('MCP_STUB_VOLCADO') <> '' then
    Vuelca(DelEntorno('MCP_STUB_VOLCADO'));
  if FileExists(Pedido('_sin_paserver')) then
    SinConexion;
  var Perfil := ParamStr(ParamCount);
  if FileExists(Pedido('_caido_' + Perfil)) then
  begin
    var Tarda := LeeAunqueLoEscriban(Pedido('_caido_' + Perfil)).Trim;
    if Tarda = 'suelta' then
    begin
      var Fin := Segundos + 45;
      while (Segundos < Fin) and not FileExists(Pedido('_suelta_' + Perfil)) do
        Sleep(100);
    end
    else if Tarda <> '' then
      Sleep(Round(Flotante(Tarda) * 1000));
    SinConexion;
  end;
  if FileExists(Pedido('_sin_trabajos')) then
    for var I := 1 to ParamCount do
      if ParamStr(I).StartsWith('--put=') and ParamStr(I).Contains('.job') then
        SinConexion;

  for var I := 1 to ParamCount do
  begin
    var P := EnDos(ParamStr(I), '=');
    var Que := IndexStr(P[0], ['--put', '--get', '--Remove']);
    if Que >= 0 then
      for var Uno in P[1].Split([';']) do
        case Que of
          0: Sube(Uno);
          1: Baja(Uno);
          2: Quita(Uno);
        end;
  end;
  Halt(0);
end;

end.
