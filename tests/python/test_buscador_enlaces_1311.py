# -*- coding: utf-8 -*-
"""Quien busca los proyectos que listan una unidad vuelve a cruzar los enlaces que se LEEN (K5, 1.31.1).

En la 1.30 los sitios donde se buscaba (SitiosDeProyectos) eran cada carpeta de la subida y sus subcarpetas que la
puerta de lectura dejaba leer: un junction de la jaula entraba. La 1.31.0 paso esa busqueda por EL recorredor de la
mudanza (Lsp.Mudanzas.FicherosBajo), que no cruza un enlace nunca -tampoco si la raiz del recorrido lo es- porque la
mudanza ESCRIBE. Quien solo lee (ProyectosDeLaSubida: ProjectsUsingUnit y WorkspacePackagesWithUnit) cruza ahora un
enlace si lo de detras se lee (EnlaceLegible, la regla de quien recorre un arbol), con los ciclos cortados por la ruta
real; la mudanza y fix-references siguen sin cruzar ninguno.

  E1 (guarda) insert de un frame del proyecto en un form nombrado por su ruta real: entra
  E2 insert del frame en un form alcanzado por un junction de la jaula: la carpeta del form ES el enlace y el .dpr
     esta a su lado; el frame solo lo encuentra el .dpr (FrameDelProyecto), y el form queda escrito. ROJO contra 1.31.0
  E3 la sugerencia de paquetes de un build (W1033): el .dpk detras de un junction de la jaula se sugiere. ROJO contra
     1.31.0
  M1 (control) ...y el de detras de un junction a FUERA de las raices ni se sugiere ni se nombra (medida M1)
  C1 un junction que vuelve a la raiz del recorrido no se recorre: el .dpk sale por su enlace, no por el ciclo
  M2 (guarda) la mudanza, que ESCRIBE, sigue sin cruzar un junction de la jaula: la nota de un move no nombra el
     .dpr de detras que lista la unidad movida, y ese .dpr queda byte a byte
  V  la victima de fuera, intacta

Uso:  python tests/python/test_buscador_enlaces_1311.py [ruta-a-DelphiLspMcp.exe]
"""
import ctypes
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('buscador_enlaces_1311')
MINE = os.path.join(BASE, 'mio')         # la raiz donde trabaja el agente
OTRA = os.path.join(BASE, 'otra')        # otra raiz de la sesion: lo de detras de los junctions de la jaula
VICTIMA = os.path.join(BASE, 'victima')  # junto a las raices, NO dentro
for d in (MINE, OTRA, VICTIMA):
    os.makedirs(d)


def escribe(ruta, texto, bom=False):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8-sig' if bom else 'utf-8', newline='') as f:
        f.write(texto.replace('\n', '\r\n'))


def lee(*partes):
    return open(os.path.join(*partes), encoding='utf-8-sig').read()


# la victima: un .dpk que contiene UComun
escribe(os.path.join(VICTIMA, 'PkgVictima.dpk'),
        "package PkgVictima;\nrequires\n  rtl;\ncontains\n  UComun in 'UComun.pas';\nend.\n")
ANTES = {n: open(os.path.join(VICTIMA, n), 'rb').read() for n in os.listdir(VICTIMA)}

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': MINE + ';' + OTRA}), nombre='buscador-enlaces', t=400)
enlaces = []


def enlace(link, target):
    ok = mc.junction(link, target)
    if ok:
        enlaces.append(link)
    return ok


def crea(**a):
    return srv.call('delphi_create', a, t=120)


def copia_por(enl):
    """Windows, sin servidor: un fichero copiado por el junction enl."""
    a, b = os.path.join(enl, 'sonda_a.txt'), os.path.join(enl, 'sonda_b.txt')
    try:
        open(a, 'w').close()
        return bool(ctypes.windll.kernel32.CopyFileW(a, b, True))
    except OSError:
        return False
    finally:
        for f in (a, b):
            if os.path.exists(f):
                os.remove(f)


