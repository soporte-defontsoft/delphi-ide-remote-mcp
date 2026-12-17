"""1.35 (revisor de baterias): el proyecto de una unidad con candidatos en ramas HERMANAS, y su huella.

R1 de la 1.35: buscar el proyecto de una unidad (BuscaDproj) subia nivel a nivel y en cada uno recorria OTRA VEZ las
carpetas de debajo, ya recorridas y con sus .dproj ya juzgados; ahora cada nivel se salta la carpeta del nivel
anterior. Lo que eso no puede romper, medido por el proyecto con el que se lintea (delphi_diagnostics, "project"):

  R1 una unidad en comun\\ y dos proyectos en ramas hermanas, el primero que se recorre (a_proj) no la lista y el
     segundo (z_otra) si: se elige z_otra
  R2 la misma, un nivel mas abajo (comun\\sub\\): el nivel de comun\\ se salta sub\\ (ya recorrida) y el de la raiz se
     salta comun\\; sigue eligiendose z_otra
  R3 la huella vigila lo recorrido: z_otra deja de listarla y a_proj la lista -> se elige a_proj, no lo guardado
"""
import atexit
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('proyecto_ramas_135')
atexit.register(mc.borra, BASE)  # tambien si algo lanza a mitad (revisor de la 1.35)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))


def unidad(nombre):
    return 'unit %s;\n\ninterface\n\nimplementation\n\nend.\n' % nombre


def proyecto(srv, pas):
    """El "project" con el que se lintea pas (un lint lento contesta "en curso": la misma llamada lo recoge)."""
    for _ in range(6):
        r = srv.call('delphi_diagnostics', {'path': pas}, t=240)
        if '"in-progress"' not in r and 'in progress' not in r:
            break
    return os.path.basename(str((mc.como_json(r) or {}).get('project', ''))), r


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='proyecto-ramas-135', t=300)
try:
    for nombre in ('a_proj', 'z_otra'):
        srv.call('delphi_create', {'kind': 'project-console', 'name': nombre.split('_')[1].capitalize(),
                                   'dir': os.path.join(JAIL, nombre)}, t=120)
    DPR_A = os.path.join(JAIL, 'a_proj', 'Proj.dpr')
    DPR_Z = os.path.join(JAIL, 'z_otra', 'Otra.dpr')
    COMUN = os.path.join(JAIL, 'comun')
    srv.call('delphi_create', {'kind': 'unit', 'name': 'UComun', 'dir': COMUN, 'content': unidad('UComun')}, t=120)
    srv.call('delphi_create', {'kind': 'unit', 'name': 'UHonda', 'dir': os.path.join(COMUN, 'sub'),
                               'content': unidad('UHonda')}, t=120)
    U1 = os.path.join(COMUN, 'UComun.pas')
    U2 = os.path.join(COMUN, 'sub', 'UHonda.pas')
    for u in (U1, U2):
        srv.call('delphi_config', {'command': 'add-unit', 'project': DPR_Z, 'path': u}, t=120)
    check('fixture: dos proyectos en ramas hermanas y las unidades de comun\\ en el de z_otra',
          os.path.exists(DPR_A) and 'UComun' in mc.lee(DPR_Z) and 'UHonda' in mc.lee(DPR_Z), mc.lee(DPR_Z)[:300])

    # R1
    p, r = proyecto(srv, U1)
    check('R1 candidatos en ramas hermanas, el primero no la lista: se elige el que la lista (Otra.dproj)',
          p == 'Otra.dproj', r[:400])

    # R2
    p, r = proyecto(srv, U2)
    check('R2 un nivel mas abajo (cada nivel se salta el de debajo, ya recorrido): sigue Otra.dproj',
          p == 'Otra.dproj', r[:400])

    # R3
    srv.call('delphi_config', {'command': 'remove-unit', 'project': DPR_Z, 'path': U1}, t=120)
    srv.call('delphi_config', {'command': 'add-unit', 'project': DPR_A, 'path': U1}, t=120)
    p, r = proyecto(srv, U1)
    check('R3 la huella vigila lo recorrido: Otra deja de listarla y Proj la lista -> Proj.dproj, no lo guardado',
          p == 'Proj.dproj' and 'UComun' not in mc.lee(DPR_Z), (r[:400], mc.lee(DPR_Z)[:300]))
finally:
    srv.cierra()

mc.fin('1.35: el proyecto de una unidad con candidatos en ramas hermanas')
