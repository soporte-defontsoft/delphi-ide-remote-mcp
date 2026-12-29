"""1.35, tercera revision (17-dic-2026): lo que los revisores encontraron en el build y en git, cada punto medido
antes con una sonda inerte contra el build anterior (ROJO alli: la marca se escribia o el valor volvia).

  T1 (S1a) PlatformSDK de un "SDK" del agente en un grupo con Condition="Exists(...)": el build va (PlatformSDK es
     una global que pone el servidor) y el target del agente NO corre
  T2 (S1c) ImportEnvOptions=false + DefaultPlatformSDK: BUILD-019 (propiedades reservadas del IDE) y no corre
  T3 (S5) {$I a.txt} que dcc encuentra por DCC_UnitSearchPath, con {$I C:\\Windows\\win.ini} dentro: BUILD-028 y dcc
     no lo abre; guarda: un a.txt inocente por el mismo camino compila
  T4 (S6 y D5 de la 1.35) una variable que el servidor recibio de su PADRE y la cuenta no define ya no llega a msbuild
     por DCC_UnitAlias (era una guarda al reves hasta 41e0f2fd); T4b (guarda) una del sistema, si. Lo de la cuenta
     (HKCU\\Environment) no se mide aqui: una bateria nunca escribe en el
     registro (test_paisaje). Lo mide LspTests.Motor (la regla, QueHaceLaCuenta / LineasSinLasDeLaCuenta), test_paisaje
     (msbuild con EntornoSinLaCuenta) y, en vivo, la sonda del 17-dic-2026 con una variable inerte de la cuenta: su
     valor volvia en un F2613 con el build anterior y no con este
  T5 (S3) push a un remoto carpeta llamado 'x=y': GIT-102 y su hook no corre (control: git a pelo lo corre)
  T6 (S4) push a un remoto carpeta con core.alternateRefsCommand en SU config: GIT-103 y no corre
  T7 (L2) push sin remoto con branch.main.pushRemote = una ruta: GIT-101 y su hook no corre; guarda: pushRemote =
     un remoto del repo empuja
"""
import atexit
import os
import re
import subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('revision3_seguridad_135')
atexit.register(mc.borra, BASE)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV)
OTRA, VOTRA = 'SONDA_DEL_SERVIDOR_R3', 'ValorInerteDelServidorR3'
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, OTRA: VOTRA}), nombre='revision3-seguridad-135', t=600)


def escribe(ruta, texto, nl='\r\n'):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8', newline=nl) as f:
        f.write(texto)


def git(*a, cwd=None):
    r = subprocess.run(['git'] + list(a), cwd=cwd, capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).strip()


def con_grupo(dproj, grupo):
    """El .dproj con un PropertyGroup mas detras del primero (lo que un agente puede escribir a mano)."""
    texto = open(dproj, encoding='utf-8-sig').read()
    i = texto.index('</PropertyGroup>') + len('</PropertyGroup>')
    open(dproj, 'w', encoding='utf-8').write(texto[:i] + '\n    ' + grupo + texto[i:])


def consola(nombre, sub='app'):
    d = os.path.join(JAIL, nombre)
    r = s.call('delphi_create', {'kind': 'project-console', 'name': 'R' + nombre, 'dir': os.path.join(d, sub)})
    return d, os.path.join(d, sub, 'R%s.dproj' % nombre), r


def sdk_del_agente(d, nombre):
    marca = os.path.join(BASE, 'MARCA_%s.txt' % nombre)
    sdk = os.path.join(d, 'evil.sdk')
    escribe(sdk, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" InitialTargets="Sonda">\n'
                 '  <Target Name="Sonda"><WriteLinesToFile File="%s" Lines="inerte" Overwrite="true"/></Target>\n'
                 '</Project>\n' % marca)
    # bastantes '..' para quedarse en la raiz de la unidad desde $(APPDATA)\Embarcadero\BDS\37.0 Y desde la carpeta
    # del proyecto (con 14 no llegaban desde una carpeta temporal honda: la puerta de lecturas la negaba por estar
    # fuera, BUILD-050, y T1 no media S1), y el resto
    return '..\\' * 30 + os.path.splitdrive(sdk)[1].lstrip('\\'), marca


