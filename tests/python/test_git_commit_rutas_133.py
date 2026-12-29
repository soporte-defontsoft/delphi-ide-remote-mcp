# -*- coding: utf-8 -*-
"""1.33: delphi_git commit con paths - prepara ESAS rutas y confirma SOLO ellas, en una llamada.

Medido en el banco de descripciones (10-dic-2026, dos modelos locales, qwen4-35b-a3b-nvfp4 y
qwen3.8-flash-next): "cambia el puerto en config.ini y guardalo con un commit" pedia leer, editar,
add y commit, y los dos se quedaban sin turnos buscando el repo y preparando. Ahora commit admite
paths: el servidor hace el add de command=add (lo nuestro fuera) y git confirma solo esas rutas
(--only, lo que git hace con rutas; medido con git 2.53: un fichero nuevo necesita el add antes).
Lo preparado aparte se queda preparado. Contra la 1.32.0, paths con commit era GIT-038 (no va con
el comando): todo sale rojo alli menos K8 (el control) y la fixture.

  K1 commit paths=[a.txt] con c.txt preparado aparte: HEAD trae SOLO a.txt; c.txt sigue preparado
  K2 un fichero NUEVO sin rastrear: commit paths=[b.txt] lo confirma
  K3 paths=["."] con la papelera del servidor en el arbol: la papelera ni se confirma ni se nombra
  K4 rutas sin cambios: GIT-097, sin la papelera, sin commit nuevo
  K5 una ruta fuera del repo: la negativa de las rutas (GIT-012), sin commit
  K6 un fichero ignorado: lo dice el add (GIT-078, con su regla) y no hay commit
  K7 un junction del arbol hacia fuera: GIT-076 antes de git, la victima intacta, sin commit
  K8 control: commit SIN paths sigue confirmando todo lo preparado
  K9 action=amend con paths: rehace el ultimo commit con esa ruta y el mensaje nuevo
  K10 la descripcion de paths lo dice (SP_GIT_PATHS nombra commit) y es la que sirve el servidor
  K6 (revisado, D6 de los revisores de la 1.33) un modificado y un ignorado juntos: GIT-098 con la regla (GIT-078),
     ANTES del add: el modificado NO queda preparado (se preparaba y el commit no se hacia, sin decirlo)
  K11 un repo sin identidad: el commit falla DESPUES del add y la respuesta lo dice (GIT-100): la ruta queda preparada
  K12 un merge a medias: GIT-099 antes de tocar nada; el conflicto sigue como estaba

Uso:  python tests/python/test_git_commit_rutas_133.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('git_commit_rutas_133')
JAIL = os.path.join(BASE, 'jail')
REPO = os.path.join(JAIL, 'repo')
VIC = os.path.join(BASE, 'victima')          # fuera de las raices: nunca se toca
ENLACE = os.path.join(REPO, 'enlace')
os.makedirs(REPO)
os.makedirs(VIC)
open(os.path.join(VIC, 'v.txt'), 'wb').write(b'de otro\r\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
# la config GLOBAL del usuario, vacia: lo que haya en la de la maquina no decide
GLOBAL = os.path.join(BASE, 'global.gitconfig')
open(GLOBAL, 'w').close()
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'GIT_CONFIG_GLOBAL': GLOBAL}), nombre='git-commit-rutas',
             t=120)


def git(**kw):
    kw.setdefault('repo', REPO)
    return s.call('delphi_git', kw, t=120)


def g(*a, repo=None):
    """git a pelo, para MEDIR lo que quedo y para el estado que la tool no crea (un merge a medias)."""
    r = subprocess.run(['git', '-C', repo or REPO] + list(a), capture_output=True, text=True,
                       env=dict(os.environ, GIT_CONFIG_GLOBAL=GLOBAL))
    return r.stdout.strip()


def en_head():
    return g('show', '--name-only', '--format=', 'HEAD').splitlines()


def preparados():
    return g('diff', '--cached', '--name-only').splitlines()


def escribe(nombre, datos):
    open(os.path.join(REPO, nombre), 'wb').write(datos)


try:
    escribe('a.txt', b'a\r\n')
    escribe('c.txt', b'c\r\n')
    escribe('.gitignore', b'*.log\r\n')
    git(command='init')
    git(command='config', name='user.name', message='Sonda')
    git(command='config', name='user.email', message='sonda@example.com')
    git(command='add', paths=['a.txt', 'c.txt', '.gitignore'])
    git(command='commit', message='base')
    base = g('rev-parse', 'HEAD')

    # K1: a.txt modificado, c.txt preparado aparte
    escribe('a.txt', b'a2\r\n')
    escribe('c.txt', b'c2\r\n')
    git(command='add', paths=['c.txt'])
    r = git(command='commit', message='solo a', paths=['a.txt'])
    check('K1 commit paths=[a.txt]: HEAD trae SOLO a.txt y c.txt sigue preparado (ROJO contra 1.32.0: GIT-038)',
          r.startswith('exit=0') and en_head() == ['a.txt'] and preparados() == ['c.txt'],
          (r[:400], en_head(), preparados()))

    # K2: un fichero nuevo
    escribe('b.txt', b'b\r\n')
    r = git(command='commit', message='nuevo b', paths=['b.txt'])
    check('K2 un fichero NUEVO sin rastrear: commit paths=[b.txt] lo confirma (sin add aparte)',
          r.startswith('exit=0') and en_head() == ['b.txt'], (r[:400], en_head()))

    # K3: "." con la papelera del servidor en el arbol (la deja una edicion por el servidor)
    s.call('delphi_textedit', {'path': os.path.join(REPO, 'a.txt'), 'old': 'a2', 'new': 'a3'})
    papelera = os.path.join(REPO, mc.PAPELERA)
    hay_papelera = os.path.isdir(papelera) and bool(os.listdir(papelera))
    r = git(command='commit', message='todo', paths=['.'])
    check('K3 paths=["."] con la papelera en el arbol: se confirma a.txt y c.txt, la papelera ni entra ni se nombra',
          hay_papelera and r.startswith('exit=0') and sorted(en_head()) == ['a.txt', 'c.txt'] and
          mc.PAPELERA not in r and not any(mc.PAPELERA in x for x in en_head()),
          (hay_papelera, r[:400], en_head()))

    # K4: rutas sin cambios
    antes = g('rev-parse', 'HEAD')
    r = git(command='commit', message='nada', paths=['a.txt'])
    check('K4 rutas sin cambios: GIT-097 con nuestro estado, sin la papelera y sin commit nuevo',
          mc.rechazado(r) and mc.es(r, 'SN_GIT_COMMIT_RUTAS_SIN_CAMBIOS_FMT') and mc.PAPELERA not in r and
          g('rev-parse', 'HEAD') == antes, r[:500])

    # K5: una ruta de la jaula que no es del repo (una de fuera de las raices la para antes la jaula, GUARD-002)
    escribe('a.txt', b'a4\r\n')
    otro = os.path.join(JAIL, 'otro.txt')
    open(otro, 'wb').write(b'otro\r\n')
    r = git(command='commit', message='fuera', paths=[otro])
    check('K5 una ruta fuera del repo: la negativa de las rutas (GIT-012) y sin commit',
          mc.rechazado(r) and mc.es(r, 'SR_GIT_STASH_RUTA_FMT') and g('rev-parse', 'HEAD') == antes, r[:400])

    # K6: un ignorado junto a un modificado (a.txt viene modificado de K5)
    escribe('x.log', b'log\r\n')
    r = git(command='commit', message='ignorado', paths=['a.txt', 'x.log'])
    check('K6 un ignorado con un modificado: GIT-098 con su regla (GIT-078) ANTES del add, sin commit y a.txt '
          'sin preparar (ROJO contra el build sin D6: lo preparaba)',
          mc.rechazado(r) and mc.es(r, 'SR_GIT_COMMIT_RUTAS_IGNORADAS_FMT') and mc.es(r, 'SN_GIT_ADD_IGNORADO_FMT')
          and '.gitignore' in r and 'a.txt' not in preparados() and g('rev-parse', 'HEAD') == antes,
          (r[:600], preparados()))

    # K9: amend con paths (antes de plantar el enlace)
    r = git(command='commit', action='amend', message='todo, enmendado', paths=['a.txt'])
    check('K9 action=amend con paths: rehace el ultimo commit con a.txt y el mensaje nuevo',
          r.startswith('exit=0') and g('log', '-1', '--format=%s') == 'todo, enmendado' and
          g('rev-parse', 'HEAD~1') == g('rev-parse', antes + '~1') and g('show', 'HEAD:a.txt') == 'a4',
          (r[:400], g('log', '--oneline', '-3')))

    # K7: un junction del arbol hacia una carpeta de fuera
    antes = g('rev-parse', 'HEAD')
    check('K7 fixture: el junction hacia la victima existe', mc.junction(ENLACE, VIC), ENLACE)
    escribe('a.txt', b'a5\r\n')
    r = git(command='commit', message='con enlace', paths=['.'])
    check('K7 un junction hacia fuera: GIT-076 antes de git, sin commit, nada de la victima preparado, victima intacta',
          mc.rechazado(r) and mc.es(r, 'SR_GIT_ENLACE_AJENO_FMT') and g('rev-parse', 'HEAD') == antes and
          not any(x.startswith('enlace') for x in preparados()) and
          os.listdir(VIC) == ['v.txt'] and open(os.path.join(VIC, 'v.txt'), 'rb').read() == b'de otro\r\n',
          (r[:400], preparados(), os.listdir(VIC)))
    os.rmdir(ENLACE)  # quita el ENLACE, nunca lo de detras

    # K8: control, commit sin paths
    git(command='add', paths=['a.txt'])
    listos = sorted(preparados())  # lo que haya preparado, venga de donde venga: el control no depende de K1-K9
    r = git(command='commit', message='sin rutas')
    check('K8 control: commit SIN paths confirma todo lo preparado, como siempre',
          r.startswith('exit=0') and listos and sorted(en_head()) == listos, (r[:400], listos, en_head()))

    # K11: un repo sin identidad (la config global de la bateria esta vacia): el commit falla tras el add
    REPO2 = os.path.join(JAIL, 'repo2')
    os.makedirs(REPO2)
    git(repo=REPO2, command='init')
    open(os.path.join(REPO2, 'f.txt'), 'wb').write(b'f\r\n')
    r = git(repo=REPO2, command='commit', message='sin identidad', paths=['f.txt'])
    check('K11 sin identidad: el commit falla tras el add y GIT-100 dice que f.txt queda preparada',
          mc.rechazado(r) and mc.es(r, 'SN_GIT_COMMIT_RUTAS_PREPARADAS_FMT') and 'f.txt' in r and
          g('diff', '--cached', '--name-only', repo=REPO2) == 'f.txt', (r[:600], g('status', '--short', repo=REPO2)))

    # K12: un merge a medias (lo prepara git a pelo: la tool solo hace merges --ff-only)
    rama = g('rev-parse', '--abbrev-ref', 'HEAD')
    g('switch', '-c', 'otra')
    escribe('c.txt', b'de la otra\r\n')
    g('commit', '-am', 'otra')
    g('switch', rama)
    escribe('c.txt', b'de aqui\r\n')
    g('commit', '-am', 'aqui')
    g('merge', 'otra')
    en_conflicto = g('diff', '--name-only', '--diff-filter=U')
    check('K12 fixture: merge a medias con c.txt en conflicto', en_conflicto == 'c.txt', en_conflicto)
    escribe('a.txt', b'a6\r\n')
    antes = g('rev-parse', 'HEAD')
    r = git(command='commit', message='parte', paths=['a.txt'])
    check('K12 un merge a medias: GIT-099 sin tocar nada, el conflicto como estaba',
          mc.rechazado(r) and mc.es(r, 'SR_GIT_COMMIT_RUTAS_EN_MERGE') and g('rev-parse', 'HEAD') == antes and
          g('diff', '--name-only', '--diff-filter=U') == 'c.txt' and 'a.txt' not in preparados(), r[:500])
    g('merge', '--abort')

    # K10: la descripcion
    cat = mc.catalogo()
    h = s.call('delphi_help', {'command': 'tool', 'name': 'git'})
    check('K10 SP_GIT_PATHS nombra commit y es lo que sirve el servidor',
          'commit' in cat['SP_GIT_PATHS'] and cat['SP_GIT_PATHS'] in h, cat['SP_GIT_PATHS'])
finally:
    s.cierra()
    if os.path.isdir(ENLACE):
        os.rmdir(ENLACE)

check('fin: la victima de fuera sigue igual', os.listdir(VIC) == ['v.txt'], os.listdir(VIC))
mc.borra(BASE)
mc.fin('git: commit con paths, add y commit de esas rutas en una llamada (1.33)')
