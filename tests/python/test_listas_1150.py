# -*- coding: utf-8 -*-
"""El organizador de listas de ficheros (1.15.0).

Una lista de ficheros en una respuesta va agrupada por carpeta: la carpeta UNA
vez, completa y con su unidad virtual, y debajo cada fichero por su nombre
(Lsp.Listas.TListaDeFicheros). La ruta repetida en cada entrada era el 42% de
una pagina de delphi_list, el 80% del modo dirs y el 30% de delphi_projects
(medido con el tokenizador de Qwen3.8 el 6-oct-2026); y un modelo pequeno
compone la ruta de la forma agrupada igual de bien (45/45 contra 44/45).
David: "centralizamos un organizador de respuestas para files y siempre lo
usamos" y "si paginamos, las siguientes paginas deben empezar indicando la
ruta otra vez".

  L1  delphi_list: folders = [{dir, files = [{name, size, modified}]}], cada
      carpeta UNA vez en la pagina (su ruta sale una sola vez en el texto) y
      ninguna entrada lleva ruta
  L2  ...el dir es la ruta COMPLETA con su unidad virtual: la de disco al
      deshacerla, ninguna letra real en el texto y ninguna doble mascara
  L3  una pagina se sostiene sola: la que empieza a mitad de una carpeta la
      vuelve a nombrar; recorrer las paginas da los 60 sin repetir
  L4  dirs=true: la carpeta una vez y sus subcarpetas por su nombre
  L5  __pycache__ es compilado (el de Python): el modo ficheros lo esconde y
      lo cuenta como compilacion, igual que el modo dirs; nombrado como root,
      se lista (en vivo el 6-oct-2026: pattern=* lo ensenaba entero)
  L6  delphi_search: folders > files > hits; los aciertos sin ruta y con sus
      dos numeraciones; los 60 y en sus ficheros de disco
  L7  delphi_projects: una carpeta con un .dproj y un .groupproj sale
      agrupada una vez, sin 'project' ni 'dir' por entrada (recorria por
      MASCARA y le llegaban desordenados; un paseo desde el 8.3 de la 1.18.0);
      y el repositorio git UNA vez arriba (repos = [{dir, branch}]), no repo
      y branch en cada proyecto
  L8  ...y una pagina que empieza a mitad de una carpeta (en su .groupproj)
      vuelve a nombrarla
  L9  vault_search por paginas, como su hermana delphi_search: cortaba en el
      maximo con un "(limit reached)" y lo de detras no se alcanzaba; ahora
      dice de cuantos, desde donde y la pagina siguiente, y recorrerla llega
      a todos (contenido y nombres)
  L9b ...y un maxresults por ENCIMA del tope (5000 sobre 510 aciertos) daba 500
      en silencio: la cabecera lo dice, LIST-017, solo si el tope corta (la
      pagina siguiente, que cabe, no) - la nota de TPagina, la de toda lista
  L10 __history y __recovery (las copias muertas del IDE) no salen en list
      (ficheros y dirs) ni en search, y se CUENTAN como compilacion; y
      escribir dentro se niega (GUARD-005). Ninguna bateria lo miraba (David,
      6-oct-2026: "filtramos los __history y __recovery del IDE?")

Lo de references, rename_symbol, symbols de carpeta, test discover, styles,
paserver y definition lo miden sus baterias (leen con mc.ficheros y
mc.aciertos); el sufijo [ruta del .dproj] de cada linea del build, test_round8.

Usage:  python tests/python/test_listas_1150.py [path-to-DelphiLspMcp.exe]
"""
import os, re, json
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('listas_1150')
JAIL = os.path.join(BASE, 'jail')
ARBOL = os.path.join(JAIL, 'Arbol')
A = os.path.join(ARBOL, 'A')
B = os.path.join(ARBOL, 'B')
C = os.path.join(ARBOL, 'C')
PYC = os.path.join(C, '__pycache__')
PROYS = os.path.join(JAIL, 'Proys')
# C\sub: el control en positivo del modo dirs (una negativa sobre una lista
# vacia no mide nada; revisor de baterias de la 1.15.0)
for d in (A, B, PYC, os.path.join(C, 'sub'), os.path.join(PROYS, 'A'), os.path.join(PROYS, 'B')):
    os.makedirs(d)
