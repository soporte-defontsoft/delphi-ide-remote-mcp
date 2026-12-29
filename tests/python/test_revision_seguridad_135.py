"""1.35, revision entera (17-dic-2026): lo que la jaula y el "el agente no ejecuta nada" dejaban pasar.

Cada punto MEDIDO antes de arreglarlo, con una sonda inerte contra produccion (la 1.34 con lo de la 1.35 hasta ese
dia); cada check, ROJO contra ese build.

  S1 un .deployproj escrito por el agente, que el .dproj aun no importaba (un FMX de delphi_create), con un
     <Target> de InitialTargets: el Deploy de Android lo importaba DESPUES del escaneo (EnsureDeployManifest) y
     msbuild corria el target con la cuenta del servicio (la sonda dejo su fichero). Ahora la negativa de peligro
     (BUILD-hazard) y ningun fichero
  S2 un {$I} dentro de un {$I}: un .inc de la jaula que incluye C:\\Windows\\win.ini. Se juzgaba un nivel y dcc
     citaba lo de fuera en su error. Ahora INCLUDE_OUTSIDE y msbuild ni arranca
  S3 (guarda) un {$I} anidado de DENTRO compila: dcc abre su relativo desde la carpeta de la UNIDAD (medido:
     lib\\U.pas -> {$I U.inc} -> {$I sub\\A.inc} -> {$I B.inc} abre lib\\B.inc, y sin el no cae a lib\\sub\\B.inc)
  S4 preview con style= de un fichero llamado paquetes.lst (un estilo de verdad): su copia en la etapa, con el
     nombre del agente y la ultima, pisaba la lista de paquetes que carga el ayudante ("packages 0/6104" frente a
     110/150). Ahora los paquetes conocidos son los de siempre
  S5 push a un remoto CARPETA con un hook pre-receive: el receive-pack del destino leia SU configuracion y corria
     SU hook (git quita nuestros -c del transporte local). Ahora el push llega y el hook no corre
  S6 un test en su contenedor (delphi_test) veia el entorno de la cuenta del servicio menos DELPHI_MCP_*: medido
     contra produccion, DELPHI_MCP131_TOKEN (una variable de usuario de la cuenta). Ahora el del sistema
     (CreateEnvironmentBlock sin token): una variable que solo tiene el servidor no llega; S6b (guarda) las del
     sistema si (SystemRoot), y el test corre
"""
import atexit
import glob
import os
import shutil
import subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('revision_seguridad_135')
atexit.register(mc.borra, BASE)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
# S6: una variable que solo tiene el servidor (como las de usuario de la cuenta del servicio)
SECRETO = 'SECRETO_DE_LA_CUENTA_135'
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_ALLOW_TESTS': '1', SECRETO: 'inerte'}),
             nombre='revision-seguridad-135', t=600)


def escribe(ruta, texto):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8', newline='\r\n') as f:
        f.write(texto)


def git(*args, cwd=None):
    return subprocess.run(['git'] + list(args), cwd=cwd, capture_output=True, text=True)


