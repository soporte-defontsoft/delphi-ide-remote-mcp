# -*- coding: utf-8 -*-
r"""R2 de la 1.35 (David, 17-dic-2026: "no comparto units de distintos proyectos entre unidades"):
delphi_references y delphi_rename_symbol de una unidad LOCAL no buscan en las raices de RED los
proyectos que compilan contra su carpeta (ProjectsSearching, Lsp.References); la respuesta dice que
raices no miro (skippedRoots, LSP-057) y allroots=true las mira. Desde la 1.37 la regla es la de la
UNIDAD DE DISCO (David, 22-dic-2026): una unidad de RED se busca solo en las raices de la suya (N5).

CAUSA MEDIDA el 17-dic con el build de c00ab268 (sonda_r2.py, proyecto de juguete en D:, el NAS de
segunda raiz como en produccion): references en caliente 0,3 -> 69,5 s; preview de rename 0,6 -> 70 s,
todo leyendo cada .dproj del NAS.

Dos raices "que no son locales" (las mira igual el juez, LugarDeRedParaRutaLocal, el de B-10):
  - SIEMPRE, una raiz en una letra que esta maquina no tiene (como una unidad de red caida): corre en
    cada regresion. Un UNC de esta misma maquina (\\localhost\C$) no vale: el servidor lo reconoce
    como alias de la carpeta local (medido al escribir esta bateria).
  - con DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada, como test_letras_red y
    test_git_jaula), una raiz de verdad en la red con un consumidor dentro.

  N1 references sin allroots: el consumidor de otra raiz LOCAL esta en scope (lo de antes sigue);
     skippedRoots nombra la raiz de la letra ausente (y la de red) y la nota es LSP-057; el
     consumidor de la red NO esta en scope.
     ROJA contra el build sin el arreglo: sin skippedRoots (y el consumidor de red en scope).
  N2 references con allroots=true: sin skippedRoots ni nota; el consumidor de red, en scope.
  N3 preview de rename: SOLO el proyecto propio (RENAME-035): ni el consumidor de la otra raiz local ni
     skippedRoots, que no se ha buscado en ninguna.
  N4 preview de rename con los consumidores en SU project group (desde la 1.38, el alcance de un rename; hasta la
     1.37, allroots=true): el de la otra raiz y el de red, en scope, y sin recorrer ninguna raiz.
  N5 (con la red) una unidad EN la raiz de red: las de los otros discos no se miran, y se dice.
  N7 (con la red) crear un fichero nuevo donde hubo otro con ese nombre: Windows contesta un instante que ya esta, y se
     negaba por "otro proceso" (medido el 22-dic-2026; la 1.36.2, no). Y borrada por delphi_delete, siempre.
  N6 la tercera puerta: delphi_designer set prop=Name sobre la raiz de un form (RenombraRaiz, sin
     grupo): aplicado, y lo mismo que N3, dicho UNA vez (la clase y la variable pasan cada una
     por el rename).

Uso:  python tests/test_raices_de_red_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import shutil
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: R2, las raices de red de una unidad local'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('raices-de-red-135')
LOCAL = os.path.join(BASE, 'local')
OTRA = os.path.join(BASE, 'otra')
for d in (LOCAL, OTRA):
    os.makedirs(d)

# una raiz en una letra que esta maquina no tiene
AUSENTE = next((c + ':\\r2-ausente' for c in 'ZYXWVUTSRQPONMLKJIHGFE' if not os.path.exists(c + ':\\')), '')
NETDIR = os.environ.get('DELPHI_MCP_TEST_NETDIR', '').strip().rstrip('\\')
RED = os.path.join(NETDIR, 'raices_de_red_135_%d' % os.getpid()) if NETDIR and os.path.isdir(NETDIR) else ''
if RED:
    os.makedirs(RED)
else:
    print('NOTA: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide el '
          'consumidor en una raiz de red de verdad (N1-N4 lo miden con la letra ausente; N5 no corre)')
if not AUSENTE:
    print('NOTA: esta maquina tiene todas las letras de E a Z: no hay raiz en una letra ausente')
if not AUSENTE and not RED:
    mc.borra(BASE)
    mc.fin(TITULO, sin_checks='ni letra ausente ni DELPHI_MCP_TEST_NETDIR: no hay raiz no local en la que medir R2')
    raise SystemExit(0)

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
RAICES = [LOCAL, OTRA] + ([AUSENTE] if AUSENTE else []) + ([RED] if RED else [])
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': ';'.join(RAICES)}), nombre='r2', t=600)
NO_LOCALES = [r for r in (AUSENTE, RED) if r]

FUENTE = ('unit UCuenta;\r\n\r\ninterface\r\n\r\nfunction Suma(A, B: Integer): Integer;\r\n\r\n'
          'implementation\r\n\r\nfunction Suma(A, B: Integer): Integer;\r\nbegin\r\n'
          '  Result := A + B;\r\nend;\r\n\r\nend.\r\n')
FUENTE_RED = FUENTE.replace('UCuenta', 'URed').replace('Suma', 'Resta').replace('A + B', 'A - B')


def crea(kind, nombre, carpeta, **extra):
    a = {'kind': kind, 'name': nombre, 'dir': carpeta}
    a.update(extra)
    return srv.call('delphi_create', a)


def en_scope(j, carpeta):
    """La carpeta (por su nombre) esta en el scope de la respuesta (rutas enmascaradas)."""
    fin = '\\' + carpeta.lower()
    return any(str(s).rstrip('\\').lower().endswith(fin) for s in j.get('scope', []))


def saltadas_son_las_no_locales(j):
    """skippedRoots nombra, por su ultima carpeta, las raices no locales y nada mas."""
    vistas = sorted(str(s).rstrip('\\').lower().rsplit('\\', 1)[-1] for s in j.get('skippedRoots', []))
    return vistas == sorted(r.rstrip('\\').lower().rsplit('\\', 1)[-1] for r in NO_LOCALES)


try:
    # la unidad, en una raiz local; dos consumidores que la tienen en su search path: uno en otra raiz
    # LOCAL y otro (con la red) en la de RED
    P = os.path.join(LOCAL, 'P')
    r = crea('project-console', 'P', P)
    check('fixture: el proyecto de la unidad (delphi_create)', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
    unidad = os.path.join(P, 'UCuenta.pas')
    r = crea('unit', 'UCuenta', P, project=os.path.join(P, 'P.dpr'), content=FUENTE)
    check('fixture: la unidad UCuenta', os.path.isfile(unidad) and not mc.fallo(r), r[:200])
    consumidores = [('CLocal', os.path.join(OTRA, 'CLocal'))] + ([('CRed', os.path.join(RED, 'CRed'))] if RED else [])
    for nombre, carpeta in consumidores:
        r = crea('project-console', nombre, carpeta)
        check('fixture: el consumidor %s (delphi_create)' % nombre,
              mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
        r = srv.call('delphi_config', {'project': os.path.join(carpeta, nombre + '.dproj'),
                                       'command': 'add-searchpath', 'path': P})
        check('fixture: %s compila contra la carpeta de la unidad (add-searchpath)' % nombre,
              not mc.fallo(r), r[:300])

    pos = {'path': unidad, 'line': 4, 'character': 9}

    r = srv.call('delphi_references', pos)
    j = mc.como_json(r)
    check('N1 references: responde (identifier Suma)', j.get('identifier') == 'Suma', r[:300])
    check('N1 ...el consumidor de la otra raiz LOCAL, mirado (scope)', en_scope(j, 'CLocal'), j.get('scope'))
    check('N1 ...skippedRoots nombra las raices no locales (%d)' % len(NO_LOCALES),
          saltadas_son_las_no_locales(j), j.get('skippedRoots'))
    check('N1 ...y la nota es LSP-057', mc.es(j.get('skippedRootsNote', ''), 'SN_REFS_RAICES_DE_RED_FMT'),
          j.get('skippedRootsNote'))
    if RED:
        check('N1 ...el consumidor de la raiz de RED, no', not en_scope(j, 'CRed'), j.get('scope'))

    r = srv.call('delphi_references', dict(pos, allroots=True))
    j = mc.como_json(r)
    check('N2 references allroots=true: sin skippedRoots ni nota',
          j.get('identifier') == 'Suma' and 'skippedRoots' not in j and not mc.es(r, 'SN_REFS_RAICES_DE_RED_FMT'), r[:300])
    check('N2 ...el consumidor local, mirado', en_scope(j, 'CLocal'), j.get('scope'))
    if RED:
        check('N2 ...y el de la raiz de RED tambien', en_scope(j, 'CRed'), j.get('scope'))

    r = srv.call('delphi_rename_symbol', dict(pos, newname='Sumar'))
    j = mc.como_json(r)
    check('N3 rename preview: aplicable, y dice que solo el proyecto propio (RENAME-035)',
          mc.es(r, 'SN_RENAME_SOLO_SU_PROYECTO') and j.get('applicable') is True, r[:400])
    check('N3 ...sin buscar en las demas raices: ni skippedRoots ni el consumidor local',
          'skippedRoots' not in j and not en_scope(j, 'CLocal'), (j.get('skippedRoots'), j.get('scope')))
    if RED:
        check('N3 ...el de la red, no', not en_scope(j, 'CRed'), j.get('scope'))

    # los consumidores, en el project group del proyecto de la unidad: es el alcance de un rename (y solo para este
    # caso: N6 mide el de un proyecto suelto)
    grupo = os.path.join(P, 'ConLosQueLaUsan.groupproj')
    rg = mc.agrupa(srv.call, grupo, [os.path.join(P, 'P.dproj')] + [os.path.join(c, n + '.dproj') for n, c in consumidores])
    check('fixture: el proyecto y sus consumidores, en un project group', not mc.fallo(rg), rg[:300])
    r = srv.call('delphi_rename_symbol', dict(pos, newname='Sumar'))
    j = mc.como_json(r)
    check('N4 rename preview con los consumidores en su grupo: aplicable, con el de la otra raiz mirado, y sin recorrer '
          'ninguna raiz (ni skippedRoots ni LSP-057)', j.get('applicable') is True and en_scope(j, 'CLocal')
          and not mc.es(r, 'SN_REFS_RAICES_DE_RED_FMT') and 'skippedRoots' not in j, r[:400])
    if RED:
        check('N4 ...el consumidor de red, mirado', en_scope(j, 'CRed'), j.get('scope'))
    os.remove(grupo)

    if RED:
        # una unidad de la raiz de red: la misma regla, desde el otro lado
        CR = os.path.join(RED, 'CRed')
        r = crea('unit', 'URed', CR, project=os.path.join(CR, 'CRed.dpr'), content=FUENTE_RED)
        check('fixture: la unidad URed en la raiz de red', not mc.fallo(r), r[:200])
        r = srv.call('delphi_references', {'path': os.path.join(CR, 'URed.pas'), 'line': 4, 'character': 9})
        j = mc.como_json(r)
        check('N5 references de una unidad de RED: responde (identifier Resta)',
              j.get('identifier') == 'Resta', r[:300])
        fuera = str(j.get('skippedRoots'))
        check('N5 ...skippedRoots nombra las de los otros discos, y no la suya',
              all(os.path.basename(x) in fuera for x in RAICES if x != RED) and os.path.basename(RED) not in fuera, fuera)

        # N7: crear una unidad donde hubo otra, en un proyecto recien creado en una carpeta que se borro entera. Borrada
        # por DELPHI_DELETE (lo que hace un agente), siempre; borrada por OTRO proceso, nunca se le culpa a "otro
        # proceso" de lo nuestro (SYS-047). Ahi Windows se contradice solo - isdir True y lstat "no existe" en dos
        # lineas seguidas, un proyecto "que ya esta" 11 s despues de borrarlo -, tambien con la 1.36.2 (4 de 12, medido
        # el 22-dic-2026): esa vuelta no mide lo nuestro y se repite
        negadas, de_windows, medidas = [], [], 0
        d = os.path.join(RED, 'Vuelve', 'Ev')
        for k in range(15):
            if medidas == 5:
                break
            crea('project-console', 'Ev', d)
            r = crea('unit', 'UComun', d, project=os.path.join(d, 'Ev.dproj'), content=FUENTE.replace('UCuenta', 'UComun'))
            if mc.es(r, 'SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT'):
                negadas.append(r[:200])
            if mc.es(r, 'SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT') or not mc.fallo(r):
                medidas += 1
            else:
                de_windows.append(r[:200])
            shutil.rmtree(os.path.dirname(d), ignore_errors=True)
        if de_windows:
            print('NOTA: N7 %d vuelta(s) repetidas: Windows no veia en la red lo recien creado o veia lo recien borrado: %s'
                  % (len(de_windows), de_windows[0]))
        # (en un mal rato de la red, 13 de 15 vueltas eran de Windows: las que se pudieron medir valen, y se dice cuantas)
        if medidas < 5:
            print('NOTA: N7 solo se midieron %d de 5 vueltas: en las demas Windows se contradecia' % medidas)
        check('N7 delphi_create de una unidad en la red donde hubo otra: nunca culpa a otro proceso (ROJO contra la segunda '
              'candidata de la 1.37: SYS-047, casi siempre)', medidas > 0 and not negadas, (medidas, negadas[:1], de_windows[:1]))
        fallidas = []
        d = os.path.join(RED, 'PorTool', 'Ev')
        for k in range(5):
            crea('project-console', 'Ev', d)
            r = crea('unit', 'UComun', d, project=os.path.join(d, 'Ev.dproj'), content=FUENTE.replace('UCuenta', 'UComun'))
            if mc.fallo(r):
                fallidas.append(r[:200])
            srv.call('delphi_delete', {'path': os.path.dirname(d)}, t=300)
        check('N7 ...borrada con delphi_delete y creada otra vez: 5 de 5', not fallidas, (len(fallidas), fallidas[:1]))

    # la raiz de un form, por el disenador: su clase y su variable, dos pasadas del rename
    r = crea('form-vcl', 'UVenta', P, formname='Venta', project=os.path.join(P, 'P.dpr'))
    check('fixture: el form UVenta (Venta)', not mc.fallo(r), r[:200])
    r = srv.call('delphi_designer', {'command': 'set', 'path': os.path.join(P, 'UVenta.dfm'), 'component': 'Venta',
                                     'prop': 'Name', 'value': 'Ventas'}, t=300)
    j = mc.como_json(r)
    check('N6 designer set prop=Name sobre la raiz: aplicado', j.get('applied') is True, r[:600])
    aviso = '[%s]' % mc.id_de('SN_RENAME_SOLO_APLICADO')
    check('N6 ...sin skippedRoots, y el aviso una sola vez (clase y variable pasan las dos por el rename)',
          'skippedRoots' not in j and r.count(aviso) == 1, (j.get('skippedRoots'), r.count(aviso)))
finally:
    srv.cierra()
    mc.borra(BASE)
    if RED:
        mc.borra(RED, fuera='la carpeta que esta bateria crea en el NAS')

mc.fin(TITULO)