try:
    # ---- E1/E2: el frame que solo conoce el .dpr, desde un form alcanzado por un junction
    APP = os.path.join(OTRA, 'app')
    r = crea(kind='project-vcl', name='App', dir=APP)
    check('fixture: proyecto VCL en la otra raiz', not mc.fallo(r), r[:200])
    DPROJ = os.path.join(APP, 'App.dproj')
    r = crea(kind='frame-vcl', name='UFr', project=DPROJ, formname='Frame1', dir='frames')
    check('fixture: un frame en su subcarpeta', not mc.fallo(r), r[:200])
    r = crea(kind='form-vcl', name='UReal', project=DPROJ, formname='FormReal')
    check('fixture: un form junto al .dpr', not mc.fallo(r), r[:200])
    r = crea(kind='form-vcl', name='UEnlace', project=DPROJ, formname='FormEnlace')
    check('fixture: otro form junto al .dpr', not mc.fallo(r), r[:200])
    ENL = os.path.join(MINE, 'enlace')
    check('fixture: junction de la jaula (mio\\enlace) a la carpeta del proyecto', enlace(ENL, APP))
    # el insert necesita la tabla VCL del disenador, y la cache de las baterias empieza vacia (run_all la barre):
    # sin esperarla, E1 caia en DSGN-051 cuando ninguna bateria anterior la habia dejado hecha (medido el
    # 8-dic-2026 con la cache vacia: la tabla acabo a los ~32 s, la espera del servidor es de 30)
    r = mc.espera_info(srv.call, {'command': 'info', 'classname': 'TButton'})
    check('fixture: la tabla VCL del disenador, lista', mc.tabla_lista(r), r[:200])

    r = srv.call('delphi_designer', {'command': 'insert', 'path': os.path.join(APP, 'UReal.dfm'),
                                     'classname': 'TFrame1'}, t=240)
    check('E1 (guarda) insert del frame en un form por su ruta real: entra',
          not mc.fallo(r) and 'inline Frame11: TFrame1' in lee(APP, 'UReal.dfm'), r[:400])
    r = srv.call('delphi_designer', {'command': 'insert', 'path': os.path.join(ENL, 'UEnlace.dfm'),
                                     'classname': 'TFrame1'}, t=240)
    # la clase del frame la da el .dpr de al lado (FrameDelProyecto) y no sale DSGN-015; y el form queda ESCRITO por
    # el junction. "Este archivo ya existe" (SYS-006) salia aqui desde la 1.34 y se tomaba por un limite del servidor:
    # es de Windows. A lo que cuelga de la aplicacion de escritorio de Claude (un paquete MSIX), CopyFile por un
    # junction de dentro de AppData le contesta ERROR_FILE_EXISTS de un destino que no existe; el mismo guion, lanzado
    # desde fuera de ella, copia (M06 de la auditoria de la 1.37, medido el 23-dic-2026). Donde Windows no copia no se
    # mide, y se dice
    if copia_por(ENL):
        check('E2 insert del frame en un form alcanzado por un junction de la jaula: el .dpr de al lado lo encuentra '
              '(sin DSGN-015: ROJO contra 1.31.0) y el form queda escrito',
              not mc.fallo(r) and 'inline Frame11: TFrame1' in lee(APP, 'UEnlace.dfm'), r[:400])
    else:
        check('E2 insert del frame en un form alcanzado por un junction de la jaula: el .dpr de al lado lo encuentra, '
              'sin DSGN-015 (ROJO contra 1.31.0)', mc.es(r, 'SR_SYS_TOOL_FAILED_FMT'), r[:400])
        print('NOTA: E2 no mide que el form se escriba por el junction: aqui Windows no deja ni copiar un fichero por el '
              '(TEMP dentro de AppData y un proceso de la aplicacion de escritorio)')

    # ---- E3/M1/C1: la sugerencia de paquetes de un build (WorkspacePackagesWithUnit)
    PKA = os.path.join(MINE, 'pkgA')
    r = crea(kind='project-package', dir=PKA, name='PkgA')
    check('fixture: paquete A creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
    COMUN = os.path.join(MINE, 'comun')
    escribe(os.path.join(COMUN, 'UComun.pas'),
            "unit UComun;\ninterface\nfunction Comun: Integer;\nimplementation\n"
            "function Comun: Integer;\nbegin\n  Result := 1;\nend;\nend.\n")
    r = crea(kind='unit', name='UA', project=os.path.join(PKA, 'PkgA.dpk'),
             content="unit UA;\r\n\r\ninterface\r\n\r\nuses\r\n  UComun;\r\n\r\n"
                     "function A: Integer;\r\n\r\nimplementation\r\n\r\n"
                     "function A: Integer;\r\nbegin\r\n  Result := Comun;\r\nend;\r\n\r\nend.\r\n")
    check('fixture: la unit A usa UComun', mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT'), r[:200])
    r = srv.call('delphi_config', {'project': os.path.join(PKA, 'PkgA.dproj'), 'command': 'add-searchpath',
                                   'path': COMUN})
    check('fixture: search path a comun', mc.abre(r, 'SN_CONFIG_PATH_ADDED_FMT'), r[:200])
    # el .dpk que contiene UComun, en la OTRA raiz: solo se llega a el desde mio por un junction
    escribe(os.path.join(OTRA, 'pkgs', 'PkgB.dpk'),
            "package PkgB;\nrequires\n  rtl;\ncontains\n  UComun in 'UComun.pas';\nend.\n", bom=True)
    check('fixture: junction de la jaula (mio\\enlaceB) a la carpeta del .dpk de la otra raiz',
          enlace(os.path.join(MINE, 'enlaceB'), os.path.join(OTRA, 'pkgs')))
    check('fixture: junction (mio\\enlaceV) a la victima de fuera', enlace(os.path.join(MINE, 'enlaceV'), VICTIMA))
    check('fixture: junction (mio\\ciclo) a la propia raiz', enlace(os.path.join(MINE, 'ciclo'), MINE))
    r = srv.call('delphi_build', {'project': os.path.join(PKA, 'PkgA.dproj'), 'config': 'Debug',
                                  'target': 'Build'}, 600)
    j = mc.como_json(r)
    sug = j.get('requiresSuggested') or []
    nota = j.get('requiresWorkspaceNote') or ''
    check('fixture: UComun entra implicita (W1033)', 'UComun' in (j.get('implicitImports') or []), r[:400])
    check('E3 el .dpk detras de un junction de la jaula se sugiere (ROJO contra 1.31.0)', 'PkgB' in sug, (sug, nota))
    check('M1 (control) el de detras de un junction a fuera ni se sugiere ni se nombra',
          'PkgVictima' not in r, r[:500])
    check('C1 el junction que vuelve a la raiz no se recorre: PkgB sale una vez, por su enlace y no por el ciclo',
          nota.count('PkgB.dpk') == 1 and 'enlaceB' in nota and 'ciclo' not in nota, nota)

    # ---- M2: la mudanza (FicherosBajo con ceNoCruza) no cruza el junction aunque lo de detras se lea
    escribe(os.path.join(MINE, 'mov', 'UMov.pas'), "unit UMov;\ninterface\nimplementation\nend.\n")
    LADO = os.path.join(OTRA, 'lado', 'Lado.dpr')
    escribe(LADO, "program Lado;\nuses\n  UMov in '..\\..\\mio\\mov\\UMov.pas';\nbegin\nend.\n")
    lado_antes = open(LADO, 'rb').read()
    check('fixture: junction de la jaula (mio\\enlaceL) a la carpeta de un .dpr que lista mio\\mov\\UMov.pas',
          enlace(os.path.join(MINE, 'enlaceL'), os.path.join(OTRA, 'lado')))
    r = srv.call('delphi_move', {'path': os.path.join(MINE, 'mov', 'UMov.pas'),
                                 'dest': os.path.join(MINE, 'mov', 'UMov2.pas')}, t=120)
    check('M2 (guarda) la mudanza sigue sin cruzar un junction: movida, la nota no nombra Lado.dpr y el .dpr igual',
          mc.abre(r, 'SK_MOVE_MOVIDO_FMT') and 'Lado.dpr' not in r and open(LADO, 'rb').read() == lado_antes, r[:500])
finally:
    srv.cierra()

check('V la victima de fuera, intacta: sus ficheros y sus bytes',
      sorted(os.listdir(VICTIMA)) == sorted(ANTES) and
      all(open(os.path.join(VICTIMA, n), 'rb').read() == b for n, b in ANTES.items()), sorted(os.listdir(VICTIMA)))
# los enlaces primero: el borrado de la carpeta no debe entrar por ellos
for l in enlaces:
    if os.path.isjunction(l):
        os.rmdir(l)
mc.borra(BASE)
mc.fin('K5: quien busca los proyectos de una unidad cruza los enlaces que se leen')
