# -*- coding: utf-8 -*-
r"""Arreglos evidentes pequenos de la 1.23 (V15, V35, V16). Cada caso, medido en produccion
antes de arreglarlo (24-oct-2026):

  E1  V15: delphi_build target=Deploy de Win64 sin perfil en la llamada, el proyecto ni el
      IDE (este registro no tiene Default_Win64): BUILD-058 antes de msbuild, nada compilado
      y los perfiles que despliegan la plataforma. Con su manifiesto paraba en "Missing
      profile name" de msbuild (en Linux64, tras 41 s compilando)...
  E1b ...y sin manifiesto, en MSB4057 "The target Deploy does not exist", que no dice que
      falta un perfil
  E1c ...pero Windows con BT_BuildType=AppStore (el paquete de la Store) no pide perfil en el
      juez (_VerifyProfile de CodeGear.Profiles.Targets; CodeGear.Deployment.Targets incluso lo
      VACIA y empaqueta un MSIX en local): ni BUILD-058 ni la negativa de _VerifyProfile (David:
      "Win32 y 64 no necesitan profile?"; rojo contra r1222ay, que lo negaba). Lo que pase despues
      es el empaquetado (aqui, PAClient E0002 sin MakeAppxPath en el IDE), no la puerta
  E2  V35: un escritor del .dproj (add-searchpath) en un .dproj MIXTO (LF con una linea
      CRLF): lo que no toca, byte a byte, y lo nuevo con el dominante. Dejaba en CRLF la
      linea LF de delante del bloque insertado (PatchSaveConSuSalto pasaba lo nuevo al
      dominante solo si el fichero no tenia ningun CRLF)
  E3  V16 (Hermes, 22-oct): el .res de version, uno para las plataformas que comparten
      carpeta: un Build de Linux64 lo deja sin recursos (32 bytes) y lo dice, BUILD-059,
      una vez; un Make de Win64 no lo rehace (el exe sin icono ni version) y lo dice,
      BUILD-060; un Build lo rehace y calla. Callaba
  E4  V21 (25-oct): un move de una carpeta con su papelera dentro: la papelera viaja con
      ella (el move es un renombre) y la copia de seguridad del move no la duplica. Salia
      una papelera DENTRO de la papelera, con las copias de la carpeta otra vez

Mutante: produccion antes de este bloque (r1222av): E1, E1b, E2 y E3 rojos; E4, contra r1222cc.

Uso:  python tests/python/test_evidente_1230.py [exe]
"""
import glob, os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('evidente1230')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))


def tam(p):
    return os.path.getsize(p) if os.path.isfile(p) else -1


