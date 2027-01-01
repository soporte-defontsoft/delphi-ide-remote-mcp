unit Bat.ListasOperador1231;

{ Una lista del operador se lee con UN lector (V128 de la 1.23.1).

  Las listas del settings.ini y del entorno se troceaban de cinco formas: GitRemotes y RemoteHosts
  por coma y punto y coma, recortadas al usarlas; AdbAllowedDevices y RemoteRunProjects solo por
  punto y coma; SharedFolders y el Only= de [Tools] por las dos, SIN recortar. "a, b" dejaba la
  entrada " b", que no casaba nunca: lo que el operador declaro se negaba, en silencio. Ahora
  Lsp.Settings.EntradasDeLista (la coma solo en las listas de NOMBRES: una ruta puede llevarla).

    O1 DELPHI_MCP_TOOLS_ONLY=delphi_read, delphi_list: se anuncian las dos (ROJA contra 281f9ba: solo
       delphi_read)
    O2 [Tools] Only= del settings.ini, igual (ROJA)
    O3 DELPHI_MCP_ADB_DEVICES=192.0.2.1, 192.0.2.2: el segundo no es ADB-005 (ROJA); uno que no
       esta, si (control: la lista sigue cerrada)
    O4 AdbAllowedDevices= de un [Workspace.*], por HTTP con su token: igual (ROJA)

  Las direcciones son de TEST-NET (192.0.2.x): no hay nada detras.

  De tests\python\test_listas_operador_1231.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-listas-operador';
  LA_LISTA = '192.0.2.1, 192.0.2.2';

type
  TListasOperador1231 = class(TPrueba)
  strict private
    function Stdio(N: Integer; const Entorno: array of const; const Ini: string = ''): TCliente;
    function Anunciadas(const Srv_: TCliente): TArray<string>;
    function AdbPasa(Call: TCliente; const Device: string): Boolean;
    function AdbNegado(Call: TCliente; const Device: string): Boolean;
  public
    procedure Mide; override;
  end;

function TListasOperador1231.Stdio(N: Integer; const Entorno: array of const; const Ini: string = ''): TCliente;
begin
  var D := Base + '\' + Format('s%d', [N]);
  var Exe_ := CopiaExe(D, []);
  if Ini <> '' then
  begin
    EscribeDos(D + '\settings.ini', Ini);
  end;
  Result := Arranca(EntornoDe(Entorno), 120, '', Exe_);
end;

function TListasOperador1231.Anunciadas(const Srv_: TCliente): TArray<string>;
begin
  var M := TJson.De(Srv_.Entera('tools/list', Obj([])));
  Result := Cada(M['result']['tools'].Lista, function(const T: TJson): string
begin
  Result := T.Debe('name').Txt;
end);
end;

{ La lista lo deja pasar: contesta lo que viene DETRAS de ella (devices no lleva device, ADB-028). Un 'not adb_negado' lo cumplia tambien un silencio (28-dic-2026, contra un servidor mudo). }
function TListasOperador1231.AdbPasa(Call: TCliente; const Device: string): Boolean;
begin
  Result := Es(Call.Call('delphi_adb', ['command', 'devices', 'device', Device]), SR_ADB_NO_VA_CON_COMANDO_FMT);
end;

function TListasOperador1231.AdbNegado(Call: TCliente; const Device: string): Boolean;
begin
  Result := Es(Call.Call('delphi_adb', ['command', 'devices', 'device', Device]), SR_ADB_ALLOWLIST_FMT);
end;

procedure TListasOperador1231.Mide;
begin
  var Srv_: TCliente := Stdio(1, ['DELPHI_MCP_TOOLS_ONLY', 'delphi_read, delphi_list']);
  var N := Anunciadas(Srv_);
  Check('O1 DELPHI_MCP_TOOLS_ONLY con coma y blanco: se anuncian las dos',
    (Menos(['delphi_read', 'delphi_list'], N) = nil) and not MatchStr('delphi_edit', N), Junta(Ordena(N)));
  Srv_ := Stdio(2, [], '[Tools]'#10'Only=delphi_read, delphi_list'#10);
  N := Anunciadas(Srv_);
  Check('O2 [Tools] Only= del settings.ini con coma y blanco: se anuncian las dos',
    (Menos(['delphi_read', 'delphi_list'], N) = nil) and not MatchStr('delphi_edit', N), Junta(Ordena(N)));
  Srv_ := Stdio(3, ['DELPHI_MCP_ADB_DEVICES', LA_LISTA]);
  Check('O3 DELPHI_MCP_ADB_DEVICES con coma y blanco: el segundo esta en la lista',
    AdbPasa(Srv_, '192.0.2.2'));
  Check('O3 ...y uno que no esta sigue negado (ADB-005)', AdbNegado(Srv_, '192.0.2.3'));
  var D := Base + '\h4';
  var Exe4 := CopiaExe(D, []);
  EscribeDos(D + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10'AdbAllowedDevices=%s'#10,
    [TOKEN, Jaula, LA_LISTA]));
  var Puerto := PuertoLibre;
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1'], Exe4);
  var C: TCliente := Cliente(Puerto, TOKEN, 120, 'listas-operador');
  Check('O4 AdbAllowedDevices= de un workspace con coma y blanco: el segundo esta en la lista',
    AdbPasa(C, '192.0.2.2'));
  Check('O4 ...y uno que no esta sigue negado (ADB-005)', AdbNegado(C, '192.0.2.3'));
end;

initialization
  Apunta('listas_operador_1231', 'listas del operador 1.23.1 (V128)', TListasOperador1231);

end.
