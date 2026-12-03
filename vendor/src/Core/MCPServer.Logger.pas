unit MCPServer.Logger;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.JSON; // [local change] MaskSecretValues reads keys as the binder does

type
  {$SCOPEDENUMS ON}
  TLogLevel = (Debug, Info, Warning, Error);
  {$SCOPEDENUMS OFF}
  
  TLogMessageProc = reference to procedure(const Message: string);

  TLogger = class
  private
    class var FInstance: TLogger;
    class var FLock: TCriticalSection;
    
    FLogToConsole: Boolean;
    // [local change] no log file of its own: the server's log is written by
    // Lsp.LogSink through OnLogMessage, in the server's home. This one went
    // to ParamStr(0) + '.log' with no gate and nobody turned it on (V47 of
    // 1.23: test_paisaje did not look into vendor)
    FMinLogLevel: TLogLevel;
    FOnLogMessage: TLogMessageProc;
    FUseStdErr: Boolean;
    
    class procedure SetLogToConsole(const Value: Boolean); static;
    class procedure SetMinLogLevel(const Value: TLogLevel); static;
    class procedure SetOnLogMessage(const Value: TLogMessageProc); static;
    class procedure SetUseStdErr(const Value: Boolean); static;

    class function GetLogToConsole: Boolean; static;
    class function GetMinLogLevel: TLogLevel; static;
    class function GetOnLogMessage: TLogMessageProc; static;
    class function GetUseStdErr: Boolean; static;
    
    constructor CreateInstance;
    procedure DoWriteLog(const Level: TLogLevel; const Message: string);
  public
    class constructor Create;
    class destructor Destroy;
    
    class function Instance: TLogger;
    
    class procedure Debug(const Message: string); overload;
    class procedure Debug(const Format: string; const Args: array of const); overload;
    
    class procedure Info(const Message: string); overload;
    class procedure Info(const Format: string; const Args: array of const); overload;
    
    class procedure Warning(const Message: string); overload;
    class procedure Warning(const Format: string; const Args: array of const); overload;
    
    class procedure Error(const Message: string); overload;
    class procedure Error(const Format: string; const Args: array of const); overload;
    class procedure Error(const Exception: Exception); overload;
    
    class property LogToConsole: Boolean read GetLogToConsole write SetLogToConsole;
    class property MinLogLevel: TLogLevel read GetMinLogLevel write SetMinLogLevel;
    class property OnLogMessage: TLogMessageProc read GetOnLogMessage write SetOnLogMessage;
    class property UseStdErr: Boolean read GetUseStdErr write SetUseStdErr;
  end;

// [local change] Values of secret-named JSON keys ("password", "passkey",
// "passfile", "token") never reach the log: the HTTP and stdio transports log
// the whole request body BEFORE the tool gate runs, and delphi_paserver
// add-profile carries the PAServer password in its arguments. One masker,
// called by every transport line that logs a raw request.
function MaskSecretValues(const S: string): string;

implementation

{$IFDEF MSWINDOWS}
uses
  Winapi.Windows,
  MCPServer.Serializer;
{$ENDIF}

// [local change] See the interface comment. String-scan on purpose (no regex
// dependency in the vendor): finds each secret key, walks to its quoted JSON
// value (escapes respected) and replaces the value with ***.
const
  SECRET_KEYS: array[0..3] of string = ('password', 'passkey', 'passfile', 'token');
  // lo que queda en el log en lugar del valor: UNA vez (estaba escrito en tres sitios)
  SECRETO_TAPADO = '***';

// [local change 2026-10-29] La clave como la LEE el binder: NormalizeKey
// (minusculas, sin '_'). Antes el masker casaba la clave LITERAL ("password"),
// y un "pass_word" o un "password" -que el binder liga igual como Password-
// se escribia en claro en el log (V163 de la 1.23.1, medido). Un solo lector.
function ClaveSecreta(const AKey: string): Boolean;
var
  K, N: string;
