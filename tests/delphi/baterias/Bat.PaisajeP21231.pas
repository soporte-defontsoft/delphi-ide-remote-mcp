unit Bat.PaisajeP21231;

{ Revisor del paisaje del 29-oct, lote 2 (V199, V200, V202, V209, V210, V212 de la 1.23.1).

    Y1 delphi_messages read con un mensaje que no se deja leer (bloqueado) entre dos: los otros dos se
       entregan y se borran, el bloqueado se dice (MSGS-007) y se queda (V200; ROJA contra d1dbe99: la
       respuesta era un error y el primero ya estaba borrado sin entregar)
    Y2 insert=rutina-global visible=true en una unit con "Implementation" (mayuscula): la declaracion
       entra en el interface y el cuerpo se queda (V202; ROJA: la segunda escritura caia y se deshacia)
    Y3 lo mismo con "implementation // nota" (V202; ROJA)
    Y4 delphi_projects con un .dproj en __history: la nota PROJ-004 dice tambien del vault (V209; ROJA);
       desde la 1.30.0, sin vault en el workspace no manda a las tools vault_*, que no tiene (Hermes,
       completo de la 1.30.0), y con vault si (Y4b, otro servidor). Y4c (1.41): no entra en las carpetas que esconde, y
       dice cuantas son (ROJA contra la 1.40.0: entraba, y en un NAS eran 100 s)
    Y5 delphi_references: la definicion trae character0, el de su declaracion (V210; ROJA)
    Y6 delphi_diagnostics, delphi_symbols, delphi_references y delphi_rename_symbol aceptan un .inc y un
       .dpk como fuente (lo que ahora dicen sus "path": el juez es SOURCE_EXTS; V212; control)
    Y7 con el token de SOLO LECTURA, delphi_help command=tool name=delphi_edit dice que no es para esta
       sesion (HELP-010) en vez de describirla; delphi_read si se describe (V199; ROJA)

  De tests\python\test_paisaje_p2_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPaisajeP21231 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TPaisajeP21231.SitioDelExe: string;
begin
  Result := '';
end;

{ Lo que contesta cada una de las cuatro cuando acepta el fichero: el lint de un .inc se niega por lo que es, no por no ser fuente; y en su primera letra no
  hay ningun simbolo que buscar. }
function LoTrabaja(ACual: Integer; const AResp: string): Boolean;
begin
  case ACual of
    0: Result := Es(AResp, SR_LSP_LINT_INCLUDE_FMT) or Es(AResp, SR_LSP_LINT_SIN_AJUSTES_FMT) or AResp.Contains('"diagnostics"');
    1: Result := AResp.StartsWith('[]') or AResp.StartsWith('[{');
  else
    Result := Es(AResp, SR_REFS_NO_DEFINITION_FMT) or Es(AResp, SR_LSP_NO_IDENTIFIER);
  end;
end;

procedure TPaisajeP21231.Mide;
begin
  var MSG := Buzon(Base + '\messages');
  var BUZ := MSG + '\p2-battery';
  CreaCarpeta(BUZ);
  var Filas1: TArray<TArray<string>> := [
    ['1-a.md', 'contenido A'],
    ['2-b.md', 'contenido B'],
    ['3-c.md', 'contenido C']];
  for var Fila in Filas1 do
  begin
    var N := Fila[0];
    var T := Fila[1];
    Escribe(BUZ + '\' + N, Crlf(Format('# %s'#10#10'%s'#10, [N, T])));
  end;
  Arranca([], 300, '', '', 'p2-battery');
  // Y1: el 2 abierto sin compartir (GENERIC_READ, share 0): nadie mas lo lee
  var H := Cogido(BUZ + '\2-b.md');
  var R: string;
  try
    R := Llama('delphi_messages', ['command', 'read']);
  finally
    H.Free;
  end;
  Check('Y1 read con uno bloqueado: entrega A y C, dice el B (MSGS-007) y lo deja', R.Contains('contenido A') and
    R.Contains('contenido C') and Es(R, SN_MESSAGES_ILEGIBLE_FMT) and not Existe(BUZ + '\1-a.md') and Existe(BUZ + '\2-b.md'),
    Dice([Copy(R, 1, 400), Junta(Nombres(BUZ))]));
  var Filas2: TArray<TArray<string>> := [
    ['Y2', 'Implementation'],
    ['Y3', 'implementation // nota']];
  for var Fila in Filas2 do
  begin
    var Etiqueta_ := Fila[0];
    var Linea := Fila[1];
    var Pas := Jaula + '\' + Format('U%s.pas', [Etiqueta_]);
    Escribe(Pas, Format('unit U%s;'#13#10#13#10'interface'#13#10#13#10'%s'#13#10#13#10'end.'#13#10, [Etiqueta_, Linea]), Ansi);
    R := Llama('delphi_edit', ['path', Pas, 'insert', 'rutina-global', 'visible', True, 'code',
      'procedure Nueva;'#10'begin'#10'end;']);
    var X := TextoUtf8(Pas);
    Check(Format('%s insert visible con "%s": la declaracion en el interface y el cuerpo', [Etiqueta_, Linea]),
      (Veces('procedure Nueva;', X) = 2) and (X.IndexOf('procedure Nueva;') < X.IndexOf(Linea)), Dice([Copy(R, 1, 300), X]));
  end;
  var Hist := Jaula + '\pr\__history';
  CreaCarpeta(Hist);
  EscribeDos(Hist + '\Viejo.dproj', '<Project/>'#10);
  R := Llama('delphi_projects', ['root', Jaula + '\pr']);
  Check('Y4 projects: PROJ-004 nombra tambien el vault, y sin vault en el workspace no manda a vault_*',
    Es(R, SN_PROJECTS_HIDDEN_FMT) and R.Contains('vault') and not R.Contains('vault_*'), Copy(R, 1, 400));
  // Y4c: en las carpetas que esconde no entra. Dos, con tres proyectos dentro
  EscribeDos(Hist + '\MasViejo.dproj', '<Project/>'#10);
  CreaCarpeta(Jaula + '\pr\Win64\Release');
  EscribeDos(Jaula + '\pr\Win64\Release\Copia.dproj', '<Project/>'#10);
  EscribeDos(Jaula + '\pr\Vivo.dproj', '<Project/>'#10);
  R := Llama('delphi_projects', ['root', Jaula + '\pr', 'name', 'NoHay']);
  var Jp := TJson.Cargado(R);
  Check('Y4c projects cuenta las carpetas en las que no entra (2), no los .dproj de dentro (3); y con un nombre que ' +
      'no casa dice cuantos hay (1)', (Jp['hidden'].Num = 2) and (Jp['total'].Num = 0) and
    (Jp['note'].Txt = MsgFmt(SN_PROJECTS_NO_MATCH_FMT, ['NoHay', 1])), Copy(R, 1, 500));
  // Y4b: con vault, si dice como leerlo
  var Vault := Base + '\vault';
  CreaCarpeta(Vault);
  EscribeDos(Vault + '\MEMORY.md', '# MEMORY'#10);
  var SrvV: TCliente := Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault]);
  var Rv := SrvV.Call('delphi_projects', ['root', Jaula + '\pr']);
  Check('Y4b projects con vault: PROJ-004 manda a las tools vault_*', Es(Rv, SN_PROJECTS_HIDDEN_FMT) and
    Rv.Contains('vault_* tools'), Copy(Rv, 1, 400));
  // dentro de un proyecto: el motor no resuelve una unidad suelta
  var Prj := Jaula + '\prj';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pr', 'dir', Prj]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'URef', 'project', Prj + '\Pr.dpr', 'content',
    'unit URef;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  Tope = ' +
        '3;'#13#10#13#10'implementation'#13#10#13#10'procedure Usa;'#13#10'var'#13#10'  N: ' +
        'Integer;'#13#10'begin'#13#10'  N := Tope;'#13#10'end;'#13#10#13#10'end.'#13#10]);
  var Ref := Prj + '\URef.pas';
  Llama('delphi_hover', ['path', Ref, 'line', 13, 'character', 8], 300);
  var J := TJson.De(Llama('delphi_references', ['path', Ref, 'line', 13, 'character', 8], 300));
  var D := J['definition'];
  Check('Y5 references: la definicion trae character0 (Tope en la columna 2 de la linea 5)', (D['line0'].Num = 5) and
    (D['character0'].Num = 2), D.Txt);
  var Inc := Jaula + '\Def.inc';
  Escribe(Inc, '{$DEFINE X}'#13#10);
  var Dpk := Jaula + '\Pk.dpk';
  Escribe(Dpk, 'package Pk;'#13#10#13#10'requires'#13#10'  rtl;'#13#10#13#10'end.'#13#10);
  // el control: un .txt SI lo niega cada una, por el mismo juez; sin el, "no LSP-017" pasaba con cualquier otra respuesta, y
  // con ninguna (revisor de baterias de la 1.27)
  var Txt := Jaula + '\Nota.txt';
  Escribe(Txt, 'nada'#13#10);
  for var F in [Inc, Dpk, Txt] do
  begin
    var Nombre := ExtractFileName(F);
    var LosTool3: TArray<string> := ['delphi_diagnostics', 'delphi_symbols', 'delphi_references', 'delphi_rename_symbol'];
    var LosArgs3: TArray<TJson> := [Dic(['path', F]), Dic(['path', F]), Dic(['path', F, 'line', 0, 'character', 1]),
      Dic(['path', F, 'line', 0, 'character', 1, 'newname', 'Otro'])];
    for var N3 := 0 to 3 do
    begin
      var Tool := LosTool3[N3];
      var Args := LosArgs3[N3];
      R := Llama(Tool, Con(Args, []), 300);
      if F = Txt then
        Check(Format('Y6 control: %s niega %s (LSP-017)', [Tool, Nombre]), Es(R, SR_LSP_NOT_SOURCE_FMT), Copy(R, 1, 200))
      else
        Check(Format('Y6 %s acepta %s como fuente (no LSP-NOT_SOURCE)', [Tool, Nombre]), not SinRespuesta(R) and
          not Es(R, SR_LSP_NOT_SOURCE_FMT) and LoTrabaja(N3, R), Copy(R, 1, 200));
    end;
  end;
  // Y7, por HTTP: la credencial de solo lectura
  var Srv2 := Base + '\srv2';
  var Exe2 := CopiaExe(Srv2, []);
  var Puerto := PuertoLibre;
  var RW := 'p2-rw-0123456789abcdef';
  var RO := 'p2-ro-0123456789abcdef';
  EscribeDos(Srv2 + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.P2]'#10'Token=%s'#10'ReadOnlyToken=%s'#10'Roots=%s'#10, [Puerto, RW, RO, Jaula]));
  ArrancaHttp(Puerto, nil, Exe2, True);
  var Cli: TCliente := Cliente(Puerto, RO, 120, 'lector');
  R := Cli.Call('delphi_help', ['command', 'tool', 'name', 'delphi_edit']);
  Check('Y7 solo lectura: help de delphi_edit dice que no es para esta sesion (HELP-010), sin describirla',
    Es(R, SR_HELP_TOOL_NO_DISPONIBLE_FMT) and not R.Contains('"parameters"'), Copy(R, 1, 300));
  R := Cli.Call('delphi_help', ['command', 'tool', 'name', 'delphi_read']);
  Check('Y7 control: delphi_read se describe entera', R.Contains('"parameters"'), Copy(R, 1, 200));
end;

initialization
  Apunta('paisaje_p2_1231', 'revisor del paisaje, lote 2 1231 (V199, V200, V202, V209, V210, V212)', TPaisajeP21231);

end.
