unit Bat.Round24;

{ E2E battery for v0.89.0-beta - one auth mechanism: workspaces.

  Operator decision (2026-09-11, after his own [Workopenclaw]+AuthToken= section
  vanished silently and its token answered 401 with no clue anywhere):

    - inside a [Workspace.<name>] section, AuthToken= works as an ALIAS of
      Token= (everyone had typed AuthToken= for years; the hand repeats it);
    - the startup log LISTS the loaded workspaces and WARNS about
      misconfigurations: misspelled sections ([Workopenclaw]), tokenless
      workspaces, unparseable roots. La vieja seccion global de seguridad es
      INERTE desde v0.98: ni autentica, ni avisa, ni existe (A4a/A4b).

    A1  AuthToken= inside a workspace section authenticates (alias)
    A2  a misspelled [Workopenclaw] section: token 401 AND a startup AVISO
        naming the section and the right format
    A3  a tokenless workspace: startup AVISO says IGNORADA and names the key
    A4  startup lists 'Workspaces:' with default (legacy pair) + the sections

  De tests\python\test_round24.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba;

type
  TRound24 = class(TPrueba)
  strict private
    Port: Integer;
    procedure Init(out ASale1: Integer; out ASale2: string; const Tok: string; const Name: string);
  public
    procedure Mide; override;
  end;

{ (status HTTP, mensajes) del initialize con ese token: un 401 no lanza. }
procedure TRound24.Init(out ASale1: Integer; out ASale2: string; const Tok: string; const Name: string);
begin
  var Resp := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Port]), EnJson(Obj(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize',
    'params', Obj(['protocolVersion', '2025-06-18', 'capabilities', Obj([]), 'clientInfo', Obj(['name', Name, 'version', '1'])])])),
    Tok);
  ASale1 := Resp.Codigo;
  ASale2 := '';
  if MensajesDe(Resp.Cuerpo) <> nil then
    ASale2 := MensajesDe(Resp.Cuerpo)[0];
end;

procedure TRound24.Mide;
begin
  var Exedir := ExtractFileDir(Exe);
  CreaCarpeta(Exedir);
  CreaCarpeta(Jaula + '\alias');
  // the alias, on purpose the misspelled section, verbatim tokenless: ignored with a warning una seccion que nunca existio: la
  // vara de A4b
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Security]', 'AuthToken=op-24', '', '[Workspace]', Format('Roots=%s', [Jaula]), '', '[Workspace.Alias]',
    'AuthToken=alias-24', Format('Roots=%s', [Jaula + '\alias']), '', '[Workopenclaw]', 'Token=perdido-24',
    Format('Roots=%s', [Jaula]), '', '[Workspace.SinToken]', Format('Roots=%s', [Jaula]), '', '[Inventada24]', 'Clave=1', '']));
  Port := PuertoLibre;
  // espera a que ESCUCHE (antes un sleep fijo de 2,5 s); solo loopback
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1'], '', False, Base + '\salida.txt');
  // A1: the alias authenticates and is jailed to its workspace
  var Nada0: Integer;
  var M: string;
  Init(Nada0, M, 'alias-24', 'alias-check');
  Check('A1 AuthToken= dentro del workspace autentica (alias de Token=)', TJson.De(M)['result'].Algo, M);
  // A1b: ...y la sesion queda en SU workspace, con SU raiz: el comentario de A1 prometia la jaula y solo se miraba que el
  // initialize contestara (revisor de baterias de la 1.27)
  var Ca: TCliente := Cliente(Port, 'alias-24', 60, 'alias-ws');
  var Wa := TJson.De(Ca.Call('delphi_workspace', []));
  var Raices := Wa['roots'];
  Check('A1b ...y la sesion queda en SU workspace (Alias), con su raiz y solo esa',
    (Wa['workspace'].Txt.ToLower = 'alias') and (Length(Raices.Lista) = 1) and
    Raices.Debe('[0]').Txt.TrimRight(['\']).ToLower.EndsWith('\jail\alias'), Dice([Wa['workspace'].Txt, Raices.Txt]));
  // A2: the misspelled section's token gets 401
  var St: Integer;
  var Nada1: string;
  Init(St, Nada1, 'perdido-24', 'x');
  Check('A2 el token de [Workopenclaw] (mal escrita) da 401', St = 401, IntToStr(St));
  // v0.98: la seccion [Security] del ini es INERTE - ni autentica ni existe
  Init(St, Nada1, 'op-24', 'op');
  Check('A4a un AuthToken en la vieja seccion global es INERTE: 401', St = 401, IntToStr(St));
  Para(Proc);
  var Sale := TextoUtf8(Base + '\salida.txt');
  // Line by line: in English all three warnings say IGNORED and two of them name [Workspace.<name>] and Token= (the Spanish
  // IGNORADA was only this one's)
  var Avisos := LosQue(Lineas(Sale), function(const L: string): Boolean
begin
  Result := L.Contains('WARN');
end);
  Check('A2b el arranque AVISA de la seccion mal escrita, por su nombre', Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Workopenclaw]') and L.Contains('[Workspace.<name>]');
end), Junta(Avisos));
  Check('A3 el arranque AVISA del workspace sin token (IGNORADA, clave Token=)',
    Alguno(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Workspace.SinToken]') and L.Contains('IGNORED') and L.Contains('Token=');
end), Junta(Avisos));
  Check('A4 el arranque LISTA los workspaces (sin ningun "default")', Sale.Contains('Workspaces:') and
    Sale.Contains('Alias') and not Sale.Contains('default'), Cola(Sale, 500));
  // v0.98: el servidor "no la lee, no avisa de ella ni sabe que existio". Desde la 1.29.1 (B10) avisa de TODA seccion que no
  // lee; lo que A4b vigila es que [Security] no tenga codigo propio: su aviso es el MISMO que el de una seccion inventada, y
  // no sale en ningun otro sitio
  var Suyo := Cada(LosQue(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Security]');
end), function(L: string): string
begin
  Result := EnDos(L, 'WARNING:')[High(EnDos(L, 'WARNING:'))];
end);
  var Vara := Cada(LosQue(Avisos, function(const L: string): Boolean
begin
  Result := L.Contains('[Inventada24]');
end), function(L: string): string
begin
  Result := (EnDos(L, 'WARNING:')[High(EnDos(L, 'WARNING:'))]).Replace('[Inventada24]', '[Security]');
end);
  Check('A4b la seccion retirada no la conoce nadie: su aviso es el de una seccion inventada (v0.98, B10)',
    (Length(Suyo) = 1) and Iguales(Suyo, Vara) and (Veces('Security', Sale) = 1),
    Dice([Junta(Suyo), Junta(Vara), Cola(Sale, 600)]));
end;

initialization
  Apunta('round24', 'round-24 battery', TRound24);

end.