begin
  N := TMCPSerializer.NormalizeKey(AKey);
  for K in SECRET_KEYS do
    if N = K then
      Exit(True);
  Result := False;
end;

// [local change] Enmascara EL VALOR de toda clave secreta del arbol JSON, a
// cualquier profundidad y SEA DEL TIPO QUE SEA: solo se tapaba una cadena, y el
// binder liga un numero en un parametro de texto (un objeto, solo en uno
// [JsonComoTexto]), asi que "password": 12345678 llegaba a la tool Y al log en
// claro (F2 de la 1.30.1); y la peticion se escribe en el log ANTES de ligarla,
// asi que se tapa sea lo que sea. Recoge las claves antes de mutar (no se toca
// el objeto mientras se itera); quita y vuelve a poner, el patron de la casa.
procedure EnmascaraValoresSecretos(V: TJSONValue);
var
  Secretas: TArray<string>;
  Clave: string;
  I: Integer;
begin
  if V is TJSONObject then
  begin
    Secretas := nil;
    for I := 0 to TJSONObject(V).Count - 1 do
    begin
      var P := TJSONObject(V).Pairs[I];
      if ClaveSecreta(P.JsonString.Value) then
        Secretas := Secretas + [P.JsonString.Value]
      else
        EnmascaraValoresSecretos(P.JsonValue);
    end;
    for Clave in Secretas do
    begin
      TJSONObject(V).RemovePair(Clave).Free;
      TJSONObject(V).AddPair(Clave, TJSONString.Create(SECRETO_TAPADO));
    end;
  end
  else if V is TJSONArray then
    for var E in TJSONArray(V) do
      EnmascaraValoresSecretos(E);
end;

// [local change 2026-12-02] La comilla que cierra la cadena JSON cuya comilla de
// apertura esta en AAbre (un caracter escapado nunca la cierra), o Length(S) + 1
// si no se cierra. EL recorrido de una cadena: estaba escrito dos veces
// (revisores de la 1.30.1).
function CierreDeCadena(const S: string; AAbre: Integer): Integer;
begin
  Result := AAbre + 1;
  while (Result <= Length(S)) and (S[Result] <> '"') do
  begin
    if S[Result] = '\' then
      Inc(Result);
    Inc(Result);
  end;
  if Result > Length(S) then
    Result := Length(S) + 1;
end;

// [local change 2026-12-01] Donde acaba un valor JSON SIN comillas que empieza
// en AFrom (un numero, true/null, un objeto o una lista): la primera posicion
// que ya no es suya. Las cadenas de dentro se saltan con sus escapes; un valor
// sin cerrar llega al final.
function FinDelValorSinComillas(const S: string; AFrom: Integer): Integer;
var
  Nivel: Integer;
begin
  Result := AFrom;
  Nivel := 0;
  while Result <= Length(S) do
  begin
    case S[Result] of
      '"':
        Result := CierreDeCadena(S, Result);
      '{', '[':
        Inc(Nivel);
      '}', ']':
        begin
          if Nivel = 0 then
            Exit; // el cierre del objeto que contiene al valor
          Dec(Nivel);
          if Nivel = 0 then
            Exit(Result + 1);
        end;
      ',', ' ', #9, #13, #10:
        if Nivel = 0 then
          Exit;
    end;
    Inc(Result);
  end;
end;

