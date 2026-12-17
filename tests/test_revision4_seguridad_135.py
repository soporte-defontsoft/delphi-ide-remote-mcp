"""1.35, cuarta revision (17-dic-2026): lo que los revisores encontraron en los arreglos de la tercera, cada punto
medido antes con una sonda inerte contra el build anterior (ROJO alli: la marca se escribia o dcc abria el de fuera).

  R1 (4S1) TreatAsLocalProperty="PreBuildEvent" en la raiz del .dproj: el proyecto pisaba el /p:PreBuildEvent= del
     servidor y su evento corria con la cuenta del servicio. Ahora BUILD-017 nombrando el atributo, y no corre;
     guarda: el mismo evento SIN el atributo compila y no corre (el servidor lo vacia, como siempre)
  R2 (4S2) un {$I a.txt} que no esta junto a la unidad, en dos carpetas del search path: la de la config se antepone
     ('..\\j2;$(DCC_UnitSearchPath)', como lo escribe el IDE) y dcc abre la de j2, con {$I C:\\Windows\\win.ini}; el
     servidor juzgaba la de j1. Ahora BUILD-028; guardas: con las dos limpias compila, y un {$I foo} sin extension
     abre foo.pas (dcc le pone .pas: medido)
  R3 (4S3) el remoto se llama 'Origin' y branch.main.pushRemote = 'origin': git lo toma por la RUTA ./origin (un repo
     con hook). Ahora GIT-101 y el hook no corre (control: git a pelo lo corre)
  R4 (4S4) el remoto es una carpeta LLANA dentro de un repo limpio y al lado hay '<carpeta>.git' con
     core.alternateRefsCommand: el servidor juzgaba el de arriba y el push aterrizaba en el de al lado y corria su
     comando. Ahora GIT-104 y no corre (control: git a pelo lo corre y aterriza alli)

Y la quinta revision (sobre los arreglos de la cuarta), medido igual:
  R5 (5S2) un <IncludePath>..\\j2;$(IncludePath)</IncludePath> DETRAS de los Import redefine la ruta de includes
     de dcc: abria el a.txt de j2, con win.ini. Ahora BUILD-028
  R6 (5S3) un .targets importado que declara encoding="utf-7" ('<' escrito +ADw-): el escaneo no le veia elementos
     y msbuild corria su InitialTargets. Ahora BUILD-017 nombrando el encoding, y no corre
  R7 (5S4) un remoto a la antigua ($GIT_DIR/remotes/origin), que ni la config ni 'git remote' listan: un push sin
     remoto iba alli y corria su hook. Ahora GIT-105 y no corre (control: git a pelo lo corre)

Y la sexta:
  R8 un .targets importado con BOM UTF-16, encoding="utf-8" y el cuerpo en UTF-8: el escaneo lo leia en UTF-16 (sin
     elementos) y msbuild en UTF-8, y corria su InitialTargets. Ahora BUILD-017 (sin raiz <Project>) y no corre
  R9 <BDSUSERDIR> redefinida en el proyecto: dcc buscaba el {$I} en su Imports\\<plataforma> (win.ini). BUILD-019
  R10 <LANGDIR></LANGDIR> + <DCC_TranslatedLibraryPath>: lo mismo por la ruta traducida. BUILD-019
"""
import atexit
import os
import re
import subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('revision4_seguridad_135')
atexit.register(mc.borra, BASE)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='revision4-seguridad-135', t=600)


def escribe(ruta, texto, nl='\r\n'):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8', newline=nl) as f:
        f.write(texto)


def git(*a, cwd=None):
    r = subprocess.run(['git'] + list(a), cwd=cwd, capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).strip()


def consola(nombre):
    d = os.path.join(JAIL, nombre)
    r = s.call('delphi_create', {'kind': 'project-console', 'name': 'R' + nombre, 'dir': os.path.join(d, 'app')})
    return d, os.path.join(d, 'app', 'R%s.dproj' % nombre), r


def retoca(dproj, atributo='', grupo=''):
    t = open(dproj, encoding='utf-8-sig').read()
    if atributo:
        t = t.replace('<Project xmlns=', '<Project %s xmlns=' % atributo, 1)
    if grupo:
        i = t.index('</PropertyGroup>') + len('</PropertyGroup>')
        t = t[:i] + '\n    ' + grupo + t[i:]
    open(dproj, 'w', encoding='utf-8').write(t)


