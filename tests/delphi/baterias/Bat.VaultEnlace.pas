unit Bat.VaultEnlace;

{ El vault de un workspace dentro de su ReadOnlyRoot, alcanzado por un ENLACE: se juzga por la ruta REAL. Por HTTP, con su
  settings.ini. De tests\python\test_vault_enlace_1231.py.

  E1 (control) el secreto por su ruta: VAULT-002 / E2 por un enlace de la raiz / E3 por un enlace de la referencia
  E4 delphi_search en la referencia: no sale (y la misma palabra en una nota que no es del vault, si) }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Lsp.Texts;

procedure Bateria;
const
  FICHA = 'vault-enlace-1231-0123456789';
var
  Base, Jaula, Ref, Vault, R: string;
  Srv: TServidorHttp;
  Cli: THttp;

  procedure Negado(const ANombre, ARuta: string);
  begin
    R := Cli.Call('delphi_read', ['path', ARuta]);
    Check(ANombre, Rechazado(R) and Es(R, SR_VAULT_NOT_CODE) and not R.Contains('SECRETO'), R);
  end;

begin
  Base := Carpeta('d_vault_enlace');
  Jaula := Base + '\jail';
  Ref := Base + '\ref';
  Vault := Ref + '\vault';
  ForceDirectories(Jaula);
  for var N in ['AGENTS-VAULT.md', 'MEMORY.md'] do
    Escribe(Vault + '\' + N, '# x'#10);
  Escribe(Vault + '\secreto.md', 'SECRETO del vault'#10);
  Escribe(Ref + '\otra\visible.md', 'SECRETO a la vista'#10);
  Check('los enlaces se plantan', Junction(Jaula + '\lnk', Vault) and Junction(Ref + '\otra\lnk2', Vault));
  var Exe := CopiaExe(Base + '\srv', []);
  Escribe(Base + '\srv\settings.ini', Format('[Workspace.S]'#10'Token=%s'#10'Roots=%s'#10'ReadOnlyRoots=%s'#10'VaultPath=%s'#10,
    [FICHA, Jaula, Ref, Vault]), TEncoding.ANSI);
  var Puerto := PuertoLibre;
  Srv := TServidorHttp.Create(Exe, Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  Cli := nil;
  try
    Cli := THttp.Create(Puerto, FICHA, 'vault-enlace');
    Negado('E1 control: el secreto por su ruta, VAULT-002', Vault + '\secreto.md');
    Negado('E2 por un enlace de la raiz que apunta al vault: negado', Jaula + '\lnk\secreto.md');
    Negado('E3 por un enlace de la referencia que apunta al vault: negado', Ref + '\otra\lnk2\secreto.md');
    R := Cli.Call('delphi_search', ['root', Ref, 'query', 'SECRETO', 'pattern', '*.md']);
    var Rutas := string.Join('|', RutasDeAciertos(R));
    Check('E4 delphi_search en la referencia no encuentra el secreto por el enlace',
      ContainsText(Rutas, 'visible.md') and not R.Contains('SECRETO del vault') and not ContainsText(Rutas, 'secreto.md'), R);
  finally
    Cli.Free;
    Srv.Free;
  end;
  Borra(Base);
end;

initialization
  Apunta('vault_enlace_1231', 'el vault alcanzado por un enlace 1231 (V192)', Bateria);

end.
