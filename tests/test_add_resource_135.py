# -*- coding: utf-8 -*-
"""W24 de la 1.35: delphi_config add-resource / remove-resource, el Resources and Images del IDE.

El juez es el IDE, medido el 18-dic-2026 con dos guardados de David (test-mcp-server\\vivo135res y su gemela que lo
quita): al ANADIR datos.txt, en el .dpr '{$R *.dres}' y una linea en blanco tras 'program X;' y la suya; en el .dproj su
RcItem detras de las DCCReference y un DeployFile del fichero (ProjectFile, .\\) en la configuracion y la plataforma
activas. Al QUITAR el ultimo: se van el RcItem y su DeployFile, y la linea de la directiva queda VACIA (el IDE no la
borra). Los bloques del IDE van aqui literales.

  A1 add-resource path=datos.txt: CFG-167, el .dpr y el RcItem como los escribio el IDE (ROJO contra b3855afd: el
     comando no existe)
  A2 ...y su DeployFile, el del IDE (LocalName, Configuration, Class ProjectFile; Platform con RemoteDir .\\ y Overwrite)
  A3 el build lo mete en el exe: el contenido del fichero esta dentro
  A4 otra vez: CFG-168, nada cambia
  A5 un segundo (name=Otro): su RcItem detras del primero, la directiva no se repite
  A6 nombres malos: name con espacio, value con espacio (CFG-171), name ya usado (CFG-172); nada cambia
  A7 remove-resource del segundo: CFG-169, el primero sigue y la directiva tambien
  A8 remove-resource del ultimo: se van su RcItem y su DeployFile y la linea de la directiva queda VACIA, como el IDE
  A9 otra vez: CFG-170
  A10 (ronda 7) un .dproj en LF se queda en LF tras add-resource (ROJO: su DeployFile en CRLF)
  A11 (1.38) un fichero de una subcarpeta y uno de FUERA de la carpeta del proyecto (..\\): el build los mete en el exe
  A12 (1.38, con DELPHI_MCP_TEST_NETDIR, una carpeta de una unidad de red) alli cgrc no abre una ruta que sube: el
      build falla, y add-resource lo dice (CFG-179; ROJO en la 1.37: solo CFG-167, "msbuild lo compila"); el de la
      subcarpeta si se compila, y no lleva la nota

Uso:  python tests/test_add_resource_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os, re, sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('add_resource_135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
NETDIR = os.environ.get('DELPHI_MCP_TEST_NETDIR', '').strip().rstrip('\\')
RED = os.path.join(NETDIR, 'add_resource_135_%d' % os.getpid()) if NETDIR and os.path.isdir(NETDIR) else ''
if RED:
    os.makedirs(RED)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': ';'.join(x for x in (JAIL, RED) if x)}), nombre='res135', t=300)
NOMBRE = 'ConRecurso'
P = os.path.join(JAIL, NOMBRE)
DPR = os.path.join(P, NOMBRE + '.dpr')
DPROJ = os.path.join(P, NOMBRE + '.dproj')
DATOS = 'CONTENIDODEW24'

# los bloques del IDE (vivo135res, guardado por David el 18-dic)
RCITEM_IDE = ('        <RcItem Include="datos.txt">\r\n'
              '            <ContainerId>ResourceItem</ContainerId>\r\n'
              '            <ResourceType>RCDATA</ResourceType>\r\n'
              '            <ResourceId>Resource_1</ResourceId>\r\n'
              '        </RcItem>\r\n')


def cfg(**a):
    a.setdefault('project', DPROJ)
    return srv.call('delphi_config', a, t=120)


def lee(f):
    return open(f, encoding='utf-8-sig', newline='').read()


def deployfile_de(x, local):
    """El DeployFile de un LocalName en el .dproj (su bloque) o ''."""
    m = re.search(r'<DeployFile LocalName="%s"[^>]*>.*?</DeployFile>' % re.escape(local), x, re.S)
    return m.group(0) if m else ''


try:
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': NOMBRE, 'dir': P}, t=120)
    check('(preparacion) el proyecto', not mc.fallo(r), r[:200])
    open(os.path.join(P, 'datos.txt'), 'w', newline='').write(DATOS + '\r\n')
    open(os.path.join(P, 'otro.bin'), 'wb').write(b'OTROW24\x00\x01')
    activa = mc.como_json(cfg(command='view')) or {}
    cfg_act, plat_act = activa.get('defaultConfig', 'Debug'), activa.get('defaultPlatform', 'Win32')

    r = cfg(command='add-resource', path='datos.txt')
    dpr, x = lee(DPR), lee(DPROJ)
    check('A1 add-resource: CFG-167, {$R *.dres} y su blanca tras la cabecera y el RcItem del IDE detras de las '
          'unidades (ROJO contra b3855afd: el comando no existe)',
          mc.abre(r, 'SN_RECURSO_ADDED_FMT') and ('program %s;\r\n\r\n{$R *.dres}\r\n\r\n' % NOMBRE) in dpr and
          RCITEM_IDE in x and x.rfind('</DCCReference>') < x.find('<RcItem ') < x.find('<BuildConfiguration'),
          (r[:300], dpr[:120], x[x.find('<RcItem'):x.find('<RcItem') + 300]))
    df = deployfile_de(x, 'datos.txt')
    check('A2 ...y su DeployFile, el del IDE: ProjectFile en %s/%s, RemoteDir .\\ y Overwrite, sin RemoteName'
          % (cfg_act, plat_act),
          ('Configuration="%s" Class="ProjectFile"' % cfg_act) in df and ('<Platform Name="%s">' % plat_act) in df and
          '<RemoteDir>.\\</RemoteDir>' in df and '<Overwrite>true</Overwrite>' in df and 'RemoteName' not in df, df)

    b = mc.como_json(srv.call('delphi_build', {'project': DPROJ}, t=300)) or {}
    exe = mc.real(b.get('output', ''))
    check('A3 el build lo mete en el exe', b.get('success') is True and os.path.isfile(exe) and
          DATOS.encode() in open(exe, 'rb').read(), (b.get('success'), b.get('errors')))

    antes = (lee(DPR), lee(DPROJ))
    r = cfg(command='add-resource', path='datos.txt')
    check('A4 otra vez: CFG-168 y nada cambia', mc.abre(r, 'SN_RECURSO_PRESENT_FMT') and (lee(DPR), lee(DPROJ)) == antes,
          r[:200])

    r = cfg(command='add-resource', path='otro.bin', name='Otro')
    dpr, x = lee(DPR), lee(DPROJ)
    check('A5 un segundo (name=Otro): su RcItem detras del primero y la directiva una sola vez',
          mc.abre(r, 'SN_RECURSO_ADDED_FMT') and x.find('<ResourceId>Resource_1') < x.find('<ResourceId>Otro') and
          dpr.count('{$R *.dres}') == 1, (r[:200], dpr.count('{$R *.dres}')))

    antes = (lee(DPR), lee(DPROJ))
    malos = [cfg(command='add-resource', path='otro.bin', name='mal nombre'),
             cfg(command='add-resource', path='datos.txt', value='RC DATA', name='Otra'),
             cfg(command='add-resource', path='UMain.pas', name='Resource_1')]
    check('A6 nombres malos: CFG-171, CFG-171, CFG-172, y nada cambia',
          mc.abre(malos[0], 'SR_RECURSO_NO_ES_NOMBRE_FMT') and mc.abre(malos[1], 'SR_RECURSO_NO_ES_NOMBRE_FMT') and
          mc.abre(malos[2], 'SR_RECURSO_ID_USADO_FMT') and (lee(DPR), lee(DPROJ)) == antes, [m[:160] for m in malos])

    r = cfg(command='remove-resource', path='otro.bin')
    dpr, x = lee(DPR), lee(DPROJ)
    check('A7 remove-resource del segundo: CFG-169, el primero y la directiva siguen',
          mc.abre(r, 'SN_RECURSO_REMOVED_FMT') and 'otro.bin' not in x and RCITEM_IDE in x and '{$R *.dres}' in dpr,
          r[:200])

    r = cfg(command='remove-resource', path='datos.txt')
    dpr, x = lee(DPR), lee(DPROJ)
    check('A8 remove-resource del ultimo: sin RcItem ni su DeployFile, y la linea de la directiva VACIA como la deja '
          'el IDE', mc.abre(r, 'SN_RECURSO_REMOVED_FMT') and '<RcItem' not in x and not deployfile_de(x, 'datos.txt')
          and ('program %s;\r\n\r\n\r\n\r\n' % NOMBRE) in dpr and '*.dres' not in dpr, (r[:200], dpr[:80]))

    r = cfg(command='remove-resource', path='datos.txt')
    check('A9 otra vez: CFG-170', mc.abre(r, 'SN_RECURSO_ABSENT_FMT'), r[:200])

    # A10 (ronda 7, revisor del paisaje B): un .dproj en LF se queda en LF (su DeployFile se compone en CRLF y se
    # guardaba sin el salto del fichero)
    P2 = os.path.join(JAIL, 'EnLf')
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': 'EnLf', 'dir': P2}, t=120)
    D2 = os.path.join(P2, 'EnLf.dproj')
    x = lee(D2)
    open(D2, 'w', encoding='utf-8-sig', newline='').write(x.replace('\r\n', '\n'))
    open(os.path.join(P2, 'datos.txt'), 'w', newline='').write(DATOS + '\r\n')
    r = cfg(project=D2, command='add-resource', path='datos.txt')
    x = lee(D2)
    check('A10 un .dproj en LF se queda en LF tras add-resource (ROJO: el bloque del DeployFile en CRLF)',
          mc.abre(r, 'SN_RECURSO_ADDED_FMT') and '\r\n' not in x and deployfile_de(x, 'datos.txt'), (r[:200], x.count('\r\n')))

    def con_los_dos(raiz, donde):
        """Un proyecto en RAIZ con un recurso de una subcarpeta y otro de fuera: [(respuesta, exe)] de cada uno."""
        salen = []
        for n, trozo in (('Dentro', 'datos\\dentro.txt'), ('Fuera', '..\\%s_comunes\\fuera.txt' % donde)):
            p = os.path.join(raiz, donde + n)
            srv.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': p}, t=120)
            f = os.path.normpath(os.path.join(p, trozo))
            os.makedirs(os.path.dirname(f), exist_ok=True)
            mc.escribe_bytes(f, (DATOS + n).encode())
            d = os.path.join(p, n + '.dproj')
            r = cfg(project=d, command='add-resource', path=trozo)
            b = srv.call('delphi_build', {'project': d}, t=300)
            exe = mc.real((mc.como_json(b) or {}).get('output', '')) if (mc.como_json(b) or {}).get('success') else ''
            salen.append((r, bool(exe) and (DATOS + n).encode() in open(exe, 'rb').read(), b))
        return salen

    dentro, fuera = con_los_dos(JAIL, 'local')
    check('A11 un fichero de una subcarpeta y uno de fuera (..\\): los dos en el exe, sin nota',
          dentro[1] and fuera[1] and not mc.es(dentro[0] + fuera[0], 'SN_RECURSO_FUERA_POR_LA_RED_FMT'),
          (dentro[0][:200], fuera[0][:200], fuera[2][:300]))
    if RED:
        dentro, fuera = con_los_dos(RED, 'red')
        check('A12 por la red, el de la subcarpeta se compila y no lleva la nota',
              dentro[1] and not mc.es(dentro[0], 'SN_RECURSO_FUERA_POR_LA_RED_FMT'), (dentro[0][-300:], dentro[2][:300]))
        check('A12 ...y el de fuera no se compila, y add-resource lo dice (ROJO en la 1.37)',
              not fuera[1] and mc.es(fuera[0], 'SN_RECURSO_FUERA_POR_LA_RED_FMT'), (fuera[0][-400:], fuera[2][:400]))
    else:
        print('NOTA: sin DELPHI_MCP_TEST_NETDIR no se mide el recurso por la red (A12)')
finally:
    srv.cierra()
    if RED:
        mc.borra(RED, fuera='la carpeta que esta bateria crea en el NAS')
mc.borra(BASE)
mc.fin('1.35 (W24): add-resource y remove-resource, como Resources and Images del IDE')
