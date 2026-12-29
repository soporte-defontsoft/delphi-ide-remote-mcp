"""1.37.0: lo del build y los proyectos que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault),
medido el 22-dic-2026 y rojo contra la 1.36.2.

  C1 la SEGUNDA plataforma Android de un proyecto recibe sus claves y sus jars: su Deploy sale (caia en E8712). NOTA si
     esta maquina no despliega la primera (sin SDK de Android)
  C2 un hermano que compila con <SharedLib> y $(SharedLib) de ruta, y otro con %20: references los ve (rename los rompia)
  C4 set-output de un paquete mueve tambien su .bpl y su .dcp (decia que si y no)
  C7 una configuracion con acento (Produccion) compila (BUILD-015)
  C8 add-project de "Ventas (copia).dproj": el grupo sigue cargando en msbuild (MSB5016)

Usage:  python tests/python/test_paisaje_137_build.py [path-to-DelphiLspMcp.exe]
"""
import glob, os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('paisaje_137_build'))
J = os.path.join(BASE, 'jail')
os.makedirs(J)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J}), nombre='paisaje-137-build', t=1500)


def crea(kind, n):
    d = os.path.join(J, n)
    r = s.call('delphi_create', {'kind': kind, 'name': n, 'dir': d}, t=180)
    p = os.path.join(d, n + '.dproj')
    if not os.path.exists(p):
        raise RuntimeError('no se creo %s: %s' % (n, r[:300]))
    return d, p


def lee(p):
    return open(p, encoding='utf-8-sig').read()