// [local change] El barrido LITERAL, por si el cuerpo no es JSON valido (un
// cuerpo troceado) y para TODA linea del log (Lsp.LogSink la pasa entera, con su
// prefijo, que nunca es JSON): cada cadena seguida de sus dos puntos es una
// clave, y la juzga EL lector de claves (ClaveSecreta, el del arbol). Tenia su
// propia lista literal y "pass_word" o "pass_file", que el binder liga como sus
// claves, pasaban en claro; y un salto de linea tras los dos puntos dejaba el
// valor sin tapar (revisores de la 1.30.1). El valor, sea del tipo que sea (F2).
function MaskSecretValuesLiteral(const S: string): string;
const
  BLANCOS = [' ', #9, #13, #10];
var
  I, J, K, Fin: Integer;
begin
  Result := S;
  I := 1;
  while I <= Length(Result) do
  begin
    if Result[I] <> '"' then
    begin
      Inc(I);
      Continue;
    end;
    J := CierreDeCadena(Result, I);
    if J > Length(Result) then
      Break; // una cadena sin cerrar: no queda nada que sea un par
    // es una clave si tras ella, y sus blancos, vienen sus dos puntos
    K := J + 1;
    while (K <= Length(Result)) and CharInSet(Result[K], BLANCOS) do
      Inc(K);
    if (K > Length(Result)) or (Result[K] <> ':') or
       not ClaveSecreta(Copy(Result, I + 1, J - I - 1)) then
    begin
      I := J + 1;
      Continue;
    end;
    Inc(K);
    while (K <= Length(Result)) and CharInSet(Result[K], BLANCOS) do
      Inc(K);
    if K > Length(Result) then
      Break;
    if Result[K] = '"' then
    begin
      Fin := CierreDeCadena(Result, K);
      Result := Copy(Result, 1, K) + SECRETO_TAPADO + Copy(Result, Fin, MaxInt);
      I := K + Length(SECRETO_TAPADO) + 2; // tras su comilla de cierre
    end
    else
    begin
      Fin := FinDelValorSinComillas(Result, K);
      if Fin > K then
      begin
        Result := Copy(Result, 1, K - 1) + '"' + SECRETO_TAPADO + '"' + Copy(Result, Fin, MaxInt);
        I := K + Length(SECRETO_TAPADO) + 2;
      end
      else
        I := K; // sin valor ("password":,): lo que sigue se mira entero
    end;
  end;
end;

function MaskSecretValues(const S: string): string;
var
  V: TJSONValue;
begin
  V := nil;
  try
    try
      V := TJSONObject.ParseJSONValue(S);
    except
      V := nil;
    end;
    if V = nil then
      Exit(MaskSecretValuesLiteral(S)); // un cuerpo que no es JSON: el barrido literal
    EnmascaraValoresSecretos(V);
    Result := V.ToJSON;
  finally
    V.Free;
  end;
end;

const
  LOG_LEVEL_NAMES: array[TLogLevel] of string = ('DEBUG', 'INFO', 'WARN', 'ERROR');
  LOG_LEVEL_COLORS: array[TLogLevel] of Word = (7, 15, 14, 12);

{ TLogger }

class constructor TLogger.Create;
begin
  FLock := TCriticalSection.Create;
end;

class destructor TLogger.Destroy;
begin
  FreeAndNil(FInstance);
  FreeAndNil(FLock);
end;

constructor TLogger.CreateInstance;
begin
  inherited Create;
  FLogToConsole := False;
  FMinLogLevel := TLogLevel.Info;
end;

class function TLogger.Instance: TLogger;
begin
  if not Assigned(FInstance) then
  begin
    FLock.Enter;
    try
      if not Assigned(FInstance) then
        FInstance := TLogger.CreateInstance;
    finally
      FLock.Leave;
    end;
  end;
  Result := FInstance;
end;

procedure TLogger.DoWriteLog(const Level: TLogLevel; const Message: string);
var
  Timestamp: string;
  LogLine: string;
  {$IFDEF MSWINDOWS}
  ConsoleHandle: THandle;
  {$ENDIF}
begin
  if Level < FMinLogLevel then
    Exit;
    
  // [local change 2026-11-30] separadores FIJOS: ':' es el de hora de la region y
  // en otro idioma el log salia con otro (revisores del paisaje de la 1.30)
  Timestamp := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now, TFormatSettings.Invariant);
  LogLine := Format('[%s] [%-5s] %s', [Timestamp, LOG_LEVEL_NAMES[Level], Message]);
  
  FLock.Enter;
  try
    if FLogToConsole then
    begin
      {$IFDEF MSWINDOWS}
      if FUseStdErr then
        ConsoleHandle := GetStdHandle(STD_ERROR_HANDLE)
      else
        ConsoleHandle := GetStdHandle(STD_OUTPUT_HANDLE);
      SetConsoleTextAttribute(ConsoleHandle, LOG_LEVEL_COLORS[Level]);
      {$ENDIF}

      // [local change 2026-09-28] un cliente que cierra el stderr (o una
      // consola que no esta) no tumba el servidor al arrancar: el log de
      // consola se apaga y el de Lsp.LogSink (OnLogMessage) sigue (octava revision)
      try
        if FUseStdErr then
          WriteLn(ErrOutput, LogLine)
        else
          WriteLn(LogLine);
      except
        FLogToConsole := False;
      end;

      {$IFDEF MSWINDOWS}
      SetConsoleTextAttribute(ConsoleHandle, 7);
      {$ENDIF}
    end;
      
    if Assigned(FOnLogMessage) then
      FOnLogMessage(LogLine);
  finally
    FLock.Leave;
  end;
