unit Bat.RegexPila;

{ La regex del AGENTE no tumba el servidor (Lsp.Regex.TExprDelAgente).

  Medido el 6-oct-2026 (1.15.0): PCRE recursa en la pila de C y, sin tope
  propio, su limite de recursion es el de pasos (diez millones): (?:a|b)*c sobre
  una linea de 2.000 caracteres ya daba "Stack overflow" (SYS-006). El proceso
  aguanta el primero y el SEGUNDO desbordamiento lo TUMBA (la pagina de guarda
  de la pila ya se gasto): dos busquedas de una credencial de solo lectura
  bastaban para tirar el servicio. Con match_limit_recursion propio, PCRE se
  rinde y lo dice (SEARCH-005).

    P1  stdio, delphi_search: la linea larga CINCO veces en el MISMO proceso ->
        SEARCH-005 cada vez, y el servidor sigue contestando
    P2  stdio, vault_search (la misma puerta, el otro llamador): igual
    P3  HTTP (el modo del servicio, hilos de Indy): igual, en la misma sesion
    P4  control: el MISMO patron en una linea corta sigue encontrando (el tope no
        corta lo normal)

  Mutante (medido con el binario de antes del tope): P1 y P2 rojos, el primer
  desborde da SYS-006 y el proceso muere en la segunda busqueda; P3 rojo, desborda
  las cinco veces sin morir (cada peticion de este cliente abre conexion, y con
  ella hilo, nuevo: no gasta dos veces la misma pagina de guarda); P4 verde, es
  el control.

  De tests\python\test_regex_pila.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PATRON = '(?:a|b)*c';
  LA_VECES = 5;
  TOKEN = 'regexpila-token';

type
  TRegexPila = class(TPrueba)
  strict private
    function Cinco(ACliente: TCliente; const Tool: string; const Args: array of const; out AResumen: string): Boolean;
    procedure OtroServidor;
  public
    procedure Mide; override;
  end;

{ LA_VECES llamadas en el MISMO proceso: cuantas dijeron SEARCH-005 y si sigue vivo despues de cada una. }
function TRegexPila.Cinco(ACliente: TCliente; const Tool: string; const Args: array of const; out AResumen: string): Boolean;
begin
  AResumen := '';
  Result := True;
  for var X := 1 to LA_VECES do
  begin
    var R := ACliente.Call(Tool, Args);
    var Vivo := ACliente.Call('delphi_workspace', []).Contains('"server"');
    var Rinde := Es(R, SR_SEARCH_REGEX_CARA_FMT);
    var Desborda := R.Contains('Stack overflow');
    Result := Result and Rinde and not Desborda and Vivo;
    AResumen := AResumen + Format('rinde=%s desborda=%s vivo=%s | ', [BoolToStr(Rinde, True), BoolToStr(Desborda, True),
      BoolToStr(Vivo, True)]) + (if X = LA_VECES then Copy(R, 1, 160) else '');
    if not Vivo then
      Break;
  end;
end;

{ Cada caso con SU servidor stdio: si uno lo tumba (el mutante), el siguiente mide lo suyo y no la caida del anterior. }
procedure TRegexPila.OtroServidor;
begin
  if Srv <> nil then
    Cierra(Srv);
  Arranca(['DELPHI_MCP_VAULT_PATH=' + Base + '\vault', 'DELPHI_MCP_VAULT_READONLY=1'], 300);
end;

procedure TRegexPila.Mide;
begin
  // 100.000 caracteres: muy por encima del desborde
  var Larga_ := DupeString('ab', 50000);
  // un grupo con alternativa repetido: un nivel por caracter
  var Vault := Base + '\vault';
  for var D in [Jaula + '\larga', Jaula + '\corta', Vault] do
    CreaCarpeta(D);
  EscribeDos(Jaula + '\larga\f.txt', Larga_ + #10);
  EscribeDos(Jaula + '\corta\f.txt', DupeString('ab', 100) + 'c'#10);
  EscribeDos(Vault + '\MEMORY.md', '# indice'#10);
  EscribeDos(Vault + '\nota.md', '# nota'#10#10 + Larga_ + #10);
  var Dicho: string;
  OtroServidor;
  var Bien := Cinco(Srv, 'delphi_search', ['root', Jaula + '\larga', 'query', PATRON, 'regex', True, 'pattern', '*.txt'], Dicho);
  Check(Format('P1 stdio delphi_search: %d veces la linea larga, SEARCH-005 y vivo', [LA_VECES]), Bien, Dicho);
  OtroServidor;
  Bien := Cinco(Srv, 'vault_search', ['target', 'content', 'pattern', PATRON], Dicho);
  Check(Format('P2 stdio vault_search: %d veces la nota larga, SEARCH-005 y vivo', [LA_VECES]), Bien, Dicho);
  OtroServidor;
  var R := Llama('delphi_search', ['root', Jaula + '\corta', 'query', PATRON, 'regex', True, 'pattern', '*.txt']);
  Check('P4 control: el mismo patron en una linea de 201 caracteres sigue encontrando', TJson.De(R)['total'].Num = 1,
    Copy(R, 1, 200));
  var Work := Base + '\http';
  CreaCarpeta(Work);
  var EXEH := CopiaExe(Work, []);
  EscribeDos(Work + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  var Port := PuertoLibre;
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1'], EXEH);
  var Cli: TCliente := Cliente(Port, TOKEN, 300, 'regexpila');
  Bien := Cinco(Cli, 'delphi_search', ['root', Jaula + '\larga', 'query', PATRON, 'regex', True, 'pattern', '*.txt'], Dicho);
  Check(Format('P3 HTTP (modo servicio): %d veces la linea larga en la misma sesion, SEARCH-005 y vivo', [LA_VECES]),
    Bien and Proc.Vivo, Dicho);
  // sys.exit: la carpeta se borra en el finally
end;

initialization
  Apunta('regex_pila', 'regex de pila battery', TRegexPila);

end.
