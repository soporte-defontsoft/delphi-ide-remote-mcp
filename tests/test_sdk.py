# -*- coding: utf-8 -*-
"""E2E battery: UN SDK = UNA CARPETA, y quien elige con cual se compila.

RAD Studio's own model - the one it uses for the Android SDKs - is a folder per
SDK, each described by a <name>.sdk file in the IDE's APPDATA, and the project
saying which one it builds with (the PlatformSDK property, read by
CodeGear.Profiles.Targets). Until 2026-09-20 get-sdk ignored all that and
always wrote "Linux64.sdk", so pulling a second target's sysroot landed ON TOP
of the first: measured on the operator's machine, that folder held the
Debian/Ubuntu tree AND the Red Hat one, two libc.so.6 (2.39 and 2.43) and two
gcc trees, with both lib dirs on the linker's path.

This battery drives the DECISION side of that change, which is the part that
can be measured without pulling gigabytes from a live Linux:

  1  two SDKs registered and nobody says which -> the build REFUSES and names
     them, instead of picking one at random;
  2  a name that does not exist            -> refused, listing what there is;
  3  the project declares its PlatformSDK  -> that one wins and the answer says so;
  3b ...written in another case (DOS.SDK)  -> the build uses and names the IDE's spelling, and msbuild gets
     it (5L10b of the 1.35 review: the canonical name had no battery);
  4  exactly one SDK registered            -> it is used, and the answer names it.

APPDATA is redirected to a throwaway folder, so the IDE profiles directory the
server reads is the battery's own and the operator's real SDKs are not touched.

Usage:  python tests/test_sdk.py [path-to-DelphiLspMcp.exe]
Exit code 0 = all green.
"""
import json
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('sdk')
EXE = mc.copia_exe(BASE)
JAIL = os.path.join(BASE, 'jaula')
os.makedirs(JAIL)
FAKE_APPDATA = os.path.join(BASE, 'appdata')


def Server(env_extra):
    """El servidor por stdio, con el entorno que le pongamos (plazo 300 s)."""
    env = {'DELPHI_MCP_ROOTS': JAIL}
    env.update(env_extra)
    return mc.Stdio(EXE, mc.entorno(env), nombre='sdk-battery', t=300)


def sdk_del_grupo(xml, plat):
    """Los PlatformSDK que el .dproj fija en el grupo de ESA plataforma
    (PropertyGroup Condition="'$(Base_<plat>)'!=''"), que es donde lo lee
    msbuild para ella."""
    grupos = re.findall(r'<PropertyGroup Condition="\'\$\(Base_%s\)\'!=\'\'">(.*?)</PropertyGroup>'
                        % re.escape(plat), xml, re.S)
    return [v for g in grupos for v in re.findall(r'<PlatformSDK>([^<]*)</PlatformSDK>', g)]