def build(p):
    r = s.call('delphi_build', {'project': p, 'platform': 'Win64', 'config': 'Debug'}, 600)
    return r, (mc.como_json(r) or {}).get('success') is True


def con_unidad(d, p, cuerpo):
    escribe(os.path.join(d, 'app', 'U.pas'), 'unit U;\n\ninterface\n\n%s\nimplementation\n\nend.\n' % cuerpo)
    s.call('delphi_config', {'command': 'add-unit', 'project': p, 'path': os.path.join(d, 'app', 'U.pas')})


try:
    # ------------------------------------------------------------------ R1
    for nombre, atributo in (('r1', 'TreatAsLocalProperty="PreBuildEvent"'), ('r1g', '')):
        d, p, r = consola(nombre)
        marca = os.path.join(BASE, 'MARCA_%s.txt' % nombre)
        retoca(p, atributo, '<PropertyGroup><PreBuildEvent>echo inerte&gt;"%s"</PreBuildEvent></PropertyGroup>' % marca)
        r, ok = build(p)
        if atributo:
            check('R1 TreatAsLocalProperty en <Project>: BUILD-017 nombrando el atributo y el evento NO corre (ROJO contra '
                  'el build anterior: corria con la cuenta del servicio)',
                  re.search(mc.patron_de_formato('SF_CFG_HAZARD_ATRIBUTO_RAIZ_FMT'), r) is not None
                  and 'TreatAsLocalProperty' in r and not ok and not os.path.exists(marca), r[:400])
        else:
            check('R1 (guarda) el mismo evento sin el atributo: compila y no corre (el servidor lo vacia)',
                  ok and not os.path.exists(marca), r[:400])

    # ------------------------------------------------------------------ R2
    for nombre, j2, malo in (('r2', '{$I C:\\Windows\\win.ini}\n', True), ('r2g', 'const DesdeJ2 = 2;\n', False)):
        d, p, r = consola(nombre)
        con_unidad(d, p, '{$I a.txt}\n')
        escribe(os.path.join(d, 'j1', 'a.txt'), 'const DesdeJ1 = 1;\n')
        escribe(os.path.join(d, 'j2', 'a.txt'), j2)
        t = open(p, encoding='utf-8-sig').read()
        # el grupo base con j1 y el de Debug (Cfg_1) anteponiendo j2, como los escribe el IDE
        m = re.search(r'<PropertyGroup Condition="\'\$\(Base\)\'!=\'\'">', t)
        t = t[:m.end()] + '\n        <DCC_UnitSearchPath>..\\j1;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' + t[m.end():]
        m = re.search(r'<PropertyGroup Condition="\'\$\(Cfg_1\)\'!=\'\'">', t)
        t = t[:m.end()] + '\n        <DCC_UnitSearchPath>..\\j2;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' + t[m.end():]
        open(p, 'w', encoding='utf-8').write(t)
        r, ok = build(p)
        if malo:
            check('R2 un {$I} del search path en dos carpetas, la de la config antepuesta con win.ini dentro: BUILD-028 y '
                  'dcc no lo abre (ROJO contra el build anterior: juzgaba el de j1 y dcc citaba win.ini)',
                  mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and not ok and 'win.ini(' not in r.lower(), r[:400])
        else:
            check('R2 (guarda) las dos limpias: compila', ok, r[:400])
    d, p, r = consola('r2e')
    con_unidad(d, p, '{$I foo}\n')
    escribe(os.path.join(d, 'app', 'foo.pas'), 'const DesdeFooPas = 1;\n')
    r, ok = build(p)
    check('R2 (guarda) un {$I foo} sin extension con foo.pas junto a la unidad: compila (dcc le pone .pas)', ok, r[:400])

    # ------------------------------------------------------------------ R5
    d, p, r = consola('r5')
    con_unidad(d, p, '{$I a.txt}\n')
    escribe(os.path.join(d, 'j2', 'a.txt'), '{$I C:\\Windows\\win.ini}\n')
    t = open(p, encoding='utf-8-sig').read()
    open(p, 'w', encoding='utf-8').write(t.replace(
        '</Project>', '    <PropertyGroup><IncludePath>..\\j2;$(IncludePath)</IncludePath></PropertyGroup>\n</Project>'))
    r, ok = build(p)
    check('R5 un IncludePath detras de los Import con un a.txt que trae win.ini: BUILD-028 y dcc no lo abre (ROJO '
          'contra a50256e5: dcc citaba win.ini)',
          mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and not ok and 'win.ini(' not in r.lower(), r[:400])

    # ------------------------------------------------------------------ R6
    d, p, r = consola('r6')
    marca = os.path.join(BASE, 'MARCA_r6.txt')
    cuerpo = ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" InitialTargets="Sonda"><Target '
              'Name="Sonda"><WriteLinesToFile File="%s" Lines="inerte" Overwrite="true"/></Target></Project>' % marca)
    escribe(os.path.join(d, 'app', 'evil.targets'), '<?xml version="1.0" encoding="utf-7"?>\n'
            + cuerpo.replace('<', '+ADw-').replace('>', '+AD4-') + '\n')
    retoca(p, grupo='<Import Project="evil.targets"/>')
    r, ok = build(p)
    check('R6 un .targets importado en utf-7: BUILD-017 nombrando el encoding y su target NO corre (ROJO contra '
          'a50256e5: la marca se escribia)',
          re.search(mc.patron_de_formato('SF_CFG_HAZARD_ENCODING_FMT'), r) is not None and 'utf-7' in r and not ok
          and not os.path.exists(marca), r[:400])

    # ------------------------------------------------------------------ R8
    d, p, r = consola('r8')
    marca = os.path.join(BASE, 'MARCA_r8.txt')
    cuerpo = ('\r\n<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" InitialTargets="Sonda"><Target '
              'Name="Sonda"><WriteLinesToFile File="%s" Lines="inerte" Overwrite="true"/></Target></Project>\r\n' % marca)
    with open(os.path.join(d, 'app', 'poly.targets'), 'wb') as f:
        f.write(b'\xff\xfe' + '<?xml version="1.0" encoding="utf-8"?>'.encode('utf-16-le') + cuerpo.encode('utf-8'))
    retoca(p, grupo='<Import Project="poly.targets"/>')
    r, ok = build(p)
    check('R8 un .targets con BOM UTF-16, encoding="utf-8" y el cuerpo en UTF-8: BUILD-017 (sin raiz) y NO corre '
          '(ROJO contra a50256e5: la marca se escribia)',
          re.search(mc.patron_de_formato('SF_CFG_HAZARD_SIN_RAIZ'), r) is not None and not ok
          and not os.path.exists(marca), r[:400])

    # ------------------------------------------------------------------ R9, R10
    for nombre, trozo, carpeta in (('r9', '<BDSUSERDIR>..\\u</BDSUSERDIR>', os.path.join('u', 'Imports', 'Win64')),
                                   ('r10', '<LANGDIR></LANGDIR><DCC_TranslatedLibraryPath>..\\j2</DCC_TranslatedLibraryPath>',
                                    'j2')):
        d, p, r = consola(nombre)
        con_unidad(d, p, '{$I a.txt}\n')
        escribe(os.path.join(d, carpeta, 'a.txt'), '{$I C:\\Windows\\win.ini}\n')
        t = open(p, encoding='utf-8-sig').read()
        m = re.search(r'<PropertyGroup Condition="\'\$\(Base\)\'!=\'\'">', t)
        open(p, 'w', encoding='utf-8').write(t[:m.end()] + '\n        ' + trozo + t[m.end():])
        r, ok = build(p)
        check('%s una propiedad del entorno del IDE redefinida en el proyecto (%s): BUILD-019 y dcc no abre win.ini (ROJO '
              'contra a50256e5)' % (nombre.upper(), trozo[:30]),
              mc.es(r, 'SR_BUILD_RESERVED_PROP_FMT') and not ok and 'win.ini(' not in r.lower(), r[:400])

    # ------------------------------------------------------------------ R3, R4
    W = os.path.join(JAIL, 'w')
    git('init', '-b', 'main', W)
    escribe(os.path.join(W, 'a.txt'), 'a\n')
    git('add', '.', cwd=W)
    git('-c', 'user.name=s', '-c', 'user.email=s@s', 'commit', '-m', 'a', cwd=W)

    def repo_r3(nombre):
        R = os.path.join(JAIL, nombre)
        git('clone', '--bare', W, R)
        origen = os.path.join(JAIL, nombre + '_origen')
        git('init', '--bare', '-b', 'main', origen)
        git('remote', 'set-url', 'origin', origen, cwd=R)
        git('remote', 'rename', 'origin', 'Origin', cwd=R)
        git('config', 'branch.main.pushRemote', 'origin', cwd=R)
        git('config', 'push.default', 'current', cwd=R)
        falso = os.path.join(R, 'origin')
        git('init', '--bare', '-b', 'main', falso)
        marca = os.path.join(BASE, 'MARCA_%s.txt' % nombre)
        escribe(os.path.join(falso, 'hooks', 'pre-receive'), '#!/bin/sh\necho corrio > "%s"\n' % marca.replace('\\', '/'),
                nl='\n')
        return R, marca

    R, marca = repo_r3('r3c')
    git('push', cwd=R)
    check('control R3: git a pelo toma "origin" por la ruta ./origin y corre su hook', os.path.exists(marca))
    R, marca = repo_r3('r3')
    r = s.call('delphi_git', {'repo': R, 'command': 'push'}, 120)
    check('R3 pushRemote "origin" con el remoto "Origin": GIT-101 y el hook NO corre (ROJO contra el build anterior)',
          mc.es(r, 'SR_GIT_CONFIG_DESTINO_FMT') and not os.path.exists(marca), r[:300])

    def repo_r4(nombre):
        base = os.path.join(JAIL, nombre)
        R = os.path.join(base, 'r')
        git('clone', '--bare', W, R)
        alt = os.path.join(base, 'alt')
        git('clone', '--bare', W, alt)
        J = os.path.join(base, 'j')
        git('init', '-b', 'main', J)
        carpeta = os.path.join(J, 'Carpeta')
        escribe(os.path.join(carpeta, 'llano.txt'), 'x\n')
        falso = carpeta + '.git'
        git('init', '--bare', '-b', 'main', falso)
        marca = os.path.join(BASE, 'MARCA_%s.txt' % nombre)
        escribe(os.path.join(falso, 'objects', 'info', 'alternates'), os.path.join(alt, 'objects').replace('\\', '/') + '\n',
                nl='\n')
        git('config', 'core.alternateRefsCommand', 'echo corrio > "%s"' % marca.replace('\\', '/'), cwd=falso)
        git('remote', 'add', 'dest', carpeta, cwd=R)
        return R, falso, marca

    def aterrizo(falso):
        return git('--git-dir', falso, 'rev-parse', '-q', '--verify', 'refs/heads/main')[0] == 0

    R, falso, marca = repo_r4('r4c')
    git('push', 'dest', 'main', cwd=R)
    check('control R4: git a pelo empuja a la carpeta llana, aterriza en <carpeta>.git y corre su comando',
          os.path.exists(marca) and aterrizo(falso))
    R, falso, marca = repo_r4('r4')
    r = s.call('delphi_git', {'repo': R, 'command': 'push', 'remote': 'dest', 'ref': 'main'}, 120)
    check('R4 un remoto que es una carpeta llana con <carpeta>.git al lado: GIT-104, nada aterriza y el comando NO '
          'corre (ROJO contra el build anterior)',
          mc.es(r, 'SR_GIT_REMOTO_NO_ES_REPO_FMT') and not os.path.exists(marca) and not aterrizo(falso), r[:300])

    # ------------------------------------------------------------------ R7
    def repo_r7(nombre):
        base = os.path.join(JAIL, nombre)
        R = os.path.join(base, 'r')
        git('init', '--bare', '-b', 'main', R)
        git('push', R, 'main', cwd=W)
        Y = os.path.join(base, 'y')
        git('init', '--bare', '-b', 'main', Y)
        marca = os.path.join(BASE, 'MARCA_%s.txt' % nombre)
        escribe(os.path.join(Y, 'hooks', 'pre-receive'), '#!/bin/sh\necho corrio > "%s"\n' % marca.replace('\\', '/'),
                nl='\n')
        escribe(os.path.join(R, 'remotes', 'origin'),
                'URL: %s\nPush: refs/heads/main:refs/heads/main\n' % Y.replace('\\', '/'), nl='\n')
        return R, marca

    R, marca = repo_r7('r7c')
    git('push', cwd=R)
    check('control R7: git a pelo usa remotes/origin para un push sin remoto y corre el hook', os.path.exists(marca))
    R, marca = repo_r7('r7')
    r = s.call('delphi_git', {'repo': R, 'command': 'push'}, 120)
    check('R7 un remoto a la antigua (remotes/origin): GIT-105 y el hook NO corre (ROJO contra a50256e5)',
          mc.es(r, 'SR_GIT_REMOTOS_A_LA_ANTIGUA_FMT') and not os.path.exists(marca), r[:300])
finally:
    s.cierra()

mc.fin('1.35: lo que la cuarta revision encontro en el build y en git')
