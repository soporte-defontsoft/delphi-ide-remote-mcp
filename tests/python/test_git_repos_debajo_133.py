"""E2E battery for 1.33 - GIT-082 names the repositories BELOW the folder before suggesting init.

Measured in the description bench (9-dic-2026, qwen4-35b-a3b-nvfp4, 2 of 3 attempts): asked to commit in
<root>\\Facturas, the model ran status on <root>, got GIT-082 "command=init makes one there" and initialised a
NEW repository above the one it was looking for. Now GIT-082 lists the folders right below that ARE
repositories (Mcp.Tools.Git.ReposDebajo: TieneGit, readable, without crossing a link) and says to pass one as
repo; init/clone only when there is none.

  G1 status on a folder with two repos below: GIT-082 NOT_FOUND, both named (as srvX:, never the real drive),
     repo= the first, and "init would make a NEW repository here"
  G2 ...and nothing was created: the parent still has no .git
  G3 control: a folder with no repo below says init/clone, as before (what already worked)
  G4 a junction to a repo is not listed: it is not crossed

Usage:  python tests/python/test_git_repos_debajo_133.py [path-to-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('git_repos_debajo_133')
EXE = mc.copia_exe(BASE)
RAIZ = os.path.join(BASE, 'raiz')
PADRE = os.path.join(RAIZ, 'padre')
VACIA = os.path.join(RAIZ, 'vacia')
OTRO = os.path.join(RAIZ, 'otro')  # un repo al que solo se llega por un junction dentro de PADRE
for d in (os.path.join(PADRE, 'Ventas'), os.path.join(PADRE, 'Almacen'), os.path.join(PADRE, 'docs'), VACIA, OTRO):
    os.makedirs(d)

# los fragmentos SF_ no llevan etiqueta: se reconocen por su texto del catalogo (como E168 de test_resultados)
DEBAJO = mc.trozo_de_formato('SF_GIT_REPOS_DEBAJO_FMT', 0).strip()
INIT = mc.catalogo()['SF_GIT_NO_ES_REPO_INIT'].strip()

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ}), nombre='git-repos-debajo', t=120)
try:
    for repo in (os.path.join(PADRE, 'Ventas'), os.path.join(PADRE, 'Almacen'), OTRO):
        r = srv.call('delphi_git', {'command': 'init', 'repo': repo})
        check('preparacion: git init de %s' % os.path.basename(repo), not mc.fallo(r), r[:200])
    check('preparacion: un junction a un repo dentro de la carpeta padre',
          mc.junction(os.path.join(PADRE, 'enlace'), OTRO), '')

    r = srv.call('delphi_git', {'command': 'status', 'repo': PADRE})
    real = PADRE[:2]  # la letra de verdad: no puede salir
    check('G1 status en una carpeta con dos repos debajo: GIT-082 los nombra y sugiere repo= el primero',
          mc.abre(r, 'SR_GIT_NO_ES_REPO_FMT') and mc.resultado(r) == 'NOT_FOUND' and
          DEBAJO in r and 'Almacen' in r and 'Ventas' in r and
          'repo=' in r and r.index('Almacen') < r.index('Ventas') and 'NEW repository here' in r and
          INIT not in r, r[:500])
    check('G1 ...con las rutas como las ve el agente (srvX:), nunca la letra real',
          'srv%s:' % real[0].lower() in r and not mc.fuga_de_letra(r), r[:500])
    check('G2 ...y nada se creo: la carpeta padre sigue sin .git',
          not os.path.exists(os.path.join(PADRE, '.git')), os.listdir(PADRE))
    check('G4 el junction a un repo no se nombra (no se cruza)', 'enlace' not in r, r[:500])

    r = srv.call('delphi_git', {'command': 'status', 'repo': VACIA})
    check('G3 control: una carpeta sin repos debajo dice init/clone, como antes',
          mc.abre(r, 'SR_GIT_NO_ES_REPO_FMT') and INIT in r and
          'not a git repository' in r and DEBAJO not in r, r[:400])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('GIT-082 names the repositories below before init 1.33')