def sdk_file(path, platform='Linux64', sysroot=None):
    """Un .sdk minimo pero con la forma real: lo que se lee es su plataforma."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n'
                '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\n'
                '  <PropertyGroup>\n'
                '    <Profile_platform>%s</Profile_platform>\n'
                '    <Profile_sysroot>%s</Profile_sysroot>\n'
                '  </PropertyGroup>\n'
                '</Project>\n' % (platform,
                                  sysroot or os.path.join(BASE, 'sysroot-falso')))


def sysroot(nombre, libcs):
    """Un sysroot de mentira con un libc.so.6 en cada ruta que se le diga."""
    raiz = os.path.join(BASE, nombre)
    for rel in libcs:
        d = os.path.join(raiz, *rel.split('/'))
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, 'libc.so.6'), 'wb') as f:
            f.write(b'no soy un ELF, solo hago bulto')
    # el cargador que TODA distro trae en /lib64, tambien las Debian: es lo
    # que confundia al detector de mezclas (medido 2026-09-20)
    os.makedirs(os.path.join(raiz, 'lib64'), exist_ok=True)
    with open(os.path.join(raiz, 'lib64', 'ld-linux-x86-64.so.2'), 'wb') as f:
        f.write(b'cargador')
    return raiz


# --- 1) la version de RAD Studio instalada, para saber que carpeta falsear ---
s0 = Server({})
installs = s0.call('delphi_installs', {})
s0.mata()
m = re.search(r'"version"\s*:\s*"(\d+\.\d+)"', installs)
if not m:
    check('no puedo leer la version de RAD Studio instalada', False, installs[:200])
    mc.fin('bateria de SDK')
VER = m.group(1)
PROFILES_DIR = os.path.join(FAKE_APPDATA, 'Embarcadero', 'BDS', VER)
os.makedirs(PROFILES_DIR)
print('(RAD Studio %s; SDKs de mentira en %s)' % (VER, PROFILES_DIR))

def asientos_del_ide(nombre):
    """Las subclaves de PlatformSDKs del registro REAL del IDE que llevan ese nombre, SOLO
    LEIDAS: el asiento de un SDK vive alli, no en el APPDATA de mentira."""
    import winreg
    vistas = []
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER,
                            r'Software\Embarcadero\BDS\%s\PlatformSDKs' % VER) as k:
            i = 0
            while True:
                try:
                    sub = winreg.EnumKey(k, i)
                except OSError:
                    break
                if nombre.lower() in sub.lower():
                    vistas.append(sub)
                i += 1
    except OSError:
        pass
    return vistas


srv = Server({'APPDATA': FAKE_APPDATA})
try:
    # un proyecto de verdad, para que el build llegue hasta la eleccion de SDK
    out = srv.call('delphi_create', {"kind": "project-console",
                                     "dir": os.path.join(JAIL, 'proj'),
                                     "name": "SdkProbe"})
    dproj = os.path.join(JAIL, 'proj', 'SdkProbe.dproj')
    check('proyecto de prueba creado', os.path.exists(dproj), out[:200])
    # la sonda nace Win32/Win64: Linux64 entra en el proyecto como en el IDE
    # (1.16.0: una plataforma que no declara no se compila, BUILD-046); SIN
    # sdk=, que la eleccion de SDK es lo que esta bateria mide
    srv.call('delphi_config', {"project": dproj, "command": "add-platform",
                               "platform": "Linux64"})

    # --- 1) dos SDK y nadie dice cual -------------------------------------
    sdk_file(os.path.join(PROFILES_DIR, 'uno.sdk'))
    sdk_file(os.path.join(PROFILES_DIR, 'dos.sdk'))
    out = srv.call('delphi_build', {"project": dproj, "platform": "Linux64"})
    check('dos SDK sin pista: RECHAZADO en vez de elegir a ciegas',
          mc.rechazado(out) and mc.es(out, 'SR_BUILD_SDK_VARIOS_FMT') and 'uno.sdk' in out and 'dos.sdk' in out, out)

    # --- 2) un nombre que no existe ---------------------------------------
    out = srv.call('delphi_build', {"project": dproj, "platform": "Linux64",
                                    "sdk": "nomeinventes"})
    check('sdk inexistente: RECHAZADO listando los que hay',
          mc.rechazado(out) and mc.es(out, 'SR_BUILD_SDK_NOEXISTE_FMT') and 'uno.sdk' in out, out)

    # --- 3) lo que diga el PROYECTO manda ---------------------------------
    with open(dproj, encoding='utf-8', errors='replace') as f:
        xml = f.read()
    xml = xml.replace('<PropertyGroup>',
                      '<PropertyGroup><PlatformSDK>dos.sdk</PlatformSDK>', 1)
    with open(dproj, 'w', encoding='utf-8', newline='') as f:
        f.write(xml)
    out = srv.call('delphi_build', {"project": dproj, "platform": "Linux64"},
                   t=600)
    check('el PlatformSDK del proyecto manda y se dice',
          'dos.sdk' in out and 'sdkNote' in out, out[:400])
    # --- 3b) ...escrito en otra caja (5L10b de la 1.35): el build usa el nombre como lo tiene el IDE
    with open(dproj, 'w', encoding='utf-8', newline='') as f:
        f.write(xml.replace('<PlatformSDK>dos.sdk</PlatformSDK>', '<PlatformSDK>DOS.SDK</PlatformSDK>'))
    log3b = os.path.join(JAIL, 'build3b.log')
    out = srv.call('delphi_build', {"project": dproj, "platform": "Linux64", "verbosity": "verbose",
                                    "out": log3b}, t=600)
    j3b = mc.como_json(out)
    check('3b un PlatformSDK en otra caja (DOS.SDK): el build lo nombra como lo tiene el IDE (dos.sdk)',
          j3b.get('sdk') == 'dos.sdk' and 'PlatformSDK=dos.sdk' in (j3b.get('sdkNote') or ''), out[:400])
    with open(log3b, encoding='utf-8', errors='replace') as f:
        lg = f.read()
    # lo que msbuild evaluo como $(PlatformSDK), en sus condiciones (verbose): la grafia del IDE, nunca la del .dproj
    evaluado = re.findall(r"\('(\w+\.sdk)'", lg, re.IGNORECASE)
    check('3b ...y msbuild recibio esa grafia (sus condiciones evaluan $(PlatformSDK) como dos.sdk)',
          bool(evaluado) and all(e == 'dos.sdk' for e in evaluado), evaluado[:6])
    with open(dproj, 'w', encoding='utf-8', newline='') as f:
        f.write(xml)

    # --- 4) uno solo: se usa, y la respuesta lo nombra ---------------------
    xml = xml.replace('<PlatformSDK>dos.sdk</PlatformSDK>', '')
    with open(dproj, 'w', encoding='utf-8', newline='') as f:
        f.write(xml)
    os.remove(os.path.join(PROFILES_DIR, 'dos.sdk'))
    out = srv.call('delphi_build', {"project": dproj, "platform": "Linux64"},
                   t=600)
    check('un solo SDK: se usa y la respuesta lo nombra',
          '"sdk":"uno.sdk"' in out.replace(' ', ''), out[:400])

    # --- 5) dos distros en la misma carpeta: se ve; una sola, no ----------
    # La senal es que haya DOS libc.so.6, uno por arbol. Mirar si existen las
    # carpetas no vale: un Ubuntu trae /lib64 con el cargador y nada mas, y
    # con esa regla el primer sysroot limpio se acusaba a si mismo.
    sdk_file(os.path.join(PROFILES_DIR, 'limpio.sdk'),
             sysroot=sysroot('sysroot-limpio', ['lib/x86_64-linux-gnu']))
    sdk_file(os.path.join(PROFILES_DIR, 'mezclado.sdk'),
             sysroot=sysroot('sysroot-mezclado',
                             ['lib/x86_64-linux-gnu', 'usr/lib64']))
    out = srv.call('delphi_paserver', {"command": "profiles"})
    try:
        fichas = {s['name']: s for s in json.loads(out).get('sdks', [])}
    except Exception:
        fichas = {}
    check('sysroot con DOS libc: se marca como mezclado',
          'warning' in fichas.get('mezclado', {}), out[:400])
    # (revisor de baterias, 18-oct-2026) la ficha ESTA: sin ella (otro nombre,
    # un JSON roto) "no se marca" pasaba solo
    check('sysroot limpio con /lib64 (Ubuntu): NO se marca',
          'limpio' in fichas and 'warning' not in fichas['limpio'], out[:400])
    # los Default_<Plataforma> del IDE, leidos AQUI del registro (solo se
    # leen; el de verdad, del usuario): el servidor los da por EL lector de
    # las claves del IDE desde la 1.10.0, y aqui ninguna bateria los miraba
    import winreg
    esperados = []
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER,
                            r'Software\Embarcadero\BDS\%s\PlatformSDKs' % VER) as k:
            i = 0
            while True:
                try:
                    n, d, t = winreg.EnumValue(k, i)
                except OSError:
                    break
                i += 1
                if n.lower().startswith('default_') and t in (winreg.REG_SZ, winreg.REG_EXPAND_SZ):
                    esperados.append('%s = %s' % (n[8:], d))
    except OSError:
        pass
    try:
        dados = json.loads(out).get('ideSdkDefaults', [])
    except Exception:
        dados = None
    # sin ninguno, all([]) era un PASS vacio: se dice como salto y no se cuenta (revisor de
    # baterias de la 1.27)
    if not esperados:
        print('NOTA: ideSdkDefaults no medible: el IDE de esta maquina no tiene ningun Default_ en PlatformSDKs')
    else:
        check('ideSdkDefaults: los Default_ del IDE, los mismos que el registro (%d aqui)' % len(esperados),
              dados is not None and all(e in dados for e in esperados), (esperados, dados))

    # --- 5-ter) una ficha tocada a mano: lo que no es texto se salta -------
    # (revision de la 1.13.0: GetValue<string> de un objeto lanzaba, y la
    # respuesta de profiles entera era un INTERNAL)
    with open(os.path.join(BASE, 'sysroot-limpio', 'mcp-sdk.json'), 'w', encoding='utf-8') as f:
        f.write('{"distro": {"nombre": "x"}, "gcc": "12.2"}')
    out = srv.call('delphi_paserver', {"command": "profiles"})
    try:
        fichas = {s['name']: s for s in json.loads(out).get('sdks', [])}
    except Exception:
        fichas = {}
    check('una ficha con un campo que no es texto: profiles contesta, sin ese campo',
          fichas.get('limpio', {}).get('gcc') == '12.2' and 'distro' not in fichas.get('limpio', {}),
          out[:400])

    # --- 5-bis) el proyecto se lo fija EL SOLO con set-sdk -----------------
    # Es el modelo del IDE: muchos SDK registrados y el proyecto elige. Hasta
    # ahora el servidor respetaba el PlatformSDK del proyecto pero no sabia
    # ponerlo, asi que todo dependia del default del SDK Manager.
    out = srv.call('delphi_config', {"project": dproj, "command": "set-sdk",
                                     "platform": "Linux64", "sdk": "nomeinventes"})
    check('set-sdk de un SDK que no existe: RECHAZADO',
          mc.rechazado(out) and mc.es(out, 'SR_CONFIG_SDK_NOEXISTE_FMT') and 'uno.sdk' in out, out[:200])
    out = srv.call('delphi_config', {"project": dproj, "command": "set-sdk",
                                     "platform": "Linux64", "sdk": "uno"})
    with open(dproj, encoding='utf-8', errors='replace') as f:
        xml = f.read()
    check('set-sdk escribe PlatformSDK en el .dproj',
          xml.count('<PlatformSDK>uno.sdk</PlatformSDK>') == 1, out[:200])
    out = srv.call('delphi_build', {"project": dproj, "platform": "Linux64"},
                   t=600)
    check('y el build lo obedece sin que nadie se lo diga',
          'uno.sdk' in out and 'sdkNote' in out, out[:300])
    # el PlatformSDK es POR PLATAFORMA: uno puesto en el grupo de OTRA
    # (OSX64) no puede colarse en un build Linux64 - el lector viejo cogia el
    # primer <PlatformSDK> del fichero (paisaje 2026-09-22)
    with open(dproj, encoding='utf-8', errors='replace') as f:
        xml = f.read()
    ajeno = ('    <PropertyGroup Condition="\'$(Base_OSX64)\'!=\'\'">\n'
             '        <PlatformSDK>ajeno.sdk</PlatformSDK>\n    </PropertyGroup>\n')
    xml2 = xml.replace('    <PropertyGroup Condition="\'$(Base_Linux64)\'!=\'\'">',
                       ajeno + '    <PropertyGroup Condition="\'$(Base_Linux64)\'!=\'\'">', 1)
    assert xml2 != xml, 'la bateria no encuentra el grupo Linux64 del .dproj'
    with open(dproj, 'w', encoding='utf-8', newline='') as f:
        f.write(xml2)
    out = srv.call('delphi_build', {"project": dproj, "platform": "Linux64"},
                   t=600)
    # el SDK que el build TOMO (su campo), no 'uno.sdk' en cualquier parte: la negativa de
    # varios SDK (SR_BUILD_SDK_VARIOS) tambien lo lista (revisor de baterias de la 1.27)
    check('un PlatformSDK del grupo de OTRA plataforma no manda en Linux64',
          '"sdk":"uno.sdk"' in out.replace(' ', '') and 'ajeno' not in out, out[:300])
    # y view lo DICE: SDK y perfil por plataforma remota, con su procedencia
    out = srv.call('delphi_config', {"project": dproj, "command": "view",
                                     "section": "platforms"})
    flat = out.replace(' ', '')
    check('view platforms: Linux64 ensena el SDK del proyecto y su procedencia',
          '"sdk":"uno.sdk"' in flat and '"sdkSource":"project"' in flat, out[out.find('Linux64')-20:][:600])
    # sin <Profile> en el proyecto, el del IDE para la plataforma (UNO para todos sus
    # proyectos: ide-default) o ninguno - nunca "project" (24-oct-2026: decia "" teniendolo)
    pl = {p.get('name'): p for p in json.loads(out).get('platforms', [])}.get('Linux64', {})
    check('view platforms: sin perfil fijado dice de donde sale el que hay (el del IDE, o ninguno) y apunta '
          'a set-profile', pl.get('profileSource') in ('ide-default', 'none') and 'set-profile' in out, pl)
    out = srv.call('delphi_config', {"project": dproj, "command": "view"})
    check('view summary: remoteTargets resume las remotas activas',
          '"remoteTargets"' in out and 'uno.sdk' in out, out[:400])
    with open(dproj, 'w', encoding='utf-8', newline='') as f:
        f.write(xml)
    out = srv.call('delphi_config', {"project": dproj, "command": "set-sdk",
                                     "platform": "Linux64", "sdk": "none"})
    with open(dproj, encoding='utf-8', errors='replace') as f:
        xml = f.read()
    check('set-sdk none lo quita del .dproj', '<PlatformSDK>' not in xml, out[:200])

    # anadir un destino al proyecto es UN gesto: plataforma + SDK + perfil.
    # Con un SDK DE ESA plataforma: antes se pedia "uno", que es de Linux64,
    # asi que el SDK se rechazaba ("no hay ningun SDK llamado uno.sdk") y el
    # check pasaba igual - por el nombre dentro de la negativa, o por la
    # negativa misma. Ahora mira el .dproj.
    sdk_file(os.path.join(PROFILES_DIR, 'mac.sdk'), platform='OSX64')
    out = srv.call('delphi_config', {"project": dproj, "command": "add-platform",
                                     "platform": "OSX64", "sdk": "mac"})
    with open(dproj, encoding='utf-8', errors='replace') as f:
        xml = f.read()
    check('add-platform con sdk lo deja puesto en el proyecto',
          mc.abre(out, 'SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT') and not mc.es(out, 'SR_CONFIG_SDK_NOEXISTE_FMT')
          and sdk_del_grupo(xml, 'OSX64') == ['mac.sdk'], out[:250])
    # ...y es TODO O NADA: con un SDK que no existe, la plataforma TAMPOCO se
    # anade (hasta el 26-sep quedaba anadida con el rechazo del SDK detras,
    # medio gesto; David: "si ya tenemos el rechazo, la quitamos")
    antes_bytes = open(dproj, 'rb').read()
    out = srv.call('delphi_config', {"project": dproj, "command": "add-platform",
                                     "platform": "Android64", "sdk": "noexiste"})
    check('add-platform con un sdk que no existe no deja NADA escrito (ni la plataforma)',
          mc.rechazado(out) and mc.es(out, 'SN_CONFIG_ADDPLATFORM_NADA')
          and open(dproj, 'rb').read() == antes_bytes, out[:250])

    # cada .sdk declara SU plataforma: uno de Android no vale para Linux64
    sdk_file(os.path.join(PROFILES_DIR, 'androidfalso.sdk'), platform='Android64')
    out = srv.call('delphi_config', {"project": dproj, "command": "set-sdk",
                                     "platform": "Linux64", "sdk": "androidfalso"})
    check('set-sdk no cuela un SDK de OTRA plataforma',
          mc.rechazado(out) and mc.es(out, 'SR_CONFIG_SDK_NOEXISTE_FMT'), out[:200])

    # --- 5-ter) la otra mitad: el PAServer del proyecto --------------------
    # "Anadir a un proyecto" en el IDE es dar de alta las DOS cosas: la
    # conexion (el perfil) y el SDK. msbuild lee $(Profile) del proyecto
    # igual que $(PlatformSDK), asi que va en el mismo sitio.
    # Win32/Win64 TAMBIEN llevan perfil (1.30): el juez del IDE (_VerifyProfile de
    # CodeGear.Profiles.Targets) lo pide a su Deploy y BUILD-058 mandaba a set-profile,
    # que lo negaba (CFG-012, retirado); view decia needsProfileForDeploy=false
    xml_win = ('<?xml version="1.0" encoding="utf-8"?>\n'
               '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="">\n'
               '  <PropertyGroup>\n'
               '    <Profile_platform>Win64</Profile_platform>\n'
               '    <Profile_host>127.0.0.1</Profile_host>\n'
               '    <Profile_port>64211</Profile_port>\n'
               '    <Profile_password>00</Profile_password>\n'
               '  </PropertyGroup>\n'
               '</Project>\n')
    perfil_win = os.path.join(PROFILES_DIR, 'zzwin.profile')
    with open(perfil_win, 'w', encoding='utf-8') as f:
        f.write(xml_win)
    out = srv.call('delphi_config', {"project": dproj, "command": "set-profile",
                                     "platform": "Win64", "profile": "zzwin"})
    with open(dproj, encoding='utf-8', errors='replace') as f:
        fijado = '<Profile>zzwin</Profile>' in f.read()
    check('set-profile Win64 con un perfil de Windows: se fija (ROJO antes: CFG-012)',
          not mc.rechazado(out) and mc.es(out, 'SN_CONFIG_PROFILE_PUESTO_FMT') and fijado,
          out[:200] + ('' if fijado else ' | NO fijado en el .dproj'))
    j = mc.como_json(srv.call('delphi_config', {"project": dproj, "section": "platforms"})) or {}
    w64 = next((p for p in j.get('platforms', []) if p.get('name') == 'Win64'), {})
    check('...y view lo ensena: needsProfileForDeploy=true, el perfil del proyecto, y sin sdk (se compila aqui)',
          w64.get('needsProfileForDeploy') is True and w64.get('profile') == 'zzwin' and
          w64.get('profileSource') == 'project' and 'sdk' not in w64, w64)
    out = srv.call('delphi_config', {"project": dproj, "command": "set-profile",
                                     "platform": "Win64", "profile": "none"})
    with open(dproj, encoding='utf-8', errors='replace') as f:
        sigue = 'zzwin' in f.read()
    check('...y none lo quita, sin dejar rastro en el .dproj', not mc.rechazado(out) and not sigue, out[:200])
    os.remove(perfil_win)
    out = srv.call('delphi_config', {"project": dproj, "command": "set-profile",
                                     "platform": "Linux64", "profile": "no-existe-este"})
    check('set-profile de un perfil que no existe: RECHAZADO',
          mc.rechazado(out) and mc.es(out, 'SR_CONFIG_PROFILE_NOEXISTE_FMT'), out[:200])
    # 2.3 de la 1.18.0: set-profile tenia una regex propia que dejaba pasar el
    # punto y delphi_build profile= (la puerta, BadProfileName) lo negaba: el
    # proyecto quedaba apuntando a un perfil que el build rechaza. Desde la
    # 1.30.0 la regla de la puerta ADMITE el punto dentro (el IDE crea
    # "windows-13.2" y paclient lo encuentra, medido el 29-nov-2026) y lo sigue
    # negando en los extremos: set-profile lo fija como lo toma el build. Los
    # perfiles EXISTEN aqui, para que lo unico que decida sea la regla del nombre.
    xml_linux = ('<?xml version="1.0" encoding="utf-8"?>\n'
                 '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="">\n'
                 '  <PropertyGroup>\n'
                 '    <Profile_platform>Linux64</Profile_platform>\n'
                 '    <Profile_host>127.0.0.1</Profile_host>\n'
                 '    <Profile_port>64211</Profile_port>\n'
                 '    <Profile_password>00</Profile_password>\n'
                 '  </PropertyGroup>\n'
                 '</Project>\n')
    con_punto = os.path.join(PROFILES_DIR, 'con.punto.profile')
    with open(con_punto, 'w', encoding='utf-8') as f:
        f.write(xml_linux)
    out = srv.call('delphi_config', {"project": dproj, "command": "set-profile",
                                     "platform": "Linux64", "profile": "con.punto"})
    with open(dproj, encoding='utf-8', errors='replace') as f:
        fijado = '<Profile>con.punto</Profile>' in f.read()
    check('set-profile con un punto DENTRO del nombre: se fija, como lo toma el build (1.30.0)',
          not mc.rechazado(out) and mc.es(out, 'SN_CONFIG_PROFILE_PUESTO_FMT') and fijado,
          out[:200] + ('' if fijado else ' | NO fijado en el .dproj'))
    out = srv.call('delphi_config', {"project": dproj, "command": "set-profile",
                                     "platform": "Linux64", "profile": "none"})
    os.remove(con_punto)
    with open(dproj, encoding='utf-8', errors='replace') as f:
        sigue = 'con.punto' in f.read()
    check('...y se quita con none, sin dejar rastro en el .dproj',
          not mc.rechazado(out) and not sigue, out[:200])
    # en los extremos, no: Windows quita el punto final de un nombre de carpeta
    # (la del SDK de "x." seria la de "x"); el .profile existe igual
    for malo in ('con.punto.', '.con.punto'):
        fichero = os.path.join(PROFILES_DIR, malo + '.profile')
        with open(fichero, 'w', encoding='utf-8') as f:
            f.write(xml_linux)
        out = srv.call('delphi_config', {"project": dproj, "command": "set-profile",
                                         "platform": "Linux64", "profile": malo})
        os.remove(fichero)
        with open(dproj, encoding='utf-8', errors='replace') as f:
            fijado = 'con.punto' in f.read()
        check('set-profile %r (un punto en un extremo): la regla de la puerta (PAS-015), sin tocar el .dproj' % malo,
              mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NAME_FMT') and not fijado,
              out[:200] + (' | FIJADO en el .dproj' if fijado else ''))

    # --- 6) quitar un SDK: se desregistra, pero los gigas NO se tocan ------
    raiz_limpia = os.path.join(BASE, 'sysroot-limpio')
    # lo que se borra del IDE se copia ANTES en la cache del servidor (la
    # puerta de escribir de la 1.18.0; se borraba sin copia, irrecuperable),
    # en ide-copias\<la carpeta del original>: la de perfiles se llama VER
    antes = open(os.path.join(PROFILES_DIR, 'limpio.sdk'), 'rb').read()
    copias = mc.cache_servidor(os.path.join(mc.IDE_COPIAS, VER))
    previas = set(os.listdir(copias)) if os.path.isdir(copias) else set()
    out = srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "limpio"})
    nuevas = [f for f in (os.listdir(copias) if os.path.isdir(copias) else [])
              if f not in previas and f.endswith('-limpio.sdk')]
    check('remove-sdk: el .sdk se copia ANTES en la cache del servidor, byte a byte, y lo dice',
          len(nuevas) == 1 and open(os.path.join(copias, nuevas[0]), 'rb').read() == antes and
          'removedCopy' in out, (nuevas, out[:300]))
    check('remove-sdk: el .sdk desaparece',
          not os.path.exists(os.path.join(PROFILES_DIR, 'limpio.sdk')), out[:300])
    check('remove-sdk: el SYSROOT sigue en disco y lo dice',
          os.path.isdir(raiz_limpia) and 'sysrootLeftBehind' in out, out[:300])
    out = srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "limpio"})
    check('remove-sdk de uno que no existe: RECHAZADO',
          mc.rechazado(out) and mc.es(out, 'SR_PASERVER_SDK_NOFILE_FMT'), out[:200])
    # --- 6b) solo los de PAServer: un SDK de otra plataforma (los de Android
    # los pone GetIt) no se quita, ni su fichero ni su asiento (B de la 1.18.4:
    # remove-sdk quitaba el asiento de CUALQUIER SDK por su nombre)
    sdk_file(os.path.join(PROFILES_DIR, 'zzandroid.sdk'), platform='Android')
    out = srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "zzandroid"})
    check('remove-sdk de un SDK que no es de PAServer (Android): RECHAZADO (PAS-059) y el .sdk sigue',
          mc.rechazado(out) and mc.es(out, 'SR_PASERVER_SDK_NO_ES_NUESTRO_FMT') and
          os.path.exists(os.path.join(PROFILES_DIR, 'zzandroid.sdk')), out[:200])
    os.remove(os.path.join(PROFILES_DIR, 'zzandroid.sdk'))
    # --- 6c) reseat-sdk solo registra un sysroot que viva bajo la carpeta de
    # SDKs del IDE: el de este .sdk esta en la carpeta de la bateria, y
    # registrarlo lo convertia en un lugar del IDE (escribible por sus
    # escritores) con solo decirlo en el fichero
    raiz_fuera = os.path.join(BASE, 'sysroot-fuera')
    os.makedirs(raiz_fuera, exist_ok=True)
    sdk_file(os.path.join(PROFILES_DIR, 'zzfuera.sdk'), sysroot=raiz_fuera)
    out = srv.call('delphi_paserver', {"command": "reseat-sdk", "sdk": "zzfuera"})
    check('reseat-sdk de un .sdk cuyo sysroot no esta bajo la carpeta de SDKs del IDE: no se asienta y lo dice (PAS-060)',
          mc.es(out, 'SN_PASERVER_SDK_RESEAT_FUERA_FMT') and '"seated":[]' in out.replace(' ', ''), out[:300])
    # el asiento es del registro REAL del IDE (el APPDATA es de mentira, el registro no): si
    # PAS-060 volviera atras, la bateria dejaba un SDK falso en el SDK Manager de quien la
    # corre. Se MIRA (solo lectura) y, si esta, lo quita la propia herramienta (revisor de
    # baterias de la 1.27)
    asentado = asientos_del_ide('zzfuera')
    check('reseat-sdk: ningun asiento zzfuera en el registro del IDE', not asentado, asentado)
    if asentado:
        srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "zzfuera"})
    os.remove(os.path.join(PROFILES_DIR, 'zzfuera.sdk'))
    # --- 6d/6e/6f) el SDK que YA existe se nombra como lo lista profiles (1.19.1,
    # Hermes 15-oct): remove-sdk y reseat-sdk pasaban el nombre por el formador
    # de un nombre NUEVO (SoloAlfanumerico), y AndroidAPI36.1_64bit llegaba como
    # androidapi36164bit, que no existe (PAS-008). Nombres que ningun IDE tiene,
    # en el APPDATA de mentira
    sdk_file(os.path.join(PROFILES_DIR, 'ZzAndroidAPI36.1_64bit.sdk'), platform='Android64')
    out = srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "ZzAndroidAPI36.1_64bit"})
    check('6d remove-sdk de un SDK de Android con punto y guion bajo, como lo lista profiles: PAS-059 '
          '(no PAS-008) y el .sdk sigue',
          mc.rechazado(out) and mc.es(out, 'SR_PASERVER_SDK_NO_ES_NUESTRO_FMT') and
          os.path.exists(os.path.join(PROFILES_DIR, 'ZzAndroidAPI36.1_64bit.sdk')), out[:200])
    os.remove(os.path.join(PROFILES_DIR, 'ZzAndroidAPI36.1_64bit.sdk'))
    sdk_file(os.path.join(PROFILES_DIR, 'zz.lin_64.sdk'))
    out = srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "ZZ.LIN_64"})
    check('6e remove-sdk de un Linux64 con punto y guion bajo, escrito con otras mayusculas: se quita',
          not mc.fallo(out) and '"removed"' in out and
          not os.path.exists(os.path.join(PROFILES_DIR, 'zz.lin_64.sdk')), out[:200])
    # el gemelo de C5 en la rama del FICHERO: un .sdk cuya plataforma no se lee
    # no se quita (se quitaba: la condicion era "hay plataforma y no es Linux64")
    with open(os.path.join(PROFILES_DIR, 'zzsinplat.sdk'), 'w', encoding='utf-8') as f:
        f.write('<Project><PropertyGroup></PropertyGroup></Project>')
    out = srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "zzsinplat"})
    check('6f remove-sdk de un .sdk sin plataforma legible: PAS-059 (unknown) y el .sdk sigue',
          mc.rechazado(out) and mc.es(out, 'SR_PASERVER_SDK_NO_ES_NUESTRO_FMT') and 'unknown' in out and
          os.path.exists(os.path.join(PROFILES_DIR, 'zzsinplat.sdk')), out[:200])
    if os.path.exists(os.path.join(PROFILES_DIR, 'zzsinplat.sdk')):
        os.remove(os.path.join(PROFILES_DIR, 'zzsinplat.sdk'))

    # --- 7) las copias del IDE no crecen sin limite: las 10 ultimas de CADA
    # fichero (revisor de P3: repetir get-sdk copiaba el .sdk cada vez). Un
    # nombre que no existe en ningun IDE de verdad, en el APPDATA de mentira
    for vuelta in range(12):
        sdk_file(os.path.join(PROFILES_DIR, 'zzpurga.sdk'))
        with open(os.path.join(PROFILES_DIR, 'zzpurga.sdk'), 'a', encoding='utf-8') as f:
            f.write('<!-- vuelta %d -->' % vuelta)
        out = srv.call('delphi_paserver', {"command": "remove-sdk", "sdk": "zzpurga"})
    de_purga = sorted(f for f in os.listdir(copias) if f.endswith('-zzpurga.sdk'))
    ultima = open(os.path.join(copias, de_purga[-1]), encoding='utf-8').read() if de_purga else ''
    check('remove-sdk doce veces: quedan las 10 copias mas nuevas de ese .sdk, la ultima la de la vuelta 11',
          len(de_purga) == 10 and 'vuelta 11' in ultima, (len(de_purga), out[:200]))
    # (previas: lo que habia antes del remove-sdk de limpio, de corridas de antes)
    check('...y la purga no toca las copias de OTRO fichero (la de limpio.sdk sigue)',
          len([f for f in os.listdir(copias) if f.endswith('-limpio.sdk') and f not in previas]) == 1,
          os.listdir(copias))

    # --- 8) remove-profile copia el .profile ANTES (se borraba sin copia) ---
    perfil = os.path.join(PROFILES_DIR, 'zzp3perfil.profile')
    with open(perfil, 'w', encoding='utf-8', newline='') as f:
        f.write('<Project><PropertyGroup><Profile_platform>Linux64</Profile_platform>'
                '<Profile_host>192.0.2.1</Profile_host></PropertyGroup></Project>')
    antes = open(perfil, 'rb').read()
    previas = set(os.listdir(copias))
    out = srv.call('delphi_paserver', {"command": "remove-profile", "profile": "zzp3perfil"})
    nuevas = [f for f in os.listdir(copias) if f not in previas and f.endswith('-zzp3perfil.profile')]
    check('remove-profile: el .profile se copia ANTES en la cache, byte a byte, y lo dice (PAS-058)',
          not os.path.exists(perfil) and len(nuevas) == 1 and
          open(os.path.join(copias, nuevas[0]), 'rb').read() == antes and mc.es(out, 'SN_PAS_COPIA_DEL_IDE_FMT'),
          (nuevas, out[:300]))
finally:
    srv.mata()
    # las copias que dejo ESTA bateria, fuera: la cache de las baterias dura entre corridas. En el finally
    # (V48 de la 1.23, C15 del cierre de la 1.28): una corrida que moria a medias las dejaba
    if 'copias' in globals() and os.path.isdir(copias):
        for f in os.listdir(copias):
            if f.endswith(('-limpio.sdk', '-zzpurga.sdk', '-zzp3perfil.profile')):
                os.remove(os.path.join(copias, f))

mc.fin('bateria de SDK')