antes_atomos = mc.atomos_rtl_nombres()
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='evidente1230', t=900)
try:
    # --- E1, E1b -------------------------------------------------------------------
    # el juez de "no hay perfil del IDE para Win64": el registro que ve este servidor
    # la version, la de la instalacion activa del servidor bajo prueba (su delphi_installs), no '37.0' a
    # mano: en otro Delphi se miraba la clave de otro y E1 se media con un perfil que si estaba
    # (revisor de baterias de la 1.27; como test_deploy_remotehost)
    VER = mc.instalacion_activa(srv.call).get('version', '')
    import winreg
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Embarcadero\BDS\%s\RemoteProfiles' % VER) as k:
            del_ide = winreg.QueryValueEx(k, 'Default_Win64')[0]
    except OSError:
        del_ide = ''
    if del_ide:
        print('NOTA: E1/E1b no se miden: este registro tiene perfil del IDE para Win64 (%s)' % del_ide)
    else:
        SDIR = os.path.join(JAIL, 'sinmanifiesto')
        srv.call('delphi_create', {'kind': 'project-console', 'name': 'Sm', 'dir': SDIR})
        r = srv.call('delphi_build', {'project': os.path.join(SDIR, 'Sm.dproj'), 'platform': 'Win64',
                                      'config': 'Debug', 'target': 'Deploy'}, t=600)
        check('E1b Deploy Win64 sin perfil ni manifiesto: BUILD-058 (no MSB4057), nada compilado',
              mc.abre(r, 'SR_BUILD_DEPLOY_SIN_PERFIL_FMT') and 'MSB4057' not in r
              and tam(os.path.join(SDIR, 'Win64', 'Debug', 'Sm.exe')) < 0, r[:400])
        DDIR = os.path.join(JAIL, 'conmanifiesto')
        srv.call('delphi_create', {'kind': 'project-console', 'name': 'Dm', 'dir': DDIR})
        DDPROJ = os.path.join(DDIR, 'Dm.dproj')
        r = srv.call('delphi_config', {'command': 'add-deployfile', 'project': DDPROJ, 'platform': 'Win64',
                                       'file': os.path.join(DDIR, 'Dm.dpr')})
        check('E1 previo: add-deployfile deja el manifiesto', os.path.isfile(os.path.join(DDIR, 'Dm.deployproj')),
              r[:300])
        r = srv.call('delphi_build', {'project': DDPROJ, 'platform': 'Win64', 'config': 'Debug',
                                      'target': 'Deploy'}, t=600)
        # 'Profiles that deploy %s:' de su formato, con la plataforma
        perfiles_de = mc.trozo_de_formato('SR_BUILD_DEPLOY_SIN_PERFIL_FMT', 1, 'Win64')
        check('E1 Deploy Win64 sin perfil en ningun sitio y con manifiesto: BUILD-058 antes de msbuild '
              '(no "Missing profile name"), nada compilado, y nombra la plataforma',
              mc.abre(r, 'SR_BUILD_DEPLOY_SIN_PERFIL_FMT') and 'Missing profile name' not in r
              and perfiles_de in r
              and tam(os.path.join(DDIR, 'Win64', 'Debug', 'Dm.exe')) < 0, r[:400])
        r = srv.call('delphi_config', {'command': 'set-property', 'project': DDPROJ, 'name': 'BT_BuildType',
                                       'value': 'AppStore', 'platform': 'Win64'})
        check('E1c previo: BT_BuildType=AppStore en Win64', not mc.fallo(r), r[:300])
        r = srv.call('delphi_build', {'project': DDPROJ, 'platform': 'Win64', 'config': 'Debug',
                                      'target': 'Deploy'}, t=600)
        check('E1c Deploy Win64 AppStore sin perfil: como el juez del IDE, sin negativa de perfil '
              '(ni BUILD-058 ni la de _VerifyProfile)',
              not mc.abre(r, 'SR_BUILD_DEPLOY_SIN_PERFIL_FMT')
              and 'Unable to get a valid profile' not in r and '"target":"Deploy"' in r, r[:400])

    # --- E2 ------------------------------------------------------------------------
    XDIR = os.path.join(JAIL, 'mixto')
    srv.call('delphi_create', {'kind': 'project-console', 'name': 'Mx', 'dir': XDIR})
    XDPROJ = os.path.join(XDIR, 'Mx.dproj')
    b = open(XDPROJ, 'rb').read().replace(b'\r\n', b'\n')
    i = b.index(b'<ProjectGuid>')
    j = b.index(b'\n', i)
    b = b[:j] + b'\r' + b[j:]   # la linea del ProjectGuid, la unica en CRLF
    open(XDPROJ, 'wb').write(b)
    r = srv.call('delphi_config', {'command': 'add-searchpath', 'project': XDPROJ, 'path': XDIR})
    d = open(XDPROJ, 'rb').read()
    crlf = [ln for ln in d.split(b'\n') if ln.endswith(b'\r')]
    check('E2 add-searchpath en un .dproj LF con una linea CRLF: anadido, y la unica CRLF sigue siendo '
          'la del ProjectGuid (la de delante del bloque se quedaba en CRLF)',
          mc.abre(r, 'SN_CONFIG_PATH_ADDED_FMT') and len(crlf) == 1 and b'<ProjectGuid>' in crlf[0]
          and b'DCC_UnitSearchPath' in d, (r[:200], crlf))

    # --- E3 ------------------------------------------------------------------------
    RDIR = os.path.join(JAIL, 'res')
    srv.call('delphi_create', {'kind': 'project-fmx', 'name': 'Rs', 'dir': RDIR})
    RDPROJ = os.path.join(RDIR, 'Rs.dproj')
    RES = os.path.join(RDIR, 'Rs.res')
    J = mc.como_json

    def build(plat, target):
        return srv.call('delphi_build', {'project': RDPROJ, 'platform': plat, 'config': 'Debug',
                                         'target': target}, t=900)

    r = build('Win64', 'Build')
    check('E3 previo: Build Win64 deja el .res con sus recursos, sin nota',
          J(r).get('success') is True and tam(RES) > 32 and 'resNote' not in J(r), (tam(RES), r[:300]))
    # el Build de Linux64 va sin sdk=: con el SDK que el IDE tiene por defecto para Linux64, que se le
    # pregunta antes (delphi_paserver profiles). Sin ninguno Linux64 no se compila aqui, y lo que sigue
    # (el .res que deja vacio) no se puede montar: NOTA (compilaba a ciegas y salia rojo)
    if mc.sdk_por_defecto(srv.call, 'Linux64'):
        srv.call('delphi_config', {'command': 'add-platform', 'project': RDPROJ, 'platform': 'Linux64'})
        r = build('Linux64', 'Build')
        check('E3 Build Linux64: deja el .res SIN recursos y lo dice (BUILD-059), con el Make y el Build de Windows',
              J(r).get('success') is True and tam(RES) == 32
              and mc.abre(J(r).get('resNote', ''), 'SN_BUILD_RES_SIN_RECURSOS_FMT')
              and 'target=Build' in J(r).get('resNote', ''), (tam(RES), r[:500]))
        r = build('Linux64', 'Build')
        check('E3 ...otro Build Linux64 con el .res ya vacio: no lo repite',
              J(r).get('success') is True and 'resNote' not in J(r), r[:400])
        r = build('Win64', 'Make')
        check('E3 Make Win64 con el .res vacio: no lo rehace y lo dice (BUILD-060)',
              J(r).get('success') is True and tam(RES) == 32
              and mc.abre(J(r).get('resNote', ''), 'SN_BUILD_RES_SIN_RECURSOS_MAKE_FMT'), (tam(RES), r[:500]))
        r = build('Win64', 'Build')
        check('E3 Build Win64: lo rehace (con recursos) y calla',
              J(r).get('success') is True and tam(RES) > 32 and 'resNote' not in J(r), (tam(RES), r[:400]))
    else:
        print('NOTA: E3 (Linux64) no se mide: el IDE de esta maquina no tiene SDK por defecto para Linux64')

    # --- E4 ------------------------------------------------------------------------
    MDIR = os.path.join(JAIL, 'conpapelera')
    os.makedirs(MDIR)
    open(os.path.join(MDIR, 'a.txt'), 'w', encoding='utf-8').write('uno\n')
    srv.call('delphi_textedit', {'path': os.path.join(MDIR, 'a.txt'), 'old': 'uno', 'new': 'dos'})
    propia = glob.glob(os.path.join(MDIR, mc.PAPELERA, '**', 'a.txt'), recursive=True)
    check('E4 previo: la carpeta tiene su papelera, con la copia de a.txt', len(propia) == 1, propia)
    DEST = os.path.join(JAIL, 'movida', 'conpapelera')
    r = srv.call('delphi_move', {'path': MDIR, 'dest': DEST})
    SEGURIDAD = os.path.join(JAIL, mc.PAPELERA)
    copia = glob.glob(os.path.join(SEGURIDAD, '**', 'a.txt'), recursive=True)
    anidadas = [d for d, _, _ in os.walk(SEGURIDAD)
                if d != SEGURIDAD and os.path.basename(d).lower() == mc.PAPELERA.lower()]
    # (desde la 1.30, informes de Fable: un move a un dest que no existe es un renombrado y no
    # copia nada; la copia de seguridad, y con ella V21, la lleva la MEZCLA - E4b)
    check('E4 move de una carpeta con su papelera dentro: la papelera viaja con ella, y un '
          'renombrado no deja copia de seguridad',
          mc.abre(r, 'SK_MOVE_MOVIDO_FMT') and len(copia) == 0 and not anidadas
          and len(glob.glob(os.path.join(DEST, mc.PAPELERA, '**', 'a.txt'), recursive=True)) == 1,
          (r[:300], copia, anidadas))
    MDIR2 = os.path.join(JAIL, 'conpapelera2')
    os.makedirs(MDIR2)
    open(os.path.join(MDIR2, 'b.txt'), 'w', encoding='utf-8').write('uno\n')
    srv.call('delphi_textedit', {'path': os.path.join(MDIR2, 'b.txt'), 'old': 'uno', 'new': 'dos'})
    DEST2 = os.path.join(JAIL, 'yaesta')
    os.makedirs(DEST2)
    open(os.path.join(DEST2, 'otro.txt'), 'w', encoding='utf-8').write('o\n')
    r = srv.call('delphi_move', {'path': MDIR2, 'dest': DEST2})
    copia = [c for c in glob.glob(os.path.join(SEGURIDAD, '**', 'b.txt'), recursive=True)
             if 'conpapelera2' in c]
    anidadas = [d for d, _, _ in os.walk(SEGURIDAD)
                if d != SEGURIDAD and os.path.basename(d).lower() == mc.PAPELERA.lower()]
    check('E4b la MEZCLA en una carpeta que ya existe: su copia de seguridad tiene b.txt y ninguna '
          'papelera dentro (V21: salia la de la carpeta otra vez)',
          mc.abre(r, 'SK_MOVE_MOVIDO_FMT') and len(copia) == 1 and not anidadas, (r[:300], copia, anidadas))
finally:
    srv.cierra()
    print('atomos RTL nuevos de procesos muertos:', mc.atomos_rtl_dejados(antes_atomos))
    try:
        mc.fin('arreglos evidentes pequenos 1230 (V15, V35, V16, V21)')
    finally:
        mc.borra(BASE)
