unit Bat.IniDuplicados;

{ Duplicados en settings.ini (David, 2026-09-23): un copia-pega futuro puede
  dejar el mismo token en dos workspaces, la misma clave dos veces en una
  seccion o la misma seccion dos veces. TIniFile lee lo primero y calla; el
  servidor CIERRA los workspaces afectados (403 SYS-034 con su token: era 401
  hasta J9 de la 1.18.2) y lo dice al arrancar.

    D1  dos workspaces con el mismo Token=: los dos cerrados (403)
    D2  Token= igual a ReadOnlyToken= en uno: 403 (con cualquiera de los dos)
    D3  clave repetida dentro de la seccion (Roots= dos veces): 403
    D4  seccion escrita dos veces: 403 con el token de la primera, 401 con el de
        la segunda (que no es el de ningun workspace cargado)
    D5  el workspace limpio de al lado sigue entrando, y se llama como se llama
    D6  el arranque nombra cada caso (AVISO ...)

  De tests\python\test_ini_duplicados.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TIniDuplicados = class(TPrueba)
  strict private
    Port: Integer;
    procedure Init(out ASale1: Integer; out ASale2: string; out ASale3: string; const Tok: string);
    procedure Cerrado(const ANombre, Tok: string);
    function WorkspaceName(const Tok: string): string;
  public
    procedure Mide; override;
  end;

{ HTTP status of an initialize with that Bearer, the session id and the body. }
procedure TIniDuplicados.Init(out ASale1: Integer; out ASale2: string; out ASale3: string; const Tok: string);
begin
  var R := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Port]), EnJson(Obj(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params',
    Obj(['protocolVersion', PROTOCOLO, 'capabilities', Obj([]), 'clientInfo', Obj(['name', 'inidup', 'version', '1'])])])), Tok);
  ASale1 := R.Codigo;
  ASale2 := (if R.Codigo >= 400 then '' else R.Cabecera('Mcp-Session-Id'));
  ASale3 := R.Cuerpo;
end;

{ (es el 403 del workspace CERRADO, detalle): el 403 con SU motivo, SYS-034; con el codigo a secas pasaba el 403 de otra puerta (revisor de baterias de la 1.27). }
procedure TIniDuplicados.Cerrado(const ANombre, Tok: string);
var
  St: Integer;
  Sid, Body: string;
begin
  Init(St, Sid, Body, Tok);
  Check(ANombre, (St = 403) and Es(Body, SR_SYS_WORKSPACE_CERRADO_FMT), Dice([St, Copy(Body, 1, 200)]));
end;

function TIniDuplicados.WorkspaceName(const Tok: string): string;
begin
  Result := TJson.De(Cliente(Port, Tok).Call('delphi_workspace', []))['workspace'].Txt;
end;

procedure TIniDuplicados.Mide;
var
  Proc: TServidorHttp;
begin
  var Exedir := Base + '\srv';
  // D1: copia-pega del token D2 D3 D4
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.Uno]', 'Token=t-uno', Format('Roots=%s', [Jaula]), '', '[Workspace.Dos]',
    'Token=t-uno', Format('Roots=%s', [Jaula]), '', '[Workspace.Tres]', 'Token=t-tres', 'ReadOnlyToken=t-tres',
    Format('Roots=%s', [Jaula]), '', '[Workspace.Cuatro]', 'Token=t-cuatro', Format('Roots=%s', [Jaula]),
    Format('Roots=%s', [Jaula]), '', '[Workspace.Cinco]', 'Token=t-cinco', Format('Roots=%s', [Jaula]), '',
    '[Workspace.Cinco]', 'Token=t-cinco-bis', Format('Roots=%s', [Jaula]), '', '[Workspace.Limpio]', 'Token=t-limpio',
    Format('Roots=%s', [Jaula]), '']));
  var Code: Integer;
  var Sid: string;
  var Nada2: string;
  Port := PuertoLibre;
  // lo que dice al arrancar (los AVISO de D6) va a un FICHERO: una tuberia que nadie lee hasta matarlo puede llenarse y
  // bloquear al servidor
  var LOG := Base + '\arranque.log';
  Proc := ArrancaHttp(Port, nil, '', False, LOG);
  try
    // el token bueno de un workspace CERRADO: 403 SYS-034 (J9 de la 1.18.2; era 401)
    Cerrado('D1 token compartido: el primero 403 SYS-034 (cerrado)', 't-uno');
    Cerrado('D2 Token = ReadOnlyToken: 403 SYS-034 (cerrado)', 't-tres');
    Cerrado('D3 clave repetida en la seccion: 403 SYS-034 (cerrado)', 't-cuatro');
    Cerrado('D4 seccion repetida: 403 SYS-034 (cerrado) con el primer token', 't-cinco');
    Init(Code, Sid, Nada2, 't-cinco-bis');
    Check('D4 seccion repetida: 401 con el segundo token', Code = 401, Dice([Code, Sid]));
    Init(Code, Sid, Nada2, 't-limpio');
    Check('D5 el workspace limpio entra', (Code = 200) and (Sid <> ''), Dice([Code, Sid]));
    if Sid <> '' then
      Check('D5 y se llama Limpio', WorkspaceName('t-limpio') = 'Limpio', '');
  finally
    Para(Proc);
  end;
  var Avisos := LosQue(Lineas(TextoUtf8(LOG)), function(const L: string): Boolean
begin
  Result := L.Contains('WARNING');
end);
  Check('D6 arranque: nombra el par que comparte token', Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Workspace.Uno] and [Workspace.Dos]');
end), Junta(Avisos));
  Check('D6 arranque: nombra Token = ReadOnlyToken', Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Workspace.Tres]') and L.Contains('SAME value');
end), Junta(Avisos));
  Check('D6 arranque: nombra la clave repetida', Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Workspace.Cuatro] repeats the key Roots');
end), Junta(Avisos));
  Check('D6 arranque: nombra la seccion repetida', Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Workspace.Cinco] appears TWICE');
end), Junta(Avisos));
  // su carpeta, con su copia del exe (revisor de baterias de la 1.27)
end;

initialization
  Apunta('ini_duplicados', 'ini duplicados', TIniDuplicados);

end.
