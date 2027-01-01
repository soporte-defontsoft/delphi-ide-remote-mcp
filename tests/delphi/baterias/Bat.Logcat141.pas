unit Bat.Logcat141;

{ 1.41: delphi_adb logcat con filter cuando el log del dispositivo no llega entero.

  Cinco informes de campo (28 al 30-dic-2026): 45 s de espera, un log a medias al que le faltaba lo RECIENTE, que es lo que
  se busca (adb manda primero lo viejo), y ADB-036 echando la culpa a adb ("ended with exit code 1") cuando lo habia parado
  nuestro plazo. La lentitud era nuestra (el tubo de 4 KB, dbb68b86); esto mide lo que se contesta con un enlace lento de
  verdad. El adb es de mentira, y su dispositivo, segun el serial:

    LENTO1   el log entero se para tras lo viejo; lo ultimo (-t) contesta enseguida
    LENTO2   tampoco llega lo ultimo: una linea, y se para
    RAPIDO1  contesta entero
    CORTADO1 escribe algo y acaba con error el solo (un disconnect a mitad)

    L1 LENTO1: la linea reciente ESTA, y se dice que solo se busco en lo ultimo (ADB-050), sin culpar a adb (ADB-036)
    L2 ...antes de los 45 s de siempre
    L3 LENTO1, un texto que no sale: no dice que el log este vacio (ADB-022): dice que no esta en lo que llego (ADB-052)
    L4 LENTO1 con out=: el fichero lleva la reciente, y la nota va en incompleteNote
    L5 LENTO2: lo que llego de lo ultimo, y que lo paro este servidor (ADB-051), no adb
    L6 LENTO2 sin filter: lo mismo, ADB-051
    L7 RAPIDO1: solo las que casan, las mas recientes, y ninguna nota
    L8 RAPIDO1, un texto que no sale: ADB-022, como siempre
    L9 CORTADO1: ADB-036 con el codigo de adb, como siempre

  Rojo contra la 1.40.0: L1, L2, L3, L4, L5, L6.

  De tests\python\test_logcat_141.py. }

interface

implementation

uses
  System.SysUtils, System.Diagnostics, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  VIEJA = '12-26 21:59:00.000 I/Viejo( 1): linea ';
  NUEVA = '12-31 14:19:33.000 I/FMX( 2): menu cargado en 5566 ms';

type
  TLogcat141 = class(TPrueba)
  strict private
    FDicho: TArray<string>;
    FTardo: TArray<Double>;
    function ElAdb: string;
  public
    procedure Mide; override;
  end;

{ El adb de mentira, compilado en la jaula y llevado FUERA: uno en una carpeta que la sesion escribe no se lanza (ADB-035). }
function TLogcat141.ElAdb: string;
begin
  Arranca([], 120);
  var Dentro := DeMentira(Srv, Jaula + '\stubs', 'AdbLento', '''
      var A: TArray<string> := [];
      for var I := 1 to ParamCount do
        A := A + [ParamStr(I)];
      var Dev := '';
      if (Length(A) >= 2) and (A[0] = '-s') then
      begin
        Dev := A[1];
        A := Copy(A, 2, MaxInt);
      end;
      if (Length(A) >= 1) and (A[0] = 'get-state') then
        Writeln('device')
      else if (Length(A) >= 1) and (A[0] = 'logcat') then
      begin
        var LoUltimo := string.Join(' ', A).Contains(' -t ');
        if not LoUltimo then
          for var K := 1 to 200 do
            Writeln('@VIEJA@', K);
        if LoUltimo and (Dev = 'LENTO2') then
          Writeln('@VIEJA@', 9999);
        Flush(Output);
        if Dev = 'CORTADO1' then
          Halt(255);
        if (Dev = 'LENTO2') or ((Dev = 'LENTO1') and not LoUltimo) then
          Sleep(120000);
        Writeln('@NUEVA@');
      end;

    '''.Replace('@VIEJA@', VIEJA).Replace('@NUEVA@', NUEVA));
  Cierra(Srv);
  Result := OtraCarpeta('logcat_141-fuera') + '\' + ExtractFileName(Dentro);
  CopiaFichero(Dentro, Result);
end;

procedure TLogcat141.Mide;
const
  LAS: array [0 .. 7] of array [0 .. 2] of string = (
    ('LENTO1', 'filter', 'menu cargado'), ('LENTO1', 'filter', 'no-sale'), ('LENTO1', 'filter+out', 'menu cargado'),
    ('LENTO2', 'filter', 'Viejo'), ('LENTO2', 'lines', '50'), ('RAPIDO1', 'filter+lines', 'Viejo'),
    ('RAPIDO1', 'filter', 'no-sale'), ('CORTADO1', 'filter+lines', 'Viejo'));
