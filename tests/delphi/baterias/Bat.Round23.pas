unit Bat.Round23;

{ E2E battery for v0.88.0-beta - token-scoped workspaces ([Workspace.*]).

  The secret decides the jail, not the self-declared agent name: each
  [Workspace.<name>] section carries its own Token (read-write inside its
  Roots), optional ReadOnlyToken, and optional Profile. HARD boundary by
  operator decision (2026-08-28): other workspaces' roots are not even
  READABLE. The operator is just the widest workspace (v0.91: workspace o nada).

  Overlap is deliberate and must never subtract: here Workspace.Ancho holds a
  whole tree and Workspace.Fino holds a THIRD-LEVEL subfolder of that same
  tree (the operator's exact case). Ancho still sees the subfolder; Fino never
  leaves it.

    W1  wrong token: 401
    W2  Fino (subfolder root): writes inside; write AND read outside -> refused
    W3  Ancho: writes its whole tree INCLUDING Fino's subfolder (no subtraction),
        but not the operator's area outside its root
    W4  operator token: everything, as always
    W5  per-workspace ReadOnlyToken: reads inside its roots, cannot write
    W6  per-workspace Profile=reader trims that token's tools/list only

  De tests\python\test_round23.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRound23 = class(TPrueba)
  strict private
    Port: Integer;
    function Session(const Token: string; const Name: string): TCliente;
  public
    procedure Mide; override;
  end;

function TRound23.Session(const Token: string; const Name: string): TCliente;
begin
  Result := Cliente(Port, Token, 120, Name);
end;

procedure TRound23.Mide;
begin
  var Exedir := Base + '\srv';
  var Ancho := Jaula + '\ancho';
  // 3rd-level subfolder of ANCHO
  var Fino := Ancho + '\a\b\c';
  CreaCarpeta(Exedir);
  CreaCarpeta(Fino);
  CreaCarpeta(Ancho + '\otra');
  EscribeDos(Ancho + '\otra\s.pas', 'unit s;'#10);
  EscribeDos(Fino + '\dentro.pas', 'unit dentro;'#10);
  EscribeDos(Jaula + '\fuera.txt', 'operador'#10);
  var OP := 'op-token-23';
  var TA := 'tok-ancho-23';
  var TF := 'tok-fino-23';
  var Tfro := 'tok-fino-ro-23';
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Workspace.Operador]', Format('Token=%s', [OP]), Format('Roots=%s', [Jaula]), '', '[Workspace]',
    Format('Roots=%s', [Jaula]), '', '[Workspace.Ancho]', Format('Token=%s', [TA]), Format('Roots=%s', [Ancho]), '',
    '[Workspace.Fino]', Format('Token=%s', [TF]), Format('ReadOnlyToken=%s', [Tfro]), Format('Roots=%s', [Fino]),
    'Profile=reader', '']));
  Port := PuertoLibre;
  // espera a que ESCUCHE (antes un sleep fijo de 2,3 s); solo loopback
  ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  // W1: wrong token -> 401
  var St := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Port]),
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},' +
    '"clientInfo":{"name":"x","version":"1"}}}', 'token-malo').Codigo;
  Check('W1 token malo: 401', St = 401, IntToStr(St));
  // W2: Fino - a 3rd-level subfolder as its whole world
  var Sf: TCliente := Session(TF, 'fino');
  var R := Sf.Call('delphi_textedit', ['path', Fino + '\mio.txt', 'create', True, 'content', 'x']);
  Check('W2 Fino escribe dentro de su subcarpeta', Existe(Fino + '\mio.txt'), Copy(R, 1, 160));
  R := Sf.Call('delphi_textedit', ['path', Ancho + '\hack.txt', 'create', True, 'content', 'x']);
  Check('W2 Fino NO escribe fuera (un nivel arriba)', Rechazado(R) and Es(R, SR_JAIL_FMT) and not Existe(Ancho + '\hack.txt'),
    Copy(R, 1, 160));
  R := Sf.Call('delphi_read', ['path', Ancho + '\otra\s.pas']);
  Check('W2 frontera DURA: Fino ni siquiera LEE fuera de su root', Rechazado(R) and Es(R, SR_JAIL_FMT) and
    not R.Contains('unit s'), Copy(R, 1, 160));
  R := Sf.Call('delphi_list', ['root', Jaula]);
  Check('W2 Fino tampoco lista el arbol del operador', Rechazado(R) and Es(R, SR_JAIL_FMT) and not R.Contains('fuera.txt'),
    Copy(R, 1, 160));
  // W3: Ancho - overlap never subtracts
  var Sa: TCliente := Session(TA, 'ancho');
  R := Sa.Call('delphi_textedit', ['path', Fino + '\de-ancho.txt', 'create', True, 'content', 'x']);
  Check('W3 Ancho SI escribe en la subcarpeta que ademas es root de Fino (el solape no resta)', Existe(Fino + '\de-ancho.txt'),
    Copy(R, 1, 160));
  R := Sa.Call('delphi_textedit', ['path', Ancho + '\suyo.txt', 'create', True, 'content', 'x']);
  Check('W3 Ancho escribe en su arbol', Existe(Ancho + '\suyo.txt'), Copy(R, 1, 160));
  R := Sa.Call('delphi_read', ['path', Jaula + '\fuera.txt']);
  Check('W3 Ancho no sale de su workspace (zona del operador vetada)', Rechazado(R) and Es(R, SR_JAIL_FMT) and
    not R.Contains('operador'), Copy(R, 1, 160));
  // W4: operator token - everything, as always
  var So: TCliente := Session(OP, 'operador');
  R := So.Call('delphi_read', ['path', Fino + '\dentro.pas']);
  Check('W4 operador lee dentro de Fino', R.Contains('unit dentro'), Copy(R, 1, 160));
  R := So.Call('delphi_textedit', ['path', Jaula + '\op.txt', 'create', True, 'content', 'x']);
  Check('W4 operador escribe en la raiz global', Existe(Jaula + '\op.txt'), Copy(R, 1, 160));
  // W5: per-workspace read-only token
  var Sro: TCliente := Session(Tfro, 'fino-ro');
  R := Sro.Call('delphi_read', ['path', Fino + '\dentro.pas']);
  Check('W5 token RO del workspace lee dentro', R.Contains('unit dentro'), Copy(R, 1, 160));
  R := Sro.Call('delphi_textedit', ['path', Fino + '\ro.txt', 'create', True, 'content', 'x']);
  // el rechazo CONCRETO del modo lectura, y el fichero sin crear (antes bastaba con que no existiera: un timeout o cualquier
  // error pasaban)
  Check('W5 token RO no escribe ni dentro', Rechazado(R) and Es(R, SR_READ_ONLY_FMT) and not Existe(Fino + '\ro.txt'),
    Copy(R, 1, 160));
  R := Sro.Call('delphi_read', ['path', Ancho + '\otra\s.pas']);
  Check('W5 token RO tampoco lee fuera de sus roots', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 160));
  // W6: per-workspace Profile trims only that token's listing
  var NamesF := ToolsDe(Sf);
  var NamesA := ToolsDe(Sa);
  Check('W6 Profile=reader del workspace Fino recorta SU tools/list', not MatchStr('delphi_edit', NamesF) and
    MatchStr('delphi_read', NamesF) and (Length(NamesF) < Length(NamesA)), Dice([Length(NamesF), Length(NamesA)]));
  Check('W6 Ancho (sin Profile) sigue viendo el censo completo', MatchStr('delphi_edit', NamesA) and
    MatchStr('delphi_build', NamesA), IntToStr(Length(NamesA)));
end;

initialization
  Apunta('round23', 'round-23 battery', TRound23);

end.
