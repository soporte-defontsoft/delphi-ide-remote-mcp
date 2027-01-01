unit Bat.HelpVisibles120;

{ delphi_help command=tool y lo que tools/list NO anuncia (1.20, Hermes en la VM, validacion
  previa del 16-oct): las negativas HELP-007 (sin name) y HELP-002 (un nombre que no existe)
  listaban el REGISTRO entero como "the ones there are", y en un workspace sin vault ofrecian
  vault_append/vault_patch/... que tools/list no le anuncia - una invitacion a llamar una tool
  que no esta. Ahora listan lo que tools/list anuncia a esa sesion (el mismo filtro,
  ToolHiddenFromList). Se reproduce con un vault de SOLO LECTURA: las de escritura del vault
  estan registradas y tools/list las calla.

    V0 control: tools/list trae vault_read y no vault_append
    V1 HELP-007 (command=tool sin name): vault_read si, vault_append no (ROJO en 3cc31fc)
    V2 HELP-002 (un nombre sin parecido): lo mismo (ROJO en 3cc31fc)

  De tests\python\test_help_visibles_120.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  THelpVisibles120 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure THelpVisibles120.Mide;
begin
  var Vault := Base + '\vault';
  for var D in [Jaula, Vault] do
    CreaCarpeta(D);
  EscribeDos(Vault + '\AGENTS-VAULT.md', '# reglas'#10);
  Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=1'], 120);
  var LaLista := TJson.De(Srv.Entera('tools/list'));
  var LosNombres := LaLista['result'].TextosDe(['tools', 'name']);
  Check('V0 control: tools/list trae vault_read y no vault_append', MatchStr('vault_read', LosNombres) and
    not MatchStr('vault_append', LosNombres), Junta(LosNombres));
  var R := Llama('delphi_help', ['command', 'tool']);
  Check('V1 HELP-007 lista lo que tools/list anuncia: vault_read si, vault_append no', Es(R, SR_HELP_NEED_NAME) and
    R.Contains('vault_read') and not R.Contains('vault_append'), Copy(R, 1, 600));
  R := Llama('delphi_help', ['command', 'tool', 'name', 'zzqqxx120']);
  Check('V2 HELP-002 lista lo que tools/list anuncia: vault_read si, vault_append no', Es(R, SR_HELP_NO_TOOL_ALL_FMT) and
    R.Contains('vault_read') and not R.Contains('vault_append'), Copy(R, 1, 600));
end;

initialization
  Apunta('help_visibles_120', 'help nombra solo las tools que tools/list anuncia 120', THelpVisibles120);

end.