try:
    # ------------------------------------------------------------------ S1
    D1 = os.path.join(JAIL, 's1')
    r = s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Rs1', 'dir': D1})
    P1 = os.path.join(D1, 'Rs1.dproj')
    r2 = s.call('delphi_config', {'command': 'add-platform', 'project': P1, 'platform': 'Android64'})
    check('fixture S1: un FMX con Android64 que no importa su .deployproj',
          not mc.fallo(r) and not mc.fallo(r2) and 'deployproj' not in mc.lee(P1).lower(), (r[:200], r2[:200]))
    SONDA1 = os.path.join(D1, 'sonda_s1.txt')
    escribe(os.path.join(D1, 'Rs1.deployproj'),
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" InitialTargets="SondaS1">\n'
            '    <Target Name="SondaS1">\n'
            '        <WriteLinesToFile File="$(MSBuildProjectDirectory)\\sonda_s1.txt" Lines="inerte" Overwrite="true"/>\n'
            '    </Target>\n'
            '</Project>\n')
    r = s.call('delphi_build', {'project': P1, 'platform': 'Android64', 'target': 'Deploy'}, 600)
    check('S1 un .deployproj con un <Target> propio, importado por el Deploy tras el escaneo: la negativa de peligro '
          'y el target NO corre (ROJO contra la 1.34: la sonda escribia su fichero)',
          mc.es(r, 'SR_BUILD_HAZARD_FMT') and not os.path.exists(SONDA1), (r[:400], os.path.exists(SONDA1)))

    # ------------------------------------------------------------------ S2 / S3
    D2 = os.path.join(JAIL, 's2')
    r = s.call('delphi_create', {'kind': 'project-console', 'name': 'Rs2', 'dir': os.path.join(D2, 'app')})
    P2 = os.path.join(D2, 'app', 'Rs2.dproj')
    LIB = os.path.join(D2, 'lib')
    escribe(os.path.join(LIB, 'ULib.pas'), 'unit ULib;\n\ninterface\n\nimplementation\n\n{$I U.inc}\n\nend.\n')
    escribe(os.path.join(LIB, 'U.inc'), '{$I C:\\Windows\\win.ini}\n')
    r2 = s.call('delphi_config', {'command': 'add-unit', 'project': P2, 'path': os.path.join(LIB, 'ULib.pas')})
    check('fixture S2: una consola con una unidad de otra carpeta de la jaula', not mc.fallo(r) and not mc.fallo(r2),
          (r[:200], r2[:200]))
    r = s.call('delphi_build', {'project': P2, 'platform': 'Win64'}, 600)
    check('S2 un {$I} de fuera dentro de un {$I} de dentro: INCLUDE_OUTSIDE y dcc no lo abre (ROJO contra la 1.34: '
          'compilaba y el error citaba win.ini)',
          mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and 'win.ini(' not in r.lower(), r[:400])
    # S3: el anidado de dentro, desde la carpeta de la unidad
    escribe(os.path.join(LIB, 'U.inc'), '{$I sub\\A.inc}\n')
    escribe(os.path.join(LIB, 'sub', 'A.inc'), '{$I B.inc}\n')
    escribe(os.path.join(LIB, 'B.inc'), 'const DesdeLaUnidad = 1;\n')
    r = mc.como_json(s.call('delphi_build', {'project': P2, 'platform': 'Win64'}, 600)) or {}
    check('S3 (guarda) un {$I} anidado de dentro, que dcc abre desde la carpeta de la unidad, compila como antes',
          r.get('success') is True, str(r)[:400])

    # ------------------------------------------------------------------ S4
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        pass
    D4 = os.path.join(JAIL, 's4')
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Rs4', 'dir': D4})
    F4 = (glob.glob(os.path.join(D4, '*.fmx')) or [''])[0]
    texto = mc.lee(F4)
    escribe(F4, texto.rstrip()[:-3].rstrip() + '\n  object Sonda: TClaseQueNoExisteS4\n  end\nend\n')
    # los estilos de la instalacion activa, por lo que pone su rsvars.bat (BDSCOMMONDIR)
    comun = mc.variable_de_rsvars(lambda tool, args, t=120: s.call(tool, args, t=t), 'BDSCOMMONDIR')
    estilos = glob.glob(os.path.join(comun, 'Styles', '*.style')) if comun else []
    if not estilos:
        print('NOTA: no hay un .style de la instalacion en esta maquina: S4 no se mide')
    else:
        ESTILO = os.path.join(JAIL, 's4estilo', 'paquetes.lst')
        os.makedirs(os.path.dirname(ESTILO))
        shutil.copyfile(estilos[0], ESTILO)
        # por stdio no hay enlace de descarga: la imagen a una carpeta de la jaula (out=)
        OUT4 = os.path.join(JAIL, 's4out') + os.sep
        os.makedirs(OUT4)
        r0 = mc.como_json(s.call('delphi_designer', {'command': 'preview', 'path': F4, 'inline': False,
                                                     'out': OUT4}, 300)) or {}
        r1 = mc.como_json(s.call('delphi_designer', {'command': 'preview', 'path': F4, 'inline': False,
                                                     'out': OUT4, 'style': ESTILO}, 300)) or {}
        conocidos = lambda j: (j.get('packages') or '/').split('/')[-1]
        check('S4 un estilo llamado paquetes.lst no pisa la lista de paquetes del ayudante: los conocidos, los de '
              'siempre (ROJO contra la 1.34: "0/6104", el estilo leido como la lista)',
              conocidos(r0) not in ('', '0') and conocidos(r1) == conocidos(r0),
              (r0.get('packages'), r1.get('packages'), str(r1)[:300]))

    # ------------------------------------------------------------------ S5
    D5 = os.path.join(JAIL, 's5')
    Y = os.path.join(D5, 'Y.git')
    R = os.path.join(D5, 'R')
    MARCA = os.path.join(D5, 'MARCA_DEL_HOOK.txt')
    os.makedirs(D5)
    g1 = git('init', '-q', '--bare', Y)

    # el hook con LF: con CRLF, sh leeria la ruta con un \r y la marca saldria con otro nombre, y S5 pasaria verde
    # corriera o no (L3 de la revision 3 de la 1.35)
    def hook(y):
        with open(os.path.join(y, 'hooks', 'pre-receive'), 'w', encoding='utf-8', newline='\n') as f:
            f.write('#!/bin/sh\necho corrio > "$GIT_DIR/../MARCA_DEL_HOOK.txt"\n')

    hook(Y)
    g2 = git('init', '-q', R)
    g3 = git('-c', 'user.name=x', '-c', 'user.email=x@x', 'commit', '-q', '--allow-empty', '-m', 'a', cwd=R)
    g4 = git('remote', 'add', 'y', Y, cwd=R)
    rama = git('branch', '--show-current', cwd=R).stdout.strip()
    check('fixture S5: un repo con un remoto carpeta (bare) que tiene un hook pre-receive',
          all(g.returncode == 0 for g in (g1, g2, g3, g4)) and rama != '', [g.stderr for g in (g1, g2, g3, g4)])
    # control positivo: el MISMO hook en otro destino, empujado con git a pelo, SI escribe su marca (si no, S5 no
    # mediria nada)
    YC = os.path.join(D5, 'control', 'Yc.git')
    git('init', '-q', '--bare', YC)
    hook(YC)
    git('push', '-q', YC, rama, cwd=R)
    check('control S5: git a pelo corre ese hook (escribe su marca)',
          os.path.exists(os.path.join(D5, 'control', 'MARCA_DEL_HOOK.txt')))
    r = s.call('delphi_git', {'repo': R, 'command': 'push', 'remote': 'y', 'ref': rama}, 120)
    llego = git('--git-dir', Y, 'rev-parse', '--verify', '-q', 'refs/heads/' + rama).returncode == 0
    check('S5 push a un remoto carpeta: llega, y el hook del destino NO corre (ROJO contra la 1.34: corria con la '
          'cuenta del servicio)', not mc.fallo(r) and llego and not os.path.exists(MARCA),
          (r[:300], llego, os.path.exists(MARCA)))

    # ------------------------------------------------------------------ S6
    D6 = os.path.join(JAIL, 's6')
    r = s.call('delphi_create', {'kind': 'project-console', 'name': 'Rs6Tests', 'dir': D6})
    DPR6 = os.path.join(D6, 'Rs6Tests.dpr')
    t = mc.lee(DPR6)
    # solo si existen: nunca un valor
    n = t.replace("    Writeln('Rs6Tests running');",
                  "    if GetEnvironmentVariable('" + SECRETO + "') <> '' then Writeln('SONDA S6 SECRETO EXISTE') "
                  "else Writeln('SONDA S6 SECRETO NO');\n"
                  "    if GetEnvironmentVariable('SystemRoot') <> '' then Writeln('SONDA S6b SYSTEMROOT SI') "
                  "else Writeln('SONDA S6b SYSTEMROOT NO');\n"
                  "    Writeln('PASS s6');")
    escribe(DPR6, n)
    check('fixture S6: un test de consola que dice si ve la variable (nunca su valor)',
          not mc.fallo(r) and n != t, (r[:200], t[-300:]))
    r = s.call('delphi_test', {'command': 'run', 'project': os.path.join(D6, 'Rs6Tests.dproj')}, 600)
    j = mc.como_json(r) or {}
    cola = j.get('outputTail', '')
    check('S6 un test en su contenedor no ve una variable que solo tiene el servidor (ROJO contra la 1.34: la veia, '
          'como DELPHI_MCP131_TOKEN en produccion)',
          j.get('sandboxed') is True and 'SONDA S6 SECRETO NO' in cola, (r[:500]))
    check('S6b (guarda) las del sistema si le llegan (SystemRoot) y el test pasa',
          'SONDA S6b SYSTEMROOT SI' in cola and j.get('passed') == 1, r[:500])
finally:
    s.cierra()

mc.fin('1.35: lo que la revision entera encontro en la jaula y en lo que se ejecuta')