for carpeta, letra in ((A, 'A'), (B, 'B')):
    for i in range(30):
        with open(os.path.join(carpeta, 'U%s%02d.pas' % (letra, i)), 'w') as f:
            f.write('unit U%s%02d;\ninterface\nimplementation\n// marca listas\nend.\n' % (letra, i))
with open(os.path.join(C, 'c.py'), 'w') as f:
    f.write('x = 1\n')
with open(os.path.join(PYC, 'c.cpython-314.pyc'), 'wb') as f:
    f.write(b'\x00' * 16)
XML = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"></Project>\n'
for rel in ('A\\Uno.dproj', 'A\\Grupo.groupproj', 'B\\Dos.dproj'):
    with open(os.path.join(PROYS, rel), 'w') as f:
        f.write(XML)
# L10: una carpeta con su unit viva y las copias del IDE al lado
HIST = os.path.join(JAIL, 'Hist')
for rel in ('UVivo.pas', '__history\\UVivo.pas.~1~', '__history\\UViejo.pas', '__recovery\\UVivo.pas'):
    os.makedirs(os.path.dirname(os.path.join(HIST, rel)), exist_ok=True)
    with open(os.path.join(HIST, rel), 'w') as f:
        f.write('unit UVivo;\ninterface\nimplementation\n// marca hist\nend.\n')
os.makedirs(os.path.join(HIST, 'Vivo'))  # el control en positivo de L10 dirs
# L7: Proys es un repositorio de VERDAD en una rama con barra, y Wt un worktree
# enlazado suyo (su .git es un FICHERO). La rama la da git (RamaDelRepo, 1.22.2):
# el lector a mano de .git\HEAD cortaba fix/x en x y en un worktree no daba ninguna
import subprocess
WT = os.path.join(JAIL, 'Wt')


def git(*a):
    subprocess.run(['git', '-c', 'user.email=l7@x', '-c', 'user.name=l7'] + list(a),
                   check=True, capture_output=True)


git('init', '-q', '-b', 'fix/rama-l7', PROYS)
git('-C', PROYS, 'commit', '-q', '--allow-empty', '-m', 'l7')
git('-C', PROYS, 'worktree', 'add', '-q', '-b', 'otra/rama-wt', WT)
with open(os.path.join(WT, 'Tres.dproj'), 'w') as f:
    f.write(XML)
# ...y un proyecto suelto cuyo repo esta POR ENCIMA de la jaula (BASE): su rama no se le pregunta a git ni se
# dice (la puerta de leer va antes de lanzarlo)
git('init', '-q', '-b', 'rama-de-fuera', BASE)
SUELTO = os.path.join(JAIL, 'Suelto')
os.makedirs(SUELTO)
with open(os.path.join(SUELTO, 'Cuatro.dproj'), 'w') as f:
    f.write(XML)

# L9: un vault de 30 notas, FUERA de la jaula (dentro, las tools de ficheros
# no lo ensenan)
VAULT = os.path.join(BASE, 'vault')
os.makedirs(os.path.join(VAULT, 'notas'))
for i in range(30):
    with open(os.path.join(VAULT, 'notas', 'n%02d.md' % i), 'w', encoding='utf-8') as f:
        f.write('# Nota %d\n\nmarca del vault\n' % i)
# L9b: una nota de 510 lineas con su marca, en su carpeta (el paseo por nombres de L9 va por n*.md)
os.makedirs(os.path.join(VAULT, 'tope'))
with open(os.path.join(VAULT, 'tope', 'larga.md'), 'w', encoding='utf-8') as f:
    f.write('# Larga\n\n' + ''.join('marca del tope %d\n' % i for i in range(510)))

EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_VAULT_PATH': VAULT,
                                'DELPHI_MCP_VAULT_READONLY': '1'}),
               nombre='listas_1150', respaldo_json=True)
cat = mc.catalogo()


def llama(tool, args):
    return srv.call(tool, args)


def misma(virtual_dir, disco):
    """El dir de la respuesta es ESA carpeta de disco (las dos largas: la base
    de las baterias puede venir en 8.3)."""
    return os.path.normcase(mc.larga(mc.real(virtual_dir))) == os.path.normcase(mc.larga(disco))


def dirs_de(j, campo='folders'):
    return [g.get('dir') for g in j.get(campo) or []]


def veces(raw, ruta):
    """Cuantas veces sale una ruta en el texto de la respuesta (en JSON)."""
    return raw.count(json.dumps(ruta)[1:-1])


try:
    # ---------------------------------------------------------------- L1/L2
    raw = llama('delphi_list', {'root': ARBOL})
    j = mc.como_json(raw)
    gs = j.get('folders') or []
    check('L1 delphi_list: dos carpetas (A y B), 30 ficheros cada una, total 60',
          j.get('total') == 60 and len(gs) == 2 and [len(g.get('files', [])) for g in gs] == [30, 30],
          raw[:300])
    check('L1 ...cada carpeta UNA vez: su ruta sale una sola vez en todo el texto',
          len(gs) == 2 and all(veces(raw, g['dir']) == 1 for g in gs), [veces(raw, g.get('dir', '')) for g in gs])
    entradas = [e for g in gs for e in g.get('files', [])]
    check('L1 ...y ninguna entrada lleva ruta: name, size y modified',
          bool(entradas) and all(set(e) == {'name', 'size', 'modified'} for e in entradas),
          entradas[:2])
    check('L2 el dir es la ruta COMPLETA de la carpeta, con su unidad virtual',
          len(gs) == 2 and all(mc.es_virtual_de(g['dir'], d) for g, d in zip(gs, (A, B))), dirs_de(j))
    # (revisor de baterias, 18-oct-2026) EL lector de la fuga: el de aqui no la
    # veia tras un \n escapado en JSON (la n es una letra)
    check('L2 ...ninguna letra REAL en el texto y ninguna doble mascara',
          not mc.fuga_de_letra(raw) and 'srvsrv' not in raw.lower(), raw[:300])
    disco = sorted(os.path.normcase(os.path.join(c, n)) for c in (A, B) for n in os.listdir(c))
    check('L2 ...y carpeta + nombre son los 60 ficheros de disco',
          sorted(os.path.normcase(mc.larga(mc.real(e['path']))) for e in mc.ficheros(j))
          == sorted(os.path.normcase(mc.larga(p)) for p in disco), len(mc.ficheros(j)))

    # ------------------------------------------------------------------- L3
    p2 = mc.como_json(llama('delphi_list', {'root': ARBOL, 'maxresults': 20, 'offset': 20}))
    g2 = p2.get('folders') or []
    check('L3 la pagina que empieza a mitad de A vuelve a nombrar A: 10 de A y 10 de B',
          len(g2) == 2 and misma(g2[0]['dir'], A) and misma(g2[1]['dir'], B)
          and [len(g['files']) for g in g2] == [10, 10] and g2[0]['files'][0]['name'] == 'UA20.pas',
          [(g.get('dir'), len(g.get('files', []))) for g in g2])
    vistos, ofs, paginas, repetidas = [], 0, 0, False
    while paginas < 10:
        pg = mc.como_json(llama('delphi_list', {'root': ARBOL, 'maxresults': 20, 'offset': ofs}))
        paginas += 1
        repetidas = repetidas or len(dirs_de(pg)) != len(set(dirs_de(pg)))
        vistos += [e['path'] for e in mc.ficheros(pg)]
        if not pg.get('hasMore'):
            break
        ofs = pg['nextOffset']
    check('L3 ...recorrer las paginas de 20 da los 60 sin repetir, y ninguna repite carpeta',
          paginas == 3 and len(vistos) == 60 and len(set(vistos)) == 60 and not repetidas,
          (paginas, len(vistos), len(set(vistos)), repetidas))

    # ------------------------------------------------------------------- L4
    jd = mc.como_json(llama('delphi_list', {'root': ARBOL, 'dirs': True}))
    gd = jd.get('folders') or []
    check('L4 dirs=true: la carpeta una vez y sus subcarpetas por su nombre',
          len(gd) == 1 and misma(gd[0]['dir'], ARBOL) and gd[0].get('dirs') == ['A', 'B', 'C'],
          jd)

    # ------------------------------------------------------------------- L5
    jc = mc.como_json(llama('delphi_list', {'root': C, 'pattern': '*'}))
    check('L5 __pycache__ en el modo ficheros: no sale, y se cuenta como compilacion',
          [e['name'] for e in mc.ficheros(jc)] == ['c.py'] and jc.get('hiddenBuildArtifacts') == 1,
          jc)
    jcd = mc.como_json(llama('delphi_list', {'root': C, 'dirs': True}))
    check('L5 ...y el modo dirs lo cuenta en el MISMO cajon (y ensena la de al lado)',
          [e['name'] for e in mc.ficheros(jcd, hijos='dirs')] == ['sub'] and jcd.get('hiddenBuildArtifacts') == 1
          and 'hiddenToolFolders' not in jcd, jcd)
    # ...y su LIST-003 nombra la carpeta escondida MISMA (A10 llego al modo ficheros y no a este; y nombrar por
    # ExtractFileDir de una carpeta habria dado su padre, la raiz: revisor del paisaje de la 1.29.1)
    notad = jcd.get('note', '')
    # '(here:' tiene que ESTAR: el texto base de LIST-003 ya trae la lista de carpetas de compilacion (con
    # __pycache__), y sin el split devolvia la nota entera y pasaba siempre (medido el 11-nov contra 383ad8a5)
    check('L5 ...y en el modo dirs LIST-003 nombra la carpeta escondida, no su padre (ROJO: no decia cual)',
          mc.es(notad, 'SN_HIDDEN_ARTIFACTS_FMT') and '(here:' in notad
          and '__pycache__' in notad.split('(here:')[-1], notad)
    jm = mc.como_json(llama('delphi_list', {'root': C, 'pattern': '*.pyc'}))
    check('L5 ...una mascara que solo casa con lo escondido: lo cuenta (LIST-003) y NO dice que no caso',
          jm.get('total') == 0 and jm.get('hiddenBuildArtifacts') == 1
          and not mc.es(jm.get('maskNote', ''), 'SN_LIST_MASK_NO_MATCH_FMT'), jm)
    # A10 de cierre-final-1-29-1 (Hermes, 10-nov-2026): LIST-003 decia "pasa esa carpeta como root" sin decir
    # cual; ahora la nombra, y esa es la que se lista
    nota = jc.get('note', '')
    check('L5 ...y LIST-003 nombra la carpeta que hay que pasar como root (ROJO: no decia cual)',
          mc.es(nota, 'SN_HIDDEN_ARTIFACTS_FMT') and '(here:' in nota
          and '__pycache__' in nota.split('(here:')[-1], nota)
    jp = mc.como_json(llama('delphi_list', {'root': PYC, 'pattern': '*'}))
    check('L5 ...nombrado como root, se lista',
          [e['name'] for e in mc.ficheros(jp)] == ['c.cpython-314.pyc'], jp)
    # 1.20.1: dirs=true en una carpeta SIN subcarpetas y con ficheros contestaba
    # total:0 a secas, y parecia vacia (Flash, ronda 3 del filtro de la 1.20)
    jpd = mc.como_json(llama('delphi_list', {'root': PYC, 'dirs': True}))
    check('L5b dirs=true en una carpeta solo de ficheros: total 0 y LIST-014 dice cuantos ficheros hay',
          jpd.get('total') == 0 and mc.es(jpd.get('filesNote', ''), 'SN_LIST_DIRS_SOLO_FICHEROS_FMT') and
          '1 file:' in jpd.get('filesNote', ''), jpd)  # en singular desde la 1.30 (MsgCuenta)
    check('L5b ...y una con subcarpetas no lleva esa nota', 'filesNote' not in jd, jd)
    # 1.20.1: search admite un FICHERO como root; si no existe, WS-008 decia
    # "Directory not found" y Flash creyo que no admitia ficheros (17-oct)
    jx = llama('delphi_search', {'root': os.path.join(ARBOL, 'NoEsta', 'Unidad.pas'), 'query': 'x'})
    check('L5c search con root = un fichero que no existe: WS-008 dice que no existe (ni carpeta ni fichero), '
          'no "Directory not found"',
          mc.abre(jx, 'SR_WS_DIR_NOT_FOUND_FMT') and 'does not exist' in jx and 'Directory' not in jx, jx[:300])

    # ------------------------------------------------------------------- L6
    raw = llama('delphi_search', {'root': ARBOL, 'query': 'marca listas', 'maxresults': 100})
    js = mc.como_json(raw)
    gs = js.get('folders') or []
    hits = [h for g in gs for f in g.get('files', []) for h in f.get('hits', [])]
    check('L6 delphi_search: folders > files > hits, cada carpeta y cada fichero una vez',
          js.get('total') == 60 and len(gs) == 2
          and all(veces(raw, g['dir']) == 1 for g in gs)
          and all(len({f['name'] for f in g['files']}) == len(g['files']) == 30 for g in gs),
          raw[:300])
    check('L6 ...los aciertos sin ruta, con line, line0, character0 y text',
          len(hits) == 60 and all(set(h) == {'line', 'line0', 'character0', 'text'} for h in hits)
          and all(h['line'] == 4 and h['line0'] == 3 and h['character0'] == 3 for h in hits), hits[:2])
    # delphi_search es una tool de ECO: su texto no pasa por el filtro de
    # salida, asi que el dir lo enmascara el organizador o nadie (en list y
    # projects lo tapa ademas el filtro; medido con el mutante, 6-oct-2026)
    check('L6 ...el dir de search sale con su unidad virtual, sin letra real (lo enmascara el organizador)',
          len(gs) == 2 and all(any(mc.es_virtual_de(g['dir'], d) for d in (A, B)) for g in gs)
          and not mc.fuga_de_letra(raw), dirs_de(js))
    ac = mc.aciertos(js)
    check('L6 ...y carpeta + fichero de cada acierto es un fichero de disco que lo contiene',
          len(ac) == 60 and all('marca listas' in open(mc.larga(mc.real(a['path']))).read() for a in ac),
          ac[:2])

    # ---------------------------------------------------------------- L7/L8
    jpr = mc.como_json(llama('delphi_projects', {'root': PROYS}))
    gp = jpr.get('projects') or []  # la lista conserva su nombre (solo files y dirs pasan a folders)
    check('L7 delphi_projects: la carpeta del .dproj y del .groupproj UNA vez, aunque le lleguen desordenados',
          len(gp) == 2 and misma(gp[0]['dir'], os.path.join(PROYS, 'A')) and misma(gp[1]['dir'], os.path.join(PROYS, 'B'))
          and [f['name'] for f in gp[0]['files']] == ['Uno.dproj', 'Grupo.groupproj']
          and [f['name'] for f in gp[1]['files']] == ['Dos.dproj'],
          [(g.get('dir'), [f.get('name') for f in g.get('files', [])]) for g in gp])
    check('L7 ...cada proyecto con su kind y sin project ni dir',
          all('kind' in f and not {'project', 'dir', 'path'} & set(f) for g in gp for f in g.get('files', [])),
          gp)
    repos = jpr.get('repos') or []
    check('L7 ...el repositorio UNA vez arriba (repos), con su rama; ni repo ni branch en cada proyecto',
          len(repos) == 1 and misma(repos[0]['dir'], PROYS) and repos[0].get('branch') == 'fix/rama-l7'
          and bool(gp) and not any({'repo', 'branch'} & set(f) for g in gp for f in g.get('files', [])),
          (repos, gp))
    jwt = mc.como_json(llama('delphi_projects', {'root': WT}))
    rw = jwt.get('repos') or []
    check('L7 ...un worktree enlazado (su .git es un fichero) es su repo, con SU rama entera, preguntada a git '
          '(ROJO contra r1222q: el lector a mano no daba ninguna, y cortaba fix/rama-l7 en rama-l7)',
          len(rw) == 1 and misma(rw[0]['dir'], WT) and rw[0].get('branch') == 'otra/rama-wt', jwt)
    jsu = mc.como_json(llama('delphi_projects', {'root': SUELTO}))
    rs = jsu.get('repos') or []
    check('L7 ...un repo por ENCIMA de la jaula no se nombra ni su rama (control de jaula; ROJO contra r1222t: '
          'nombraba la carpeta de fuera)',
          not rs and 'rama-de-fuera' not in json.dumps(jsu) and bool(jsu.get('projects')), jsu)
    # (un paseo: Uno.dproj, Grupo.groupproj, Dos.dproj - el .groupproj es el 2o)
    jp3 = mc.como_json(llama('delphi_projects', {'root': PROYS, 'maxresults': 1, 'offset': 1}))
    g3 = jp3.get('projects') or []
    check('L8 ...la pagina que empieza en el .groupproj vuelve a nombrar su carpeta',
          len(g3) == 1 and misma(g3[0]['dir'], os.path.join(PROYS, 'A'))
          and [f['name'] for f in g3[0]['files']] == ['Grupo.groupproj'], jp3)

    # ------------------------------------------------------------------- L9
    # la pagina siguiente, leida con el texto del catalogo (no con la frase)
    SIGUIENTE = re.compile(mc.patron_de_formato('SF_VAULT_SIGUIENTE_FMT', r'(\d+)'))

    def lineas(t):
        return [l for l in t.split('\n\n', 1)[-1].splitlines() if l.strip()] if '\n\n' in t else []

    t1 = llama('vault_search', {'target': 'content', 'pattern': 'marca del vault', 'maxresults': 20})
    check('L9 vault_search por paginas: 20 de 30 desde 0, y dice la pagina siguiente (offset=20)',
          mc.abre(t1, 'SN_VAULT_RESULTADOS_FMT') and len(lineas(t1)) == 20
          and cat['SF_VAULT_PAGINA_FMT'] % (30, 0) in t1 and cat['SF_VAULT_SIGUIENTE_FMT'] % 20 in t1,
          t1[:300])
    t2 = llama('vault_search', {'target': 'content', 'pattern': 'marca del vault', 'maxresults': 20, 'offset': 20})
    check('L9 ...la siguiente: las 10 que faltan, desde 20 y sin otra pagina',
          len(lineas(t2)) == 10 and cat['SF_VAULT_PAGINA_FMT'] % (30, 20) in t2
          and not SIGUIENTE.search(t2) and not set(lineas(t1)) & set(lineas(t2)),
          t2[:300])
    t3 = llama('vault_search', {'target': 'content', 'pattern': 'marca del vault'})
    check('L9 ...si cabe en una pagina, ni de cuantos ni siguiente: las 30',
          len(lineas(t3)) == 30 and 'offset=' not in t3.split('\n', 1)[0], t3[:200])
    vistas, ofs, paginas = [], 0, 0
    while paginas < 10:
        tn = llama('vault_search', {'target': 'files', 'pattern': 'n*.md', 'maxresults': 7, 'offset': ofs})
        paginas += 1
        vistas += lineas(tn)
        m = SIGUIENTE.search(tn)
        if not m:
            break
        ofs = int(m.group(1))
    check('L9 ...por nombres igual: paginas de 7 llegan a las 30 notas sin repetir',
          paginas == 5 and len(vistas) == 30 and len(set(vistas)) == 30, (paginas, len(vistas)))

    # ----------------------------------------------------------------- L9b
    TOPE = cat['SN_LISTAS_TOPE_FMT'] % (500, 5000)
    tt = llama('vault_search', {'target': 'content', 'pattern': 'marca del tope', 'maxresults': 5000})
    check('L9b vault_search maxresults=5000 sobre 510: 500 y la cabecera dice el tope (LIST-017)',
          len(lineas(tt)) == 500 and TOPE in tt.split('\n\n', 1)[0], tt[:400])
    tt2 = llama('vault_search', {'target': 'content', 'pattern': 'marca del tope', 'maxresults': 5000, 'offset': 500})
    check('L9b ...(guarda) la siguiente, que cabe (10): sin nota del tope',
          len(lineas(tt2)) == 10 and not mc.es(tt2, 'SN_LISTAS_TOPE_FMT'), tt2[:300])

    # ------------------------------------------------------------------ L10
    jh = mc.como_json(llama('delphi_list', {'root': HIST, 'pattern': '*'}))
    check('L10 list: solo la unit viva; las 3 copias de __history y __recovery, contadas como compilacion',
          [e['name'] for e in mc.ficheros(jh)] == ['UVivo.pas'] and jh.get('hiddenBuildArtifacts') == 3, jh)
    jhd = mc.como_json(llama('delphi_list', {'root': HIST, 'dirs': True}))
    check('L10 ...dirs=true: ninguna de las dos, y las dos contadas (y la viva de al lado, si)',
          [e['name'] for e in mc.ficheros(jhd, hijos='dirs')] == ['Vivo'] and jhd.get('hiddenBuildArtifacts') == 2, jhd)
    jhs = mc.como_json(llama('delphi_search', {'root': HIST, 'query': 'marca hist'}))
    check('L10 ...search: el acierto de la viva y no el de las copias (contadas; la .~1~ no es Delphi)',
          [a['path'].lower().endswith('\\hist\\uvivo.pas') for a in mc.aciertos(jhs)] == [True]
          and jhs.get('hiddenBuildArtifacts') == 2, jhs)
    # D6 de la 1.29.3 (16-nov): la LIST-003 de SEARCH nombraba la carpeta escondida con la letra REAL del disco:
    # search es de TOOLS_ECO y el filtro de salida no toca lo que compone. La de list pasa por el filtro y ya salia
    # bien; ahora se enmascara donde se compone, y list pasa dos veces: sin doble mascara
    for etiqueta, jn in (('search', jhs), ('list', jh)):
        cola = jn.get('note', '').split('(here:')[-1]
        check('L10 ...la LIST-003 de %s nombra las copias con su unidad virtual, sin la letra REAL ni doble mascara'
              ' (ROJO en search: D:\\...)' % etiqueta,
              '(here:' in jn.get('note', '') and '__history' in cola
              and os.path.normcase(mc.virtual(mc.larga(os.path.join(HIST, '__history')))) in os.path.normcase(cola)
              and not mc.fuga_de_letra(jn.get('note', '')) and 'srvsrv' not in cola.lower(), jn.get('note'))
    rw = llama('delphi_textedit', {'path': os.path.join(HIST, '__recovery', 'nota.txt'),
                                   'create': True, 'content': 'x'})
    check('L10 ...y escribir dentro se niega (GUARD-005)',
          mc.abre(rw, 'SR_GUARD_DEAD_IDE') and not os.path.exists(os.path.join(HIST, '__recovery', 'nota.txt')),
          rw[:200])
finally:
    srv.cierra()

mc.borra(BASE)  # no se quedaba en la maquina (revisor de baterias de la 1.27)
mc.fin('listas 1.15.0 battery')
