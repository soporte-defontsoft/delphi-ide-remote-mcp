unit Bat.AuditoriaSalidas136;

{ Lo pequeno de la auditoria externa de la 1.35 (GPT Astra 6.3) y lo que salio al contrastarla, medido el 20-dic-2026:
  respuestas que decian otra cosa que lo que habia.

    V1 F13: vault_read offset=2 limit=2147483647 de una nota de 3 lineas -> las lineas 2 y 3 (ROJO contra la 1.35.0:
       se desbordaba, 0 lineas y volvia a proponer offset 2: un bucle)
    V2 (guarda) delphi_read fromline=2 limit=2147483647 -> las mismas (ya tenia la guarda; ahora es la misma)
    G1 F12: delphi_git status con offset=1 conserva la columna X: " M estado.txt" (ROJO: "M estado.txt", que se lee
       como preparado en el indice)
    G2 F12: un diff cuya ultima linea de contexto es una linea en blanco la conserva (" ") (ROJO: el Trim se la comia)
    M1 A09: un mensaje que no se deja borrar -> MSGS-008 lo nombra, no MSGS-004 "no volveran a salir" (ROJO)
    M2 ...suelto, la siguiente lectura lo entrega otra vez y lo borra: MSGS-004
    B1 hallazgo propio: un build que FALLA tras los reintentos por el exe cogido lleva lockedRetries pero NO la nota
       "The result is good" (ROJO)
    H1 hallazgo propio, por HTTP: delphi_fetch con offset>0 y sin maxbytes trae el trozo pequeno (1 MiB), no 8 MB en
       base64 (ROJO)

  De tests\python\test_auditoria_salidas_136.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  NOMBRE = 'auditoria-salidas';
  TOKEN = 'test-token-salidas-136';

type
  TAuditoriaSalidas136 = class(TPrueba)
  strict private
    Repo_: string;
    function Sujeta(const P: string; Comparte: Integer): THandle;
    function Numeros(const T: string): TArray<string>;
    function Git(const Args: TArray<string>): TSalida;
  public
    procedure Mide; override;
  end;

function TAuditoriaSalidas136.Sujeta(const P: string; Comparte: Integer): THandle;
begin
  Result := CreateFile(PChar(P), GENERIC_READ, Comparte, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if Result = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
end;

function TAuditoriaSalidas136.Numeros(const T: string): TArray<string>;
begin
  Result := Cada(Todas(T, '(?m)' + '^\s*(\d+)\|linea'), function(N: string): string
begin
  Result := IntToStr(StrToInt(N));
end);
end;

function TAuditoriaSalidas136.Git(const Args: TArray<string>): TSalida;
begin
  Result := Ejecuta(['git', '-c', 'user.name=bateria', '-c', 'user.email=bateria@example.invalid', '-c',
    'core.autocrlf=false'] + Args, Repo_);
end;

procedure TAuditoriaSalidas136.Mide;
begin
  var Vault := Base + '\vault';
  var Work := Base + '\work';
  var S := ExtractFileDir(Exe);
  for var D in [Vault, Work] do
    CreaCarpeta(D);
  Escribe(Vault + '\MEMORY.md', Crlf('''
    # MEMORY

    - indice

    '''));
  Escribe(Vault + '\corta.md', 'linea 1'#13#10'linea 2'#13#10'linea 3'#13#10);
  Escribe(Work + '\corta.md', 'linea 1'#13#10'linea 2'#13#10'linea 3'#13#10);
  var MSG := Buzon(S + '\messages', NOMBRE);
  CreaCarpeta(MSG);
  Arranca(['DELPHI_MCP_ROOTS=' + Work, 'DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=1'], 300, '', '', NOMBRE);
  var R := Llama('vault_read', ['path', 'corta.md', 'offset', 2, 'limit', 2147483647]);
  Check('V1 vault_read offset=2 limit=MaxInt: las lineas 2 y 3 (ROJO contra la 1.35.0: 0 lineas y otra vez offset 2)',
    Iguales(Numeros(R), [IntToStr(2), IntToStr(3)]), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Work + '\corta.md', 'fromline', 2, 'limit', 2147483647]);
  Check('V2 (guarda) delphi_read fromline=2 limit=MaxInt: las mismas', Iguales(Numeros(R), [IntToStr(2), IntToStr(3)]),
    Copy(R, 1, 300));
  Repo_ := Work + '\repo';
  CreaCarpeta(Repo_);
  Git(['init', '-q']);
  Escribe(Repo_ + '\estado.txt', '''
    primera
    segunda


    ''');
  Git(['add', 'estado.txt']);
  Git(['commit', '-q', '-m', 'inicio']);
  Escribe(Repo_ + '\estado.txt', '''
    primera
    segunda cambiada


    ''');
  R := Llama('delphi_git', ['command', 'status', 'repo', Repo_, 'offset', 1]);
  Check('G1 status offset=1 conserva la columna X del porcelain: " M estado.txt" (ROJO contra la 1.35.0)',
    TRegEx.Match(R, '(^|\n) M estado\.txt').Success, Copy(R, 1, 300));
  R := Llama('delphi_git', ['command', 'diff', 'repo', Repo_]);
  Check('G2 un diff que acaba en una linea de contexto en blanco la conserva (ROJO contra la 1.35.0: el Trim se la comia)',
    R.EndsWith(#10'+segunda cambiada'#10' '), Cola(R, 120));
  var M := MSG + '\20261220-1200-aviso.md';
  Escribe(M, Crlf('''
    # Aviso

    Haz una cosa.

    '''));
  // comparte la lectura, no el borrado
  var H := Sujeta(M, 1);
  try
    R := Llama('delphi_messages', ['command', 'read']);
  finally
    CloseHandle(H);
  end;
  Check('M1 un mensaje que no se deja borrar: MSGS-008 lo nombra, no MSGS-004 (ROJO contra la 1.35.0)',
    Es(R, SN_MESSAGES_NO_BORRADOS_FMT) and R.Contains('20261220-1200-aviso.md') and not Es(R, SN_MESSAGES_DELIVERED) and
    Existe(M), Cola(R, 400));
  R := Llama('delphi_messages', ['command', 'read']);
  Check('M2 ...suelto, se entrega otra vez y se borra: MSGS-004', Es(R, SN_MESSAGES_DELIVERED) and
    R.Contains('Haz una cosa') and not Existe(M), Cola(R, 300));
  var P_2 := Work + '\B';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'B', 'dir', P_2], 120);
  var R1 := Llama('delphi_build', ['project', P_2 + '\B.dproj', 'platform', 'Win64'], 600);
  var ExeB := P_2 + '\Win64\Debug\B.exe';
  if Existe(ExeB) then
    H := Sujeta(ExeB, 0)
  else
    H := 0;
  try
    R := Llama('delphi_build', ['project', P_2 + '\B.dproj', 'platform', 'Win64'], 600);
  finally
    if H <> 0 then
      CloseHandle(H);
  end;
  var J := TJson.De(R);
  Check('B1 un build que FALLA tras los reintentos: lockedRetries, sin la nota "the result is good" (ROJO contra la 1.35.0)',
    (H <> 0) and J['success'].No and (J['lockedRetries'].Num > 0) and not J.Trae('lockedRetriesNote'),
    Dice([Copy(R1, 1, 200), Copy(R, 1, 400)]));
  // H1, por HTTP: un fichero de 3 MiB, el trozo de offset>0 sin maxbytes
  var Grande := Work + '\grande.bin';
  EscribeCrudo(Grande, Azar((3 * 1024) * 1024));
  var Port := PuertoLibre;
  var SH := Base + '\h';
  var EXEH := CopiaExe(SH, []);
  EscribeDos(SH + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10'Token=%s'#10'Roots=%s'#10, [Port, TOKEN, Work]));
  ArrancaHttp(Port, nil, EXEH, True);
  var C: TCliente := Cliente(Port, TOKEN, 120, 'salidas136');
  R := C.Call('delphi_fetch', ['path', Grande, 'offset', 1048576]);
  J := TJson.De(R);
  var Trozo := Length(DeBase64(IfThen(J['chunkBase64'].Algo, J['chunkBase64'].Txt, '')));
  Check('H1 delphi_fetch por HTTP con offset>0 y sin maxbytes: el trozo pequeno (1 MiB), no 8 MB inline (ROJO contra la ' +
      '1.35.0: 2 MiB, todo lo que quedaba)', (J['bytes'].Num = 1048576) and (Trozo = 1048576),
    Dice([J['bytes'].Txt, Trozo, Copy(R, 1, 200)]));
end;

initialization
  Apunta('auditoria_salidas_136', 'respuestas que dicen lo que hay (lo pequeno de la auditoria externa de la 1.35)',
    TAuditoriaSalidas136);

end.