end;

class procedure TLogger.Debug(const Message: string);
begin
  Instance.DoWriteLog(TLogLevel.Debug, Message);
end;

class procedure TLogger.Debug(const Format: string; const Args: array of const);
begin
  Instance.DoWriteLog(TLogLevel.Debug, System.SysUtils.Format(Format, Args));
end;

class procedure TLogger.Info(const Message: string);
begin
  Instance.DoWriteLog(TLogLevel.Info, Message);
end;

class procedure TLogger.Info(const Format: string; const Args: array of const);
begin
  Instance.DoWriteLog(TLogLevel.Info, System.SysUtils.Format(Format, Args));
end;

class procedure TLogger.Warning(const Message: string);
begin
  Instance.DoWriteLog(TLogLevel.Warning, Message);
end;

class procedure TLogger.Warning(const Format: string; const Args: array of const);
begin
  Instance.DoWriteLog(TLogLevel.Warning, System.SysUtils.Format(Format, Args));
end;

class procedure TLogger.Error(const Message: string);
begin
  Instance.DoWriteLog(TLogLevel.Error, Message);
end;

class procedure TLogger.Error(const Format: string; const Args: array of const);
begin
  Instance.DoWriteLog(TLogLevel.Error, System.SysUtils.Format(Format, Args));
end;

class procedure TLogger.Error(const Exception: Exception);
begin
  Instance.DoWriteLog(TLogLevel.Error, System.SysUtils.Format('%s: %s', [Exception.ClassName, Exception.Message]));
end;

class function TLogger.GetLogToConsole: Boolean;
begin
  Result := Instance.FLogToConsole;
end;


class function TLogger.GetMinLogLevel: TLogLevel;
begin
  Result := Instance.FMinLogLevel;
end;

class function TLogger.GetOnLogMessage: TLogMessageProc;
begin
  Result := Instance.FOnLogMessage;
end;

class procedure TLogger.SetLogToConsole(const Value: Boolean);
var
  lInstance: TLogger;
begin
  lInstance := Instance;
  if Assigned(lInstance) then
    lInstance.FLogToConsole := Value;
end;


class procedure TLogger.SetMinLogLevel(const Value: TLogLevel);
var
  lInstance: TLogger;
begin
  lInstance := Instance;
  if Assigned(lInstance) then
    lInstance.FMinLogLevel := Value;
end;

class procedure TLogger.SetOnLogMessage(const Value: TLogMessageProc);
var
  lInstance: TLogger;
begin
  lInstance := Instance;
  if Assigned(lInstance) then
    lInstance.FOnLogMessage := Value;
end;

class function TLogger.GetUseStdErr: Boolean;
begin
  Result := Instance.FUseStdErr;
end;

class procedure TLogger.SetUseStdErr(const Value: Boolean);
var
  lInstance: TLogger;
begin
  lInstance := Instance;
  if Assigned(lInstance) then
    lInstance.FUseStdErr := Value;
end;

end.