# -*- coding: utf-8 -*-
"""Una referencia (ReadOnlyRoots) se lee y NUNCA se escribe, tampoco su .git: las CONSULTAS de delphi_git sobre ella
dejan su carpeta .git byte a byte como estaba.

Revisor adversarial del 3-dic-2026: git refresca el indice en segundo plano en una consulta (los bloqueos
"opcionales") y reescribe .git\\index; el servidor no le pasaba --no-optional-locks. Medido contra la 1.30.1 con una
ReadOnlyRoots de verdad: tras cambiar el mtime de un fichero seguido (mismo contenido), delphi_git status (o diff,
el primero que llega) reescribia el indice de la referencia. El arreglo son los interruptores del propio git
(--no-optional-locks para status; diff.autoRefreshIndex=false para el refresco silencioso de diff, que el primero
no cubre: medido con git 2.53), en EL compositor de la linea (GitLinea, Mcp.Tools.Git), solo donde el repo es una
referencia.

  G1  cada consulta - status, diff, diff staged, log, show, branch, tag, stash list, worktree list - CONTESTA (no es
      una negativa: una negativa tambien dejaria el .git intacto, por el motivo equivocado) y deja el .git de la
      referencia igual, fichero a fichero; antes de cada una se envejece el stat de un fichero seguido. ROJO contra
      la 1.30.1
  G2  (control) en un repo de la RAIZ, una orden que escribe sigue escribiendo: add + commit crean el commit (los
      interruptores - --no-optional-locks y diff.autoRefreshIndex=false - solo van donde el repo es una referencia)
  G3  (1.31, revisor del paisaje) un worktree ENLAZADO en la raiz cuya carpeta comun es la referencia: status y
      diff contestan y no reescriben su indice (<comun>\\worktrees\\wt\\index, dentro de la referencia). Los
      interruptores se deciden por las carpetas que git toca (FijadoDelRepo: su --git-dir y su arbol), no por la
      que nombra el agente. ROJO contra la 1.31.0 de antes del revisor
  G4  (K1 del 7-dic-2026) una sesion de SOLO LECTURA (--readonly) sobre un repo de la RAIZ: status, diff, diff staged
      y diff name-only CONTESTAN y dejan su .git byte a byte; antes de cada una se envejece el stat de un fichero
      seguido. Mcp.Tools.Git no preguntaba IsReadOnlyNow: status cambiaba el mtime y el sha del indice y name-only
      de un cambio de solo stat contestaba GIT-001 y lo reescribia. ROJO contra la 1.31.0
  G5  (control de K1) con la credencial de ESCRITURA, name-only de un cambio de solo stat en un repo de la raiz
      sigue dando GIT-001: el refresco del indice es del agente y los interruptores no van ahi

Uso:  python tests/python/test_git_referencia_intacta.py [ruta-a-DelphiLspMcp.exe]
"""
import hashlib
import os
import subprocess
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('git_referencia_intacta')
RAIZ = os.path.join(BASE, 'raiz')
PROPIO = os.path.join(RAIZ, 'propio')
REF = os.path.join(BASE, 'referencia')


def git(cwd, *a):
    # el git de la maquina: el andamio, no lo que se mide
    r = subprocess.run(['git', '-c', 'user.name=t', '-c', 'user.email=t@example.com'] + list(a), cwd=cwd,
                       capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).strip()


def repo(d):
    os.makedirs(d)
    open(os.path.join(d, 'U.pas'), 'w').write('unit U;\ninterface\nimplementation\nend.\n')
    git(d, 'init', '-q', '-b', 'main')
    git(d, 'add', '.')
    git(d, 'commit', '-qm', 'base')
    open(os.path.join(d, 'V.pas'), 'w').write('unit V;\ninterface\nimplementation\nend.\n')
    git(d, 'add', '.')
    git(d, 'commit', '-qm', 'segundo')
    git(d, 'branch', 'otra')
    git(d, 'tag', 'v1')


def foto(d):
    """Cada fichero de la carpeta .git con su sha256: lo que hay, y como esta."""
    g = os.path.join(d, '.git')
    r = {}
    for a, _, fs in os.walk(g):
        for f in fs:
            p = os.path.join(a, f)
            r[os.path.relpath(p, g)] = hashlib.sha256(open(p, 'rb').read()).hexdigest()
    return r


def envejece(d):
    # el mismo contenido, otro mtime: el stat que guarda el indice deja de casar y git quiere refrescarlo
    t = time.time() + 30
    os.utime(os.path.join(d, 'U.pas'), (t, t))


