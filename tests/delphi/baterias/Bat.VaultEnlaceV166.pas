unit Bat.VaultEnlaceV166;

{ V166 (1.23.1): the vault walker (CollectNotes) does not cross links.

  vault_search / its "files" listing walked the vault with a recursive
  TDirectory.GetFiles/GetDirectories of its own, with no link check and no cycle
  cut: a junction inside the vault pointing OUTSIDE listed and read the .md behind
  it (outside the vault jail), and a junction to an ancestor looped until the path
  blew up. The vault is a separate jail, so WalkFiles (the workspace walker) does
  not apply; CollectNotes now skips reparse points (EsEnlace), like WalkFiles.

    M1 a junction inside the vault -> an outside folder with secreto.md:
       vault_search target=files does NOT list it (RED against 06f59ce: it did)
    M2 (control) a real nested note IS listed

  De tests\python\test_vault_enlace_v166.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TVaultEnlaceV166 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TVaultEnlaceV166.Mide;
begin
  var Vault := Base + '\vault';
  // FUERA del vault
  var Fuera := Base + '\fuera';
  var Work := Base + '\work';
  for var D in [Vault, Vault + '\sub', Fuera, Work] do
    CreaCarpeta(D);
  Escribe(Vault + '\MEMORY.md', Crlf('''
    # MEMORY

    - indice

    '''));
  Escribe(Vault + '\sub\anidada.md', Crlf('''
    # Anidada

    dentro del vault

    '''));
  Escribe(Fuera + '\secreto.md', Crlf('''
    # Secreto

    fuera del vault

    '''));
  // una union dentro del vault -> fuera
  Exige(Junction(Vault + '\lnk', Fuera), 'el junction');
  Arranca(['DELPHI_MCP_ROOTS=' + Work, 'DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=1'], 300);
  try
    var R := Llama('vault_search', ['target', 'files', 'pattern', '*.md']);
    Check('M1 vault_search target=files NO lista el .md de detras de una union a fuera del vault', not R.Contains('secreto'),
      Copy(R, 1, 300));
    Check('M2 control: una nota anidada REAL del vault si se lista', R.Contains('anidada.md'), Copy(R, 1, 300));
  finally
    Cierra(Srv);
    var Lnk := Vault + '\lnk';
    if TDirectory.Exists(Lnk) then
    begin
      // quita el ENLACE, no FUERA
      Borra(Lnk);
    end;
  end;
end;

initialization
  Apunta('vault_enlace_v166', 'V166 vault link walker battery', TVaultEnlaceV166);

end.
