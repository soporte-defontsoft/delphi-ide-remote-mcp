"""1.38: buscar en una unidad de red varias carpetas y varios ficheros a la vez, sin cambiar ninguna respuesta.

En una raiz grande de red todo lo que recorre tardaba minutos: cada carpeta y cada fichero eran una pregunta al NAS
detras de otra (medido el 22 y 23-dic-2026 en una de 4.861 carpetas y 562 proyectos: delphi_list 138 s, delphi_projects
128, delphi_references de una unidad suelta 279, delphi_delete de una carpeta 104; ahora 15, 15, 30 y 22). Los hilos
solo leen; que se entra, que se salta y el orden los decide el de la llamada (Lsp.Busqueda). Que el paseo da lo mismo
con y sin hilos lo mide LspTests.Busqueda en cada regresion; esta, con DELPHI_MCP_TEST_NETDIR (una carpeta de una
unidad de red conectada), las tools enteras: el MISMO arbol en un disco local y en la red.

  R1 delphi_list, con la papelera y sin ella, y por paginas: la misma lista en el mismo orden
  R2 delphi_search, literal y con expresion, con contexto: los mismos aciertos en el mismo orden
  R3 delphi_projects: los mismos, con la carpeta contra la que compila cada uno
  R4 delphi_references de una unidad que listan varios proyectos: el mismo alcance y los mismos usos
  R5 un enlace que sale de la raiz no se sigue, en ninguno de los dos
  R6 delphi_delete: borra y dice los mismos proyectos que apuntaban a lo borrado

Uso:  python tests/test_busqueda_en_red_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.38: buscar en una unidad de red, lo mismo que en local'
NETDIR = os.environ.get('DELPHI_MCP_TEST_NETDIR', '').strip().rstrip('\\')
if not (NETDIR and os.path.isdir(NETDIR)):
    print('NOTA: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide; el paseo con y '
          'sin hilos, en LspTests.Busqueda')
    mc.fin(TITULO, sin_checks='sin una unidad de red')
BASE = mc.carpeta('busqueda_en_red_138')
LOCAL = os.path.join(BASE, 'raiz')
RED = os.path.join(NETDIR, 'busqueda_en_red_138_%d' % os.getpid())
FUERA = os.path.join(BASE, 'fuera')

COMUN = ('unit UComun;\r\ninterface\r\nfunction Suma(A, B: Integer): Integer;\r\nimplementation\r\n'
         'function Suma(A, B: Integer): Integer;\r\nbegin\r\n  Result := A + B;\r\nend;\r\nend.\r\n')
DPR = 'program %s;\r\n{$APPTYPE CONSOLE}\r\nuses\r\n  %s;\r\nbegin\r\n  Writeln(%s);\r\nend.\r\n'


def siembra(raiz, s):
    """El mismo arbol en RAIZ: doce carpetas de fuentes, y tres proyectos de los que dos usan la unidad comun."""
    def pon(trozo, texto):
        f = os.path.join(raiz, trozo)
        os.makedirs(os.path.dirname(f), exist_ok=True)
        mc.escribe_bytes(f, texto.encode())
    pon('comun\\UComun.pas', COMUN)
    for a in range(4):
        for b in range(3):
            pon('mod%d\\sub%d\\U%d%d.pas' % (a, b, a, b),
                'unit U%d%d;\r\ninterface\r\nimplementation\r\nprocedure Hola;\r\nbegin\r\n  // aguja %d\r\nend;\r\nend.\r\n' % (a, b, a))
    pon('mod1\\Win64\\Debug\\deCompilar.pas', '// aguja escondida\r\n')
    for n in ('Uno', 'Dos', 'Tres'):
        s.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': os.path.join(raiz, 'apps', n)}, t=120)
    for n in ('Uno', 'Dos'):
        pon('apps\\%s\\%s.dpr' % (n, n), DPR % (n, "UComun in '..\\..\\comun\\UComun.pas'", 'Suma(1, 2)'))


def sin_raiz(r):
    """La respuesta con la raiz de cada uno fuera (como la escribe el servidor), y sin las fechas ni lo que tarda."""
    t = r
    for raiz in (LOCAL, RED):
        for forma in (raiz, mc.larga(raiz)):
            v = mc.virtual(forma)
            for w in (v.replace('\\', '\\\\'), v):
                t = re.sub(re.escape(w), '<raiz>', t, flags=re.I)
    return re.sub(r'"(?:modified|size|bytes|durationMs)":\s*(?:"[^"]*"|\d+),?', '', t)


for d in (LOCAL, FUERA, RED):
    os.makedirs(d)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': LOCAL + ';' + RED}),
             nombre='red-138', t=300)
try:
    for r in (LOCAL, RED):
        siembra(r, s)
    mc.escribe_bytes(os.path.join(FUERA, 'Secreta.pas'), b'// aguja de fuera\r\n')

    def iguales(que, tool, args, hay=None, mira=lambda t: t):
        a, b = [s.call(tool, dict((k, v(r) if callable(v) else v) for k, v in args.items()), t=300) for r in (LOCAL, RED)]
        x, y = mira(sin_raiz(a)), mira(sin_raiz(b))
        k = next((i for i, (p, q) in enumerate(zip(x, y)) if p != q), min(len(x), len(y)))
        check(que, x == y and not mc.fallo(a) and (hay is None or hay in a), ('red: ' + y[max(0, k - 60):k + 160],
                                                          'local: ' + x[max(0, k - 60):k + 160]))
        return a, b

    iguales('R1 delphi_list: la misma lista en el mismo orden', 'delphi_list', {'root': lambda r: r}, 'U32.pas')
    iguales('R1 ...por paginas', 'delphi_list', {'root': lambda r: r, 'maxresults': 5, 'offset': 7})
    iguales('R1 ...cualquier fichero y con la papelera', 'delphi_list',
            {'root': lambda r: r, 'pattern': '*', 'includetrash': True})
    iguales('R2 delphi_search: los mismos aciertos, con contexto', 'delphi_search',
            {'root': lambda r: r, 'query': 'aguja', 'context': 1}, 'aguja 3')
    iguales('R2 ...con una expresion', 'delphi_search', {'root': lambda r: r, 'query': r'aguja\s+[12]', 'regex': True})
    iguales('R3 delphi_projects', 'delphi_projects', {'root': lambda r: r}, 'Dos.dproj')
    u = lambda r: os.path.join(r, 'comun', 'UComun.pas')
    a, b = iguales('R4 delphi_references de una unidad que compilan dos proyectos', 'delphi_references',
                   {'path': u, 'line': 2, 'character': 10}, 'Uno.dpr',
                   # (las raices de otra unidad de disco que no se miran son las del otro)
                   lambda t: '%s' % [(k, v) for k, v in mc.como_json(t).items() if not k.startswith('skippedRoots')])
    check('R4 ...con el uso de los dos', 'Dos.dpr' in a and 'Dos.dpr' in b and 'Tres.dpr' not in b, b[:600])

    # en la red Windows no crea una union a un disco local: ahi se dice, y se mide en la local
    unidas = [r for r in (LOCAL, RED) if mc.junction(os.path.join(r, 'mod2', 'sale'), FUERA)]
    check('R5 fixture: la union que sale de la raiz local', LOCAL in unidas, unidas)
    if RED not in unidas:
        print('NOTA: R5 no se mide en la red: no se dejo crear la union')
    a = s.call('delphi_search', {'root': LOCAL, 'query': 'aguja de fuera'}, t=120)
    b = s.call('delphi_search', {'root': RED, 'query': 'aguja de fuera'}, t=120)
    check('R5 lo de detras de un enlace que sale de la raiz no se busca', not mc.fallo(a) and not mc.fallo(b)
          and 'Secreta' not in a and 'Secreta' not in b, (a[:200], b[:200]))
    for r in (LOCAL, RED):
        if os.path.lexists(os.path.join(r, 'mod2', 'sale')):
            os.rmdir(os.path.join(r, 'mod2', 'sale'))

    a, b = [s.call('delphi_delete', {'path': os.path.join(r, 'comun')}, t=300) for r in (LOCAL, RED)]
    check('R6 delphi_delete: borra y nombra los dos proyectos que apuntaban a lo borrado',
          all('Uno.d' in x and 'Dos.d' in x and not os.path.exists(os.path.join(r, 'comun'))
              for x, r in ((a, LOCAL), (b, RED))), (a[:500], b[:500]))
finally:
    s.cierra()
    mc.borra(RED, fuera='la carpeta que esta bateria crea en el NAS')

mc.borra(BASE)
mc.fin(TITULO)