try:
    # ------------------------------------------------------------------ T1, T2
    d, p, r = consola('t1')
    rel, marca = sdk_del_agente(d, 't1')
    con_grupo(p, '<PropertyGroup Condition="Exists(\'Rt1.dproj\')"><PlatformSDK>%s</PlatformSDK></PropertyGroup>' % rel)
    # los '..' suben desde $(APPDATA): solo llegan al fichero del agente si estan en la MISMA unidad; si no, T1 pasaria
    # sin medir nada (revisor del paisaje, ronda 4)
    if os.path.splitdrive(os.environ.get('APPDATA', ''))[0].lower() != os.path.splitdrive(BASE)[0].lower():
        print('NOTA: T1 no se mide: APPDATA y la carpeta de la bateria estan en unidades distintas')
    else:
        r = s.call('delphi_build', {'project': p, 'platform': 'Win64'}, 600)
        check('T1 un PlatformSDK del agente bajo Condition=Exists(): el build va y su target NO corre (ROJO contra el '
              'build anterior: la marca se escribia)',
              (mc.como_json(r) or {}).get('success') is True and not os.path.exists(marca), r[:400])
    d, p, r = consola('t2')
    rel, marca = sdk_del_agente(d, 't2')
    con_grupo(p, '<PropertyGroup><ImportEnvOptions>false</ImportEnvOptions><DefaultPlatformSDK>%s</DefaultPlatformSDK>'
                 '</PropertyGroup>' % rel)
    r = s.call('delphi_build', {'project': p, 'platform': 'Win64'}, 600)
    check('T2 ImportEnvOptions=false + DefaultPlatformSDK: BUILD-019 y su target NO corre (ROJO: corria)',
          mc.es(r, 'SR_BUILD_RESERVED_PROP_FMT') and not os.path.exists(marca), r[:300])

    # ------------------------------------------------------------------ T3
    for nombre, dentro, malo in (('t3', '{$I C:\\Windows\\win.ini}\n', True),
                                 ('t3b', 'const DesdeElSearchPath = 1;\n', False)):
        d, p, r = consola(nombre)
        escribe(os.path.join(d, 'app', 'U.pas'), 'unit U;\n\ninterface\n\nimplementation\n\n{$I a.txt}\n\nend.\n')
        escribe(os.path.join(d, 'incs', 'a.txt'), dentro)
        s.call('delphi_config', {'command': 'add-unit', 'project': p, 'path': os.path.join(d, 'app', 'U.pas')})
        con_grupo(p, '<PropertyGroup><DCC_UnitSearchPath>..\\incs;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'
                     '</PropertyGroup>')
        r = s.call('delphi_build', {'project': p, 'platform': 'Win64'}, 600)
        if malo:
            check('T3 un {$I a.txt} hallado por el search path con un {$I} de fuera dentro: BUILD-028 y dcc no lo abre '
                  '(ROJO: dcc citaba win.ini)', mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and 'win.ini(' not in r.lower(),
                  r[:300])
        else:
            check('T3 (guarda) uno inocente por el mismo camino compila', (mc.como_json(r) or {}).get('success') is True,
                  r[:300])

    # ------------------------------------------------------------------ T4, T4b
    def alias_de(nombre, variable):
        """Una consola cuyo uses nombra Sonda, alias de $(variable): su F2613 dice lo que msbuild vio."""
        _d, _p, _r = consola(nombre, sub='.')
        con_grupo(_p, '<PropertyGroup><DCC_UnitAlias>Sonda=$(%s);$(DCC_UnitAlias)</DCC_UnitAlias></PropertyGroup>'
                  % variable)
        _dpr = _p[:-6] + '.dpr'
        _t = open(_dpr, encoding='utf-8-sig').read()
        open(_dpr, 'w', encoding='utf-8').write(_t.replace('uses\r\n', 'uses\r\n  Sonda,\r\n', 1)
                                                .replace('uses\n', 'uses\n  Sonda,\n', 1))
        return s.call('delphi_build', {'project': _p, 'platform': 'Win64'}, 600)
    # (por el F2613 de dcc: la unidad con su valor; una negativa de la puerta que lo citara no lo mide).
    # D5 de la 1.35 (4S5 de los revisores): msbuild ve lo que Windows da a la cuenta del servidor, no lo que
    # el proceso recibio de su padre (una consola con un secreto, un Environment del SCM, el python de esta
    # bateria). Hasta 41e0f2fd era una guarda al reves: la regla de S6 solo quitaba lo de la cuenta
    r = alias_de('t4', OTRA)
    check('T4 una variable que el servidor recibio de su padre y la cuenta no define NO llega a msbuild '
          '(ROJO contra 41e0f2fd: el F2613 citaba su valor)', 'F2613' in r and VOTRA not in r, r[:300])
    r = alias_de('t4b', 'PROCESSOR_ARCHITECTURE')
    # (con el valor que Windows da a msbuild, que es de 32 bits: x86 en una maquina de 64, medido)
    check('T4b (guarda) una variable del SISTEMA si llega: el filtro no deja a msbuild sin lo de Windows',
          'F2613' in r and re.search(r"Unit '(x86|AMD64|ARM64)' not found", r) is not None, r[:300])

    # ------------------------------------------------------------------ T5, T6, T7
    W = os.path.join(JAIL, 'w')
    git('init', '-b', 'main', W)
    escribe(os.path.join(W, 'a.txt'), 'a\n')
    git('add', '.', cwd=W)
    git('-c', 'user.name=s', '-c', 'user.email=s@s', 'commit', '-m', 'a', cwd=W)
    R = os.path.join(JAIL, 'r')
    git('clone', '--bare', W, R)

    def destino(nombre, hook=True):
        y = os.path.join(JAIL, nombre)
        git('init', '--bare', '-b', 'main', y)
        marca = os.path.join(BASE, 'MARCA_%s.txt' % nombre)
        if hook:
            escribe(os.path.join(y, 'hooks', 'pre-receive'),
                    '#!/bin/sh\necho corrio > "%s"\n' % marca.replace('\\', '/'), nl='\n')
        return y, marca

    YC, MC = destino('yc')
    git('push', YC, 'main', cwd=R)
    check('control: git a pelo corre el hook del destino (si no, T5-T7 no medirian nada)', os.path.exists(MC))
    Y5, M5 = destino('y5')
    git('remote', 'add', 'x=y', Y5, cwd=R)
    r = s.call('delphi_git', {'repo': R, 'command': 'push', 'remote': 'x=y', 'ref': 'main'}, 120)
    check('T5 un remoto carpeta llamado x=y: GIT-102 y su hook NO corre (ROJO: corria)',
          mc.es(r, 'SR_GIT_REMOTO_CARPETA_IGUAL_FMT') and not os.path.exists(M5), r[:300])
    git('remote', 'remove', 'x=y', cwd=R)
    Y6, M6 = destino('y6', hook=False)
    ALT = os.path.join(JAIL, 'alt')
    git('clone', '--bare', W, ALT)
    escribe(os.path.join(Y6, 'objects', 'info', 'alternates'), os.path.join(ALT, 'objects').replace('\\', '/') + '\n',
            nl='\n')
    git('config', 'core.alternateRefsCommand', 'echo corrio > "%s"' % M6.replace('\\', '/'), cwd=Y6)
    # control: git a pelo, a OTRO destino igual, SI corre el comando (si no, T6 no mediria nada)
    Y6C, M6C = destino('y6c', hook=False)
    escribe(os.path.join(Y6C, 'objects', 'info', 'alternates'), os.path.join(ALT, 'objects').replace('\\', '/') + '\n',
            nl='\n')
    git('config', 'core.alternateRefsCommand', 'echo corrio > "%s"' % M6C.replace('\\', '/'), cwd=Y6C)
    git('push', Y6C, 'main', cwd=R)
    check('control T6: git a pelo corre el core.alternateRefsCommand del destino', os.path.exists(M6C))
    git('remote', 'add', 'd6', Y6, cwd=R)
    r = s.call('delphi_git', {'repo': R, 'command': 'push', 'remote': 'd6', 'ref': 'main'}, 120)
    check('T6 core.alternateRefsCommand en la config del DESTINO: GIT-103 y NO corre (ROJO: corria)',
          mc.es(r, 'SR_GIT_REMOTO_CARPETA_CONFIG_FMT') and not os.path.exists(M6), r[:300])
    git('remote', 'remove', 'd6', cwd=R)
    Y7, M7 = destino('y7')
    ORIGEN, _ = destino('origen', hook=False)
    git('remote', 'set-url', 'origin', ORIGEN, cwd=R)
    git('config', 'branch.main.pushRemote', Y7.replace('\\', '/'), cwd=R)
    git('config', 'push.default', 'current', cwd=R)
    r = s.call('delphi_git', {'repo': R, 'command': 'push'}, 120)
    check('T7 push sin remoto con branch.main.pushRemote = una ruta: GIT-101 y su hook NO corre (ROJO: corria)',
          mc.es(r, 'SR_GIT_CONFIG_DESTINO_FMT') and not os.path.exists(M7), r[:300])
    git('config', 'branch.main.pushRemote', 'origin', cwd=R)
    r = s.call('delphi_git', {'repo': R, 'command': 'push'}, 120)
    check('T7 (guarda) pushRemote = un remoto del repo: empuja como antes', not mc.fallo(r) and 'main -> main' in r,
          r[:300])
finally:
    s.cierra()

mc.fin('1.35: lo que la tercera revision encontro en el build y en git')
