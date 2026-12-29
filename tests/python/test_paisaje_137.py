"""1.37.0: lo que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault), medido el 22-dic-2026.

  D1 rename de un campo con 450 usos: los 450 (ROJO contra la 1.36.2: cambiaba 400, applicable, y el proyecto dejaba de
     compilar); references dice cuantos no pregunto (notChecked, LSP-058)
  D2 V.Range['A1'].End.Row, de un OleVariant (Office): compila; un edit debajo no dice BROKEN y un insert entra (ROJO:
     EDIT-086 y EDIT-049)
  D4 add-resource en un .dpr con un comentario de dos lineas en su cabecera: la directiva detras del comentario, y
     compila (ROJO: dentro de el, y no compilaba)
  A1 git worktree remove de un arbol que contiene un ReadOnlyPaths: MOVE-001, como delphi_delete (ROJO: lo borraba)
  A2 git stash con un cambio de una persona en un ReadOnlyPaths: GIT-065 y el cambio sigue (ROJO: se lo llevaba y el pop
     se negaba a devolverlo); con paths de otra carpeta, entra

Usage:  python tests/python/test_paisaje_137.py [path-to-DelphiLspMcp.exe]
"""
import json, os, subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('paisaje_137'))
J = os.path.join(BASE, 'jail')
R = os.path.join(J, 'repo')
WT = os.path.join(J, 'wt')
os.makedirs(os.path.join(R, 'vendor'))
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({
    'DELPHI_MCP_ROOTS': J,
    'DELPHI_MCP_READONLY_PATHS': os.path.join(R, 'vendor') + ';' + os.path.join(WT, 'vendor')}), nombre='paisaje-137', t=600)


def proyecto(nombre, unidad='', texto=''):
    d = os.path.join(J, nombre)
    s.call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': d}, t=180)
    p = os.path.join(d, nombre + '.dproj')
    f = os.path.join(d, unidad + '.pas')
    if unidad:
        mc.escribe_bytes(f, texto.replace('\n', '\r\n').encode())
        s.call('delphi_config', {'command': 'add-unit', 'project': p, 'path': f}, t=120)
    return d, p, f


def compila(p):
    r = s.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=300)
    bien = (mc.como_json(r) or {}).get('success')
    if not bien:  # un rojo de aqui sin lo que dijo el compilador no se podia explicar (23-dic-2026)
        print('     delphi_build de %s: %s' % (os.path.basename(p), r[:1500]))
    return bien


def git(*a):
    return subprocess.run(['git', '-C', R, '-c', 'user.name=t', '-c', 'user.email=t@e.com', *a], capture_output=True, text=True)