os.makedirs(RAIZ)
repo(REF)
repo(PROPIO)
# la identidad del repo propio (la del andamio va por -c): el commit de G2 la necesita
git(PROPIO, 'config', 'user.name', 't')
git(PROPIO, 'config', 'user.email', 't@example.com')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
S = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ, 'DELPHI_MCP_READONLY_ROOTS': REF}), nombre='git-ref', t=120)
try:
    CONSULTAS = [
        ('status', {'command': 'status'}),
        ('diff', {'command': 'diff'}),
        ('diff staged', {'command': 'diff', 'staged': True}),
        ('log', {'command': 'log'}),
        ('show', {'command': 'show', 'ref': 'HEAD'}),
        ('branch', {'command': 'branch'}),
        ('tag', {'command': 'tag'}),
        ('stash list', {'command': 'stash', 'action': 'list'}),
        ('worktree list', {'command': 'worktree', 'action': 'list'}),
    ]
    cambiadas, negadas = {}, {}
    for etiqueta, args in CONSULTAS:
        envejece(REF)
        antes = foto(REF)
        t = S.call('delphi_git', dict(args, repo=REF))
        despues = foto(REF)
        if mc.fallo(t):
            negadas[etiqueta] = t[:160]
        distintos = sorted(k for k in set(antes) | set(despues) if antes.get(k) != despues.get(k))
        if distintos:
            cambiadas[etiqueta] = distintos
    check('G1 cada consulta de delphi_git en una referencia CONTESTA (no es una negativa)', not negadas, negadas)
    check('G1 ...y deja su .git byte a byte como estaba (status, diff, diff staged, log, show, branch, tag, '
          'stash list, worktree list). ROJO contra la 1.30.1', not cambiadas, cambiadas)

    # ---- G2 (control): en un repo de la raiz, lo que escribe sigue escribiendo
    open(os.path.join(PROPIO, 'W.pas'), 'w').write('unit W;\ninterface\nimplementation\nend.\n')
    t = S.call('delphi_git', {'repo': PROPIO, 'command': 'add', 'paths': ['W.pas']})
    t2 = S.call('delphi_git', {'repo': PROPIO, 'command': 'commit', 'message': 'tercero'})
    _, log = git(PROPIO, 'log', '--oneline')
    check('G2 (control) en un repo de la raiz add + commit siguen escribiendo: el commit esta',
          not mc.fallo(t) and not mc.fallo(t2) and 'tercero' in log, '%s | %s | %s' % (t[:120], t2[:120], log))

    # ---- G3: un worktree ENLAZADO en la raiz cuya carpeta comun es la referencia: su indice vive en
    # <comun>\worktrees\wt, DENTRO de la referencia (revisor del paisaje de la 1.31: se preguntaba solo por -C)
    WT = os.path.join(RAIZ, 'wt')
    c, o = git(REF, 'worktree', 'add', '-q', WT, 'otra')
    check('preparacion G3: un worktree de la referencia en la raiz', c == 0 and os.path.isfile(os.path.join(WT, '.git')),
          o)
    cambiadas, negadas = {}, {}
    for etiqueta, args in (('status', {'command': 'status'}), ('diff', {'command': 'diff'})):
        envejece(WT)
        antes = foto(REF)
        t = S.call('delphi_git', dict(args, repo=WT))
        despues = foto(REF)
        if mc.fallo(t):
            negadas[etiqueta] = t[:160]
        distintos = sorted(k for k in set(antes) | set(despues) if antes.get(k) != despues.get(k))
        if distintos:
            cambiadas[etiqueta] = distintos
    check('G3 status y diff de un worktree de la raiz cuya comun es una referencia CONTESTAN', not negadas, negadas)
    check('G3 ...y no reescriben su indice en la referencia (worktrees\\wt\\index). ROJO contra la 1.31.0 de antes '
          'del revisor', not cambiadas, cambiadas)

    # ---- G5 (control de K1): con la credencial de ESCRITURA el refresco del indice sigue siendo del agente: un
    # cambio de solo stat no sale en name-only (git refresca el indice y no ve diferencias: GIT-001)
    envejece(PROPIO)
    t = S.call('delphi_git', {'repo': PROPIO, 'command': 'diff', 'format': 'name-only'})
    check('G5 (control) en escritura, name-only de un cambio de solo stat en un repo de la raiz sigue dando GIT-001',
          mc.es(t, 'SN_GIT_DIFF_CLEAN'), t[:200])

    # ---- G4 (K1 del 7-dic-2026): una sesion de SOLO LECTURA tampoco escribe en el .git de un repo de la RAIZ.
    # Mcp.Tools.Git no preguntaba IsReadOnlyNow (InterruptoresDeReferencia solo miraba ReadOnlyRootOf): status
    # cambiaba el mtime y el sha del indice, y diff name-only de un cambio de solo stat contestaba GIT-001 y lo
    # reescribia (medido contra la 1.31.0)
    RO = os.path.join(RAIZ, 'ro')
    repo(RO)
    SRO = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ}), nombre='git-ref-ro', args=('--readonly',), t=120)
    try:
        cambiadas, negadas = {}, {}
        for etiqueta, args in (('status', {'command': 'status'}), ('diff', {'command': 'diff'}),
                               ('diff staged', {'command': 'diff', 'staged': True}),
                               ('diff name-only', {'command': 'diff', 'format': 'name-only'})):
            envejece(RO)
            antes = foto(RO)
            t = SRO.call('delphi_git', dict(args, repo=RO))
            despues = foto(RO)
            if mc.fallo(t):
                negadas[etiqueta] = t[:160]
            distintos = sorted(k for k in set(antes) | set(despues) if antes.get(k) != despues.get(k))
            if distintos:
                cambiadas[etiqueta] = distintos
        check('G4 en una sesion de solo lectura status, diff, diff staged y name-only de un repo de la raiz CONTESTAN '
              '(no es una negativa)', not negadas, negadas)
        check('G4 ...y dejan su .git byte a byte como estaba. ROJO contra la 1.31.0', not cambiadas, cambiadas)
    finally:
        SRO.cierra()
finally:
    S.cierra()
    mc.borra(BASE)

mc.fin('git: una referencia sale intacta')