def pon(p, x):
    with open(p, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(x)


def cfg(**k):
    return s.call('delphi_config', k, t=300)


def build(p, **k):
    return s.call('delphi_build', dict(dict(project=p, platform='Win64'), **k), t=1200)


def bien(r):
    return (mc.como_json(r) or {}).get('success') is True


try:
    # C2
    for carpeta in ('Shared', 'Con Blanco'):
        os.makedirs(os.path.join(J, carpeta))
    U = os.path.join(J, 'Shared', 'UComun.pas')
    FUENTE = ('unit %s;\r\ninterface\r\nfunction %s(A: Integer): Integer;\r\nimplementation\r\nfunction %s(A: Integer): Integer;\r\n'
              'begin\r\n  Result := A;\r\nend;\r\nend.\r\n')
    U2 = os.path.join(J, 'Con Blanco', 'UBlanco.pas')
    mc.escribe_bytes(U, (FUENTE % ('UComun', 'Suma', 'Suma')).encode())
    mc.escribe_bytes(U2, (FUENTE % ('UBlanco', 'Resta', 'Resta')).encode())
    for n, props, ruta, unidad, fn in (('PUno', '', r'..\Shared', 'UComun', 'Suma'),
                                       ('PDos', r'<SharedLib>..\Shared</SharedLib>', '$(SharedLib)', 'UComun', 'Suma'),
                                       ('PTres', '', r'..\Con%20Blanco', 'UBlanco', 'Resta')):
        d, p = crea('project-console', n)
        t = lee(p)
        i = t.index('<Import ')
        pon(p, t[:i] + '<PropertyGroup>%s<DCC_UnitSearchPath>%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>\r\n    '
            % (props, ruta) + t[i:])
        f = os.path.join(d, 'U%s.pas' % n)
        mc.escribe_bytes(f, ('unit U%s;\r\ninterface\r\nuses %s;\r\nfunction F: Integer;\r\nimplementation\r\nfunction F: Integer;\r\n'
                             'begin\r\n  Result := %s(1);\r\nend;\r\nend.\r\n' % (n, unidad, fn)).encode())
        cfg(command='add-unit', project=p, path=f)
        check('C2 (preparacion) %s compila' % n, bien(build(p)), '')
    for uni, quien in ((U, ('UPUno.pas', 'UPDos.pas')), (U2, ('UPTres.pas',))):
        r = ''
        for _ in range(6):
            r = s.call('delphi_references', {'path': uni, 'line': 2, 'character': 10}, t=600)
            if not mc.es(r, 'SR_LSP_ENGINE_STOPPED'):  # el motor, parado a medias: repetir
                break
        check('C2 references de %s ve a sus consumidores: %s (ROJO: el de la propiedad y el del %%20, no)'
              % (os.path.basename(uni), ', '.join(quien)), all(q in str(mc.como_json(r).get('confirmed')) for q in quien), r[:700])

    # ...y fix-references no da por perdida una ruta con $(Platform) y $(Config) que existe
    d, p = crea('project-console', 'PRutas')
    for pl in ('Win32', 'Win64'):
        os.makedirs(os.path.join(J, 'libp', pl, 'Debug'))
    t = lee(p)
    i = t.index('<Import ')
    pon(p, t[:i] + r'<PropertyGroup><LibP>..\libp\Win32;..\nohay</LibP><DCC_UnitSearchPath>..\libp\$(Platform)\$(Config);$(LibP);'
        '..\\perdida;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>\r\n    ' + t[i:])
    r = cfg(command='fix-references', project=p)
    check('C2 control: fix-references nombra solo la ruta que no existe',
          mc.es(r, 'SN_ARREGLA_RUTAS_FMT') and 'perdida' in r and '$(Platform)' not in r and '$(LibP)' not in r, r[:500])

    # C4
    d, p = crea('project-package', 'PPaq')
    r = cfg(command='set-output', project=p, output='Compiled')
    ok = bien(build(p))
    donde = sorted(os.path.relpath(f, d).lower() for e in ('bpl', 'dcp') for f in glob.glob(os.path.join(d, '**', '*.' + e), recursive=True))
    check('C4 set-output de un paquete: el .bpl y el .dcp en su carpeta nueva, y lo dice (ROJO: en Win64\\Debug)',
          ok and donde == ['compiled\\win64\\debug\\ppaq.bpl', 'compiled\\win64\\debug\\ppaq.dcp'] and 'DCC_BplOutput' in r, (donde, r[:500]))

    # C7
    CFG = 'Producci\u00f3n'
    d, p = crea('project-console', 'PConf')
    pon(p, lee(p).replace('Include="Release"', 'Include="%s"' % CFG).replace("'$(Config)'=='Release'", "'$(Config)'=='%s'" % CFG))
    r = build(p, config=CFG)
    check('C7 una configuracion con acento compila (ROJO: BUILD-015)', bien(r) and glob.glob(os.path.join(d, 'Win64', CFG, '*.exe')), r[:400])
    r = build(p, config='Mala"; calc')
    check('C7 control: una con comillas y punto y coma, negada', mc.abre(r, 'SR_BUILD_CONFIG_FMT'), r[:300])

    # C8
    d, p = crea('project-console', 'Ventas')
    q = os.path.join(d, 'Ventas (copia).dproj')
    pon(q, lee(p))
    g = os.path.join(J, 'G.groupproj')
    with open(g, 'w', encoding='utf-8', newline='') as f:
        f.write('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\r\n    <PropertyGroup>\r\n        <ProjectGuid>'
                '{11111111-2222-3333-4444-555555555555}</ProjectGuid>\r\n    </PropertyGroup>\r\n    <ItemGroup>\r\n    </ItemGroup>\r\n'
                + ''.join('    <Target Name="%s">\r\n        <CallTarget Targets=""/>\r\n    </Target>\r\n' % x for x in ('Build', 'Clean', 'Make'))
                + '</Project>\r\n')
    r = cfg(command='add-project', project=g, path=q)
    nombres = re.findall(r'<Target Name="([^"]+)"', lee(g))
    check('C8 add-project de "Ventas (copia)": ningun target con un caracter que msbuild niega (ROJO: MSB5016)',
          not mc.fallo(r) and len(nombres) == 6 and not any(c in n for n in nombres for c in '$@()%*?.'), (nombres, r[:300]))
    r = cfg(command='remove-project', project=g, path=q)
    check('C8 ...y remove-project lo quita con sus targets', not mc.fallo(r) and len(re.findall('<Target Name=', lee(g))) == 3 and
          'Ventas' not in lee(g), (r[:300], lee(g)[-700:]))

    # C1
    d, p = crea('project-fmx', 'PAnd')
    cfg(command='add-platform', project=p, platform='Android')
    r = build(p, platform='Android', target='Deploy')
    # si no hay SDK de Android, no se mide; con el, el primer Deploy tiene que salir: "esta maquina no despliega" lo decia
    # el propio servidor que se prueba (revisor de baterias de la 1.38)
    if not mc.sdk_por_defecto(s.call, 'Android'):
        print('NOTA: C1 no se mide: esta maquina no tiene un SDK de Android')
    elif not bien(r):
        check('C1 (preparacion) el Deploy de Android sale', False, r[:400])
    else:
        cfg(command='add-platform', project=p, platform='Android64')
        r = build(p, platform='Android64', target='Deploy')
        check('C1 el Deploy de la segunda plataforma Android sale, con sus jars (ROJO: E8712)',
              bien(r) and len(re.findall('<EnabledSysJars', lee(p))) == 2, r[:600])
    # ...y con unas claves del proyecto sin minSdkVersion, un grupo nuestro, no uno por Deploy
    d, p = crea('project-fmx', 'PClaves')
    cfg(command='add-platform', project=p, platform='Android')
    t = lee(p)
    i = t.index('<Import ')
    pon(p, t[:i] + "<PropertyGroup Condition=\"'$(Platform)'=='Android'\"><VerInfo_Keys>package=com.prueba.claves;apiKey=</VerInfo_Keys>"
        '</PropertyGroup>\r\n    ' + t[i:])
    grupos = []
    for _ in range(2):
        r = build(p, platform='Android', target='Deploy')
        grupos.append(lee(p).count('<EnabledSysJars'))
    check('C1 control: dos Deploy con claves propias sin minSdkVersion, un solo grupo', grupos == [1, 1], (grupos, r[:300]))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.37.0: el build y los proyectos, de la pasada del paisaje sobre todo src')