try:
    # D1
    cuerpo = ''.join('  FDato := FDato + %d;\n' % i for i in range(225))
    d, p, f = proyecto('PTope', 'UTope', 'unit UTope;\ninterface\ntype\n  TT = class\n    FDato: Integer;\n    procedure P;\n  end;\n'
                       'implementation\nprocedure TT.P;\nbegin\n' + cuerpo + 'end;\nend.\n')
    antes = compila(p)
    r = s.call('delphi_references', {'path': f, 'line': 4, 'character': 5}, t=600)
    j = mc.como_json(r) or {}
    check('D1 references de 451 usos: pregunta 400 y dice los 51 que no (LSP-058)',
          j.get('candidates') == 400 and j.get('notChecked') == 51 and mc.es(r, 'SN_REFS_SIN_JUZGAR_FMT'),
          {k: v for k, v in j.items() if not isinstance(v, (list, dict))})
    r = s.call('delphi_rename_symbol', {'path': f, 'line': 4, 'character': 5, 'newname': 'FOtro', 'mode': 'apply'}, t=900)
    t = mc.lee(f)
    check('D1 rename de 451 usos: todos, y el proyecto sigue compilando (ROJO: 400 de 451)',
          antes and t.count('FDato') == 0 and t.count('FOtro') == 451 and compila(p), (antes, t.count('FDato'), r[:500]))

    # D2
    d, p, f = proyecto('POle', 'UO', "unit UO;\ninterface\nimplementation\nuses System.Win.ComObj;\nprocedure Q;\nvar\n"
                       "  V: OleVariant;\n  N: Integer;\nbegin\n  V := 0;\n  N := V.Range['A1'].End.Row;\n  N := N + 1;\nend;\nend.\n")
    antes = compila(p)
    r = s.call('delphi_edit', {'path': f, 'old': '  N := N + 1;', 'new': '  N := N + 2;'})
    check('D2 un edit debajo de .End.Row: escrito y sin aviso de estructura rota (ROJO: EDIT-086)',
          antes and not mc.fallo(r) and 'BROKEN STRUCTURE' not in r, (antes, r[:600]))
    r = s.call('delphi_edit', {'path': f, 'insert': 'rutina-global', 'code': 'procedure Nueva;\nbegin\nend;'})
    check('D2 ...y un insert en esa unidad entra y compila (ROJO: EDIT-049)',
          not mc.fallo(r) and 'procedure Nueva;' in mc.lee(f) and compila(p), r[:400])

    # D4
    d, p, _ = proyecto('PCom')
    dpr = os.path.join(d, 'PCom.dpr')
    x = mc.lee(dpr).replace('program PCom;', 'program PCom; { My app\n  version 2 }', 1)
    mc.escribe_bytes(dpr, x.replace('\r\n', '\n').replace('\n', '\r\n').encode())
    mc.escribe_bytes(os.path.join(d, 'a.txt'), b'hola')
    antes = compila(p)
    r = s.call('delphi_config', {'command': 'add-resource', 'project': p, 'path': os.path.join(d, 'a.txt')})
    x = mc.lee(dpr)
    check('D4 add-resource con un comentario de dos lineas en la cabecera: la directiva, detras, y compila (ROJO)',
          antes and not mc.fallo(r) and x.index('version 2 }') < x.index('{$R *.dres}') and compila(p), (antes, r[:300], x[:200]))

    # ...y con un LF suelto tras la cabecera en un .dpr de CRLF: la directiva en su linea, no dentro de la siguiente
    d, p, _ = proyecto('PMix')
    dpr = os.path.join(d, 'PMix.dpr')
    cab, resto = mc.lee(dpr).replace('\r\n', '\n').split('program PMix;', 1)
    mc.escribe_bytes(dpr, (cab.replace('\n', '\r\n') + 'program PMix;\n' + resto.lstrip().replace('\n', '\r\n')).encode())
    mc.escribe_bytes(os.path.join(d, 'a.txt'), b'hola')
    antes = compila(p)
    r = s.call('delphi_config', {'command': 'add-resource', 'project': p, 'path': os.path.join(d, 'a.txt')})
    check('D4 control: saltos de linea mezclados en la cabecera, y compila',
          antes and not mc.fallo(r) and compila(p), (antes, r[:300], mc.lee(dpr)[:200]))

    # A2
    git('init', '-q', '-b', 'main')
    X, A = os.path.join(R, 'vendor', 'X.pas'), os.path.join(R, 'a.pas')
    for q in (X, A):
        mc.escribe_bytes(q, b'uno\n')
    git('add', '.'); git('commit', '-qm', 'uno'); git('worktree', 'add', '-q', WT, '-b', 'rama')
    mc.escribe_bytes(X, b'DE LA PERSONA\n')
    mc.escribe_bytes(A, b'del agente\n')
    r = s.call('delphi_git', {'repo': R, 'command': 'stash'})
    check('A2 stash con un cambio ajeno en un ReadOnlyPaths: GIT-065 y el cambio sigue ahi (ROJO: se lo llevaba)',
          mc.abre(r, 'SR_GIT_REESCRIBE_PROTEGIDO_FMT') and 'vendor/X.pas' in r and 'DE LA PERSONA' in mc.lee(X), (r[:300], mc.lee(X)))
    r = s.call('delphi_git', {'repo': R, 'command': 'stash', 'paths': ['.']})
    check('A2 ...y con paths ["."] igual', mc.abre(r, 'SR_GIT_REESCRIBE_PROTEGIDO_FMT') and 'DE LA PERSONA' in mc.lee(X), r[:300])
    r = s.call('delphi_git', {'repo': R, 'command': 'stash', 'paths': ['a.pas']})
    check('A2 control: el stash de lo que si es suyo entra, y lo de la persona ni se toca',
          not mc.fallo(r) and mc.lee(A).strip() == 'uno' and 'DE LA PERSONA' in mc.lee(X), (r[:300], mc.lee(A)))

    # A1
    r = s.call('delphi_git', {'repo': R, 'command': 'worktree', 'action': 'remove', 'path': WT})
    check('A1 worktree remove de un arbol que contiene un ReadOnlyPaths: MOVE-001 y sigue ahi (ROJO: lo borraba)',
          mc.abre(r, 'SR_MUDANZA_PROTEGIDA_FMT') and os.path.exists(os.path.join(WT, 'vendor', 'X.pas')), r[:300])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.37.0: la pasada del paisaje sobre todo src')
