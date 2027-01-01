unit Bat.Alias1294;

{ 1.29.4 (C2): un parametro obligatorio que puede llegar por un alias no se publica como obligatorio.

  El esquema de delphi_search y delphi_list ponia root en "required", y el servidor acepta path (y dir) en su lugar:
  el puente de Hermes, que valida las llamadas contra el esquema, rechazo 101, 42 de ellas con path (23-nov-2026).
  [ConAlias] lo saca de "required"; el servidor lo sigue exigiendo, ya con el alias aplicado.

    A1 la regla, para TODA la tabla de alias (Lsp.PuertaDeLaLlamada.ApplyArgAliases): el nombre real de un alias no
       esta en el "required" del esquema de su tool (ROJO contra la 1.29.3: root y query de delphi_search, root de
       delphi_list)
    A2 delphi_search con path y sin root: busca
    A3 delphi_list con path y sin root: lista
    A4 delphi_search sin root ni path: el servidor lo sigue exigiendo y nombra root (desde la 1.32 con SYS-046, que
       dice sus alias y por que no esta en "required": SYS-019 mandaba a reconectar; test_alias_tecleado_132)
    A5 control: los obligatorios sin alias siguen publicados (path de delphi_read y de delphi_edit)

  De tests\python\test_alias_1294.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TAlias1294 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TAlias1294.Mide;
begin
  // (tool, alias, real) de la tabla de ApplyArgAliases, leida del fuente: el juez de que alias hay. Un lector, el de
  // scripts/tools_md.py, que compone con el la lista de alias de docs/TOOLS.md (A11 de la auditoria externa de la 1.35)
  Escribe(Jaula + '\Uno.pas', Crlf('''
    unit Uno;

    interface

    const MARCA_ALIAS = 1;

    implementation

    end.

    '''));
  // la superficie ENTERA, con vault y con destinos: las tools que un servidor no anuncia se saltaban en silencio, y
  // vault_search y vault_read tienen alias (revisor de baterias de la 1.38)
  Arranca(SuperficieEntera(Base));
  var M := TJson.De(Srv.Entera('tools/list', Obj([])));
  var Esquemas := PorClave(M['result']['tools'].Lista, 'name', 'inputSchema');
  // la tabla de ApplyArgAliases, leida del fuente: 'tool|alias|real'. El final es el '));' de su ultima entrada
  var Puerta := FuenteEntero('Server/Lsp.PuertaDeLaLlamada.pas');
  Puerta := Puerta.Substring(Puerta.IndexOf('Aliases: array'));
  var Alias := Todas(Puerta.Substring(0, Puerta.IndexOf('));') + 2), '\(''(\w+)'',\s*''(\w+)'',\s*''(\w+)''');
  var Malos: TArray<string> := nil;
  var Faltan: TArray<string> := nil;
  for var Una in Alias do
  begin
    var P := Una.Split(['|']);
    if not Esquemas.Trae(P[0]) then
      Faltan := Faltan + [P[0]]
    else if MatchStr(P[2], Esquemas[P[0]]['required'].Textos) then
      Malos := Malos + [Format('%s.%s (alias %s)', [P[0], P[2], P[1]])];
  end;
  Check(Format('A1 ninguna tool publica como obligatorio un parametro que puede llegar por un alias (%d alias leidos)',
    [Length(Alias)]), (Length(Alias) >= 30) and (Malos = nil), Dice([Length(Alias), Junta(Malos)]));
  Check('A1 ...y esas tools estan todas en la lista (nada se salta)', Faltan = nil, Junta(Faltan));
  var R := Llama('delphi_search', ['path', Jaula, 'query', 'MARCA_ALIAS']);
  Check('A2 delphi_search con path y sin root: busca', not Fallo(R) and R.Contains('MARCA_ALIAS'), Copy(R, 1, 300));
  R := Llama('delphi_list', ['path', Jaula]);
  Check('A3 delphi_list con path y sin root: lista', not Fallo(R) and R.Contains('Uno.pas'), Copy(R, 1, 300));
  R := Llama('delphi_search', ['query', 'MARCA_ALIAS']);
  Check('A4 delphi_search sin root ni path: el servidor lo sigue exigiendo y nombra root',
    Es(R, SR_SYS_MISSING_ALIAS_PARAM_FMT) and R.Contains('root'), Copy(R, 1, 300));
  Check('A5 control: los obligatorios sin alias siguen publicados (path de delphi_read y delphi_edit)',
    Esquemas['delphi_read']['required'].Trae('path') and Esquemas['delphi_edit']['required'].Trae('path'),
    Dice([Esquemas['delphi_read']['required'].Txt, Esquemas['delphi_edit']['required'].Txt]));
end;

initialization
  Apunta('alias_1294', 'un obligatorio con alias no se publica como obligatorio 1.29.4 (C2)', TAlias1294);

end.
