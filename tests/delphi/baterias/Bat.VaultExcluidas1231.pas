unit Bat.VaultExcluidas1231;

{ Lo que el vault no sirve, por trozos de la ruta (V127 de la 1.23.1).

  VaultExcluded escondia ".bak" como SUBCADENA en cualquier sitio y backups\ a cualquier
  profundidad, cuando las copias del servidor solo viven en <vault>\backups (VaultBackup, por
  BACKUP_SUB) y una copia .bak lleva ".bak" como trozo del nombre (progress.md.bak-20260605 en el
  vault de David; notas.bak.md en test_vault). Una nota legitima quedaba oculta a read y a search.

    E1 x.bakery.md se lee (ROJA contra b2b7024: VAULT-012)
    E2 projects/nas/backups/estrategia.md se lee (ROJA: VAULT-012)
    E3 vault_search de los nombres los lista a los dos (ROJA)
    E4 (guarda) backups/ de la RAIZ sigue excluido: VAULT-012, y search no lo lista
    E5 (guarda) una copia .bak sigue excluida: notas.bak.md, viejo.bak/nota.md, a.bak1.md
    E6 (guarda) los metadatos, a cualquier profundidad: .git, .obsidian (raiz) y .claude, .trash
       dentro de una carpeta
    E7 (V170) backups/ de la raiz con un '.' delante (./backups/..., .//backups/...) sigue
       excluido: se juzgaba el texto, y el trozo 0 era '.' (ROJA contra 9f528c8: VAULT-039)

  De tests\python\test_vault_excluidas_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TVaultExcluidas1231 = class(TPrueba)
  strict private
    Vault: string;
    procedure W(const Rel: string; const ElTexto: string);
    function LeeUno(const Rel: string): string;
    function Excluida(const R: string): Boolean;
    function LosNombres(const Q: string): string;
  public
    procedure Mide; override;
  end;

procedure TVaultExcluidas1231.W(const Rel: string; const ElTexto: string);
begin
  var P := Vault + '\' + Rel.Replace('/', '\');
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, AUtf8(ElTexto));
end;

function TVaultExcluidas1231.LeeUno(const Rel: string): string;
begin
  Result := Llama('vault_read', ['path', Rel]);
end;

function TVaultExcluidas1231.Excluida(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_VAULT_ESTA_CARPETA_EXCLUIDA_BACKUPS_FMT);
end;

function TVaultExcluidas1231.LosNombres(const Q: string): string;
begin
  // target=files busca con mascara, no con subcadena
  Result := Llama('vault_search', ['pattern', Format('*%s*', [Q]), 'target', 'files']);
end;

procedure TVaultExcluidas1231.Mide;
begin
  Vault := Base + '\vault';
  var Work := Base + '\work';
  CreaCarpeta(Work);
  W('AGENTS-VAULT.md', '# Reglas'#10);
  W('MEMORY.md', '# MEMORY'#10);
  W('x.bakery.md', '''
    # Panaderia

    marcaE1

    ''');
  W('projects/nas/backups/estrategia.md', '''
    # Estrategia de copias

    marcaE2

    ''');
  W('backups/mcp/vieja/secreto.md', '''
    # Copia del servidor

    marcaE4

    ''');
  W('notas.bak.md', '''
    # Copia rancia

    marcaE5

    ''');
  W('viejo.bak/nota.md', '''
    # Carpeta copia

    marcaE5

    ''');
  W('a.bak1.md', '''
    # Copia numerada

    marcaE5

    ''');
  W('.git/x.md', '''
    # git

    marcaE6

    ''');
  W('.obsidian/x.md', '''
    # obsidian

    marcaE6

    ''');
  W('projects/p/.claude/x.md', '''
    # claude

    marcaE6

    ''');
  W('projects/p/.trash/x.md', '''
    # trash

    marcaE6

    ''');
  Arranca(['DELPHI_MCP_ROOTS=' + Work, 'DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=1'], 120);
  var R := LeeUno('x.bakery.md');
  Check('E1 x.bakery.md se lee: no es una copia .bak', R.Contains('marcaE1') and not Fallo(R), Copy(R, 1, 200));
  R := LeeUno('projects/nas/backups/estrategia.md');
  Check('E2 una carpeta backups que no es la de la raiz se lee', R.Contains('marcaE2') and not Fallo(R), Copy(R, 1, 200));
  R := LosNombres('bakery') + LosNombres('estrategia');
  Check('E3 vault_search de los nombres lista a los dos', R.Contains('x.bakery.md') and R.Contains('estrategia.md'),
    Copy(R, 1, 600));
  var Contenido := Llama('vault_search', ['pattern', 'marcaE', 'target', 'content']);
  Check('E3 ...y el de contenido tambien', Contenido.Contains('marcaE1') and Contenido.Contains('marcaE2'),
    Copy(Contenido, 1, 600));
  Check('E4 backups/ de la raiz sigue excluido', Excluida(LeeUno('backups/mcp/vieja/secreto.md')));
  R := LosNombres('secreto');
  Check('E4 ...y search no lo lista', Abre(R, SN_VAULT_SIN_RESULTADOS_RECUERDA_INDICE_FMT) and
    not R.Contains('secreto.md') and not Contenido.Contains('marcaE4'), Dice([Copy(R, 1, 300), Copy(Contenido, 1, 300)]));
  for var Rel in ['notas.bak.md', 'viejo.bak/nota.md', 'a.bak1.md'] do
    Check(Format('E5 una copia .bak sigue excluida: %s', [Rel]), Excluida(LeeUno(Rel)));
  R := LosNombres('notas') + LosNombres('bak1');
  Check('E5 ...y search no las lista', (Veces(Etiqueta(SN_VAULT_SIN_RESULTADOS_RECUERDA_INDICE_FMT), R) = 2) and
    not Contenido.Contains('marcaE5') and not R.Contains('notas.bak.md') and not R.Contains('a.bak1.md'),
    Dice([Copy(R, 1, 300), Copy(Contenido, 1, 400)]));
  for var Rel in ['.git/x.md', '.obsidian/x.md', 'projects/p/.claude/x.md', 'projects/p/.trash/x.md'] do
    Check(Format('E6 los metadatos, a cualquier profundidad: %s', [Rel]), Excluida(LeeUno(Rel)));
  Check('E6 ...y search no los lista', not Contenido.Contains('marcaE6'), Copy(Contenido, 1, 400));
  for var Rel in ['./backups/mcp/vieja/secreto.md', './/backups/mcp/vieja/secreto.md'] do
  begin
    R := LeeUno(Rel);
    Check(Format('E7 backups/ de la raiz con un . delante sigue excluido: %s', [Rel]), Excluida(R) and
      not R.Contains('marcaE4'), Copy(R, 1, 200));
  end;
end;

initialization
  Apunta('vault_excluidas_1231', 'vault: lo excluido por trozos de la ruta 1.23.1 (V127)', TVaultExcluidas1231);

end.