begin
  var Appd := AppdataPerfil(Base + '\ad', 'mcp-logcat-141', '127.0.0.1');
  ApuntaAdb(Appd, ElAdb);
  var Fichero := Jaula + '\log.txt';
  SetLength(FDicho, Length(LAS));
  SetLength(FTardo, Length(LAS));
  // cada una con SU servidor: las que esperan, todas a la vez
  var Sesiones: TArray<TStdio> := nil;
  for var I := 0 to High(LAS) do
    Sesiones := Sesiones + [Arranca(['APPDATA=' + Appd, 'DELPHI_MCP_ADB_DEVICES=LENTO1;LENTO2;RAPIDO1;CORTADO1'], 120, '', '',
      Format('logcat-141-%d', [I]))];
  var Hilos := EnHilos(Length(LAS), procedure(I: Integer)
    begin
      var Reloj := TStopwatch.StartNew;
      var Que := LAS[I][1];
      if Que = 'filter' then
        FDicho[I] := Sesiones[I].Call('delphi_adb', ['command', 'logcat', 'device', LAS[I][0], 'filter', LAS[I][2]], 110)
      else if Que = 'filter+out' then
        FDicho[I] := Sesiones[I].Call('delphi_adb', ['command', 'logcat', 'device', LAS[I][0], 'filter', LAS[I][2], 'out', Fichero], 110)
      else if Que = 'filter+lines' then
        FDicho[I] := Sesiones[I].Call('delphi_adb', ['command', 'logcat', 'device', LAS[I][0], 'filter', LAS[I][2], 'lines', 3], 110)
      else
        FDicho[I] := Sesiones[I].Call('delphi_adb', ['command', 'logcat', 'device', LAS[I][0], 'lines', StrToInt(LAS[I][2])], 110);
      FTardo[I] := Reloj.Elapsed.TotalSeconds;
    end);
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
    H.Espera(150);
  var R := FDicho[0];
  Check('L1 un enlace lento: la linea reciente esta, y se dice que se busco en lo ultimo, sin culpar a adb',
    R.Contains(NUEVA) and Es(R, SN_ADB_LOGCAT_LO_ULTIMO_FMT) and not Es(R, SN_ADB_LOGCAT_INCOMPLETO_FMT), Copy(R, 1, 500));
  Check('L2 ...antes de los 45 s de siempre', R.Contains(NUEVA) and (FTardo[0] < 45), Format('%.1f s', [FTardo[0]]));
  R := FDicho[1];
  Check('L3 un texto que no sale: no dice que el log este vacio, sino que no esta en lo que llego',
    Es(R, SN_ADB_LOGCAT_LO_ULTIMO_FMT) and Es(R, SN_ADB_LOGCAT_NO_EN_LO_QUE_LLEGO) and
    not Es(R, SN_ADB_LOGCAT_VACIO_CONTENGAN_FMT), Copy(R, 1, 500));
  R := FDicho[2];
  Check('L4 con out=: el fichero lleva la reciente, y la nota va en incompleteNote', TalCual(Fichero).Contains(NUEVA) and
    Es(TJson.De(R)['incompleteNote'].Txt, SN_ADB_LOGCAT_LO_ULTIMO_FMT), Copy(R, 1, 500));
  R := FDicho[3];
  Check('L5 tampoco llega lo ultimo: lo que llego de ello, y que lo paro este servidor, no adb', R.Contains(VIEJA + '9999') and
    not R.Contains(VIEJA + '200') and Es(R, SN_ADB_LOGCAT_CORTADO_FMT) and not Es(R, SN_ADB_LOGCAT_INCOMPLETO_FMT) and
    (FTardo[3] < 60), Format('%.1f s %s', [FTardo[3], Copy(R, 1, 500)]));
  R := FDicho[4];
  Check('L6 ...y sin filter, lo mismo', R.Contains(VIEJA + '9999') and Es(R, SN_ADB_LOGCAT_CORTADO_FMT) and
    not Es(R, SN_PROCESO_CORTADO_FMT) and not Es(R, SN_ADB_LOGCAT_INCOMPLETO_FMT), Copy(R, 1, 500));
  R := FDicho[5];
  Check('L7 entero: las tres mas recientes de las que casan, y ninguna nota',
    string.Join('|', Lineas(R)) = VIEJA + '198|' + VIEJA + '199|' + VIEJA + '200', Copy(R, 1, 500));
  R := FDicho[6];
  Check('L8 entero y el texto no sale: ADB-022, como siempre', Es(R, SN_ADB_LOGCAT_VACIO_CONTENGAN_FMT), Copy(R, 1, 500));
  R := FDicho[7];
  Check('L9 adb acaba con error el solo: ADB-036 con su codigo, como siempre', Es(R, SN_ADB_LOGCAT_INCOMPLETO_FMT) and
    R.Contains('exit code 255') and R.Contains(VIEJA + '200'), Copy(R, 1, 500));
end;

initialization
  Apunta('logcat_141', 'logcat 1.41', TLogcat141);

end.
