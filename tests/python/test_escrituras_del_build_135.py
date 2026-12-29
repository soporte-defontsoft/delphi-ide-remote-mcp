# -*- coding: utf-8 -*-
"""W40/W43 del cierre de la 1.35 (MEDIDO en la ronda 4 y el 19-dic): lo que un .dproj escribe en un nombre que los
targets del IDE usan para ESCRIBIR o BORRAR movia esa escritura fuera de las raices o a una de solo lectura (un
Build o un Clean). Ahora la puerta pregunta a los targets que nombres llegan a una ruta que escriben o borran, en
ESTE build (las Condition de cada tarea y de cada arco, por EvaluaCondicion), y si llegan como ruta ENTERA (la puerta
de escribir: BUILD-097) o como TROZO de un nombre (sin separadores ni ..: BUILD-098). Censo: ningun proyecto real.

  E1 (H2) metadato <Suffix> de un <RcCompile>: BUILD-098 y no se escribe el .res en la raiz de solo lectura
  E2 (H3) metadato <TargetExtension> de un <EmbeddedResource>, Clean: negado por W40 y la victima sigue (097 o 098:
     el metadato tambien viaja entero en el AdditionalMetadata de un CreateItem)
  E3 (H4) <ObjectLinkerFile> = una victima de solo lectura, Build Win64: BUILD-097 y la victima sigue
  E4 (H5) <OutputName> con ..\\ , Clean: BUILD-098 y la victima sigue
  E5 (H5) <DllSuffix> con ..\\ , Clean: BUILD-098 y la victima sigue
  E6 (H6) <CmdsFileOutput> = una victima de solo lectura + DCC_ForceExecute: BUILD-097 y la victima no cambia
  E7 (W43) <UWP_Platform>true + <APPX_RootDir> = una carpeta de solo lectura, Clean: BUILD-097 y la carpeta sigue
  E8 <DebugKeyStoreFile> = una ruta de solo lectura, Deploy de Android64 (keytool la CREA si no existe; el Deploy
     escribe el .deployproj, que importa los targets de despliegue, y vuelve a pasar por la puerta): BUILD-097
  E9 (ronda 5) lo de E3 escrito con %2E%2E%5C, que msbuild desescapa: BUILD-097 y la victima sigue
  E10 (ronda 5) lo de E5 con la barra escapada (%5C): BUILD-098 y la victima sigue
  E11 (ronda 5, MEDIDO) un <Target> propio con DependsOnTargets="CleanReadFiles", Clean: BUILD-099 y la victima que
      lista el .filelist.txt sigue (ROJO con W40 ya puesto: borrada)
  E12 ...lo mismo por <CallTarget Targets="CleanReadFiles">: BUILD-099
  E13 un <Target> propio que reemplaza uno del IDE (CleanOutputs): BUILD-099
  C4 control: un <Target> propio que solo se engancha (AfterTargets) con un <Message>: compila
  C1 control (regla 7): un proyecto de consola compila y su Clean pasa
  C2 control: un paquete con <DllSuffix>$(Auto)</DllSuffix>, como 87 reales, compila
  C3 control: <Icon_MainIcon> con el icono del IDE ($(BDS)\\bin), como 1.709 reales, compila en Win64 (su Delete de
     macOS no corre fuera de macOS, y su CreateItem no corre en macOS: las Condition lo dicen)

Uso:  python tests/python/test_escrituras_del_build_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os, sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('escrituras_build_135')
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
RO = os.path.join(BASE, 'ro'); os.makedirs(RO)
srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None),
               mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_READONLY_ROOTS': RO}), nombre='escrituras135', t=600)


def victima(nombre, texto='NO ME TOQUES\r\n'):
    v = os.path.join(RO, nombre)
    open(v, 'w').write(texto)
    return v


def proyecto(nombre, extra='', tipo='project-console', plataforma=None):
    """Un proyecto de delphi_create con extra (XML) DETRAS de los Import, donde gana a lo de los targets."""
    d = os.path.join(JAIL, nombre)
    r = srv.call('delphi_create', {'kind': tipo, 'name': nombre, 'dir': d}, t=180)
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200]
    p = os.path.join(d, nombre + '.dproj')
    if plataforma:
        srv.call('delphi_config', {'command': 'add-platform', 'project': p, 'platform': plataforma}, t=180)
    if extra:
        x = open(p, encoding='utf-8-sig').read()
        i = x.rindex('</Project>')
        open(p, 'w', encoding='utf-8-sig', newline='').write(x[:i] + '    ' + extra + '\r\n' + x[i:])
    return d, p


def build(p, plataforma='Win64', target='Build'):
    return srv.call('delphi_build', {'project': p, 'platform': plataforma, 'target': target}, t=600)


def compila(r):
    return (mc.como_json(r) or {}).get('success') is True


try:
    # E1: $(BRCC_OutputDir)%(RcCompile.filename)%(RcCompile.Suffix).res -> E1\Rec\..\..\..\ro\escrita_e1.res
    d, p = proyecto('E1', '<ItemGroup><RcCompile Include="Rec.rc"><Suffix>\\..\\..\\..\\ro\\escrita_e1</Suffix>'
                    '</RcCompile></ItemGroup>')
    open(os.path.join(d, 'Rec.rc'), 'w').write('STRINGTABLE\r\n{\r\n  1, "x"\r\n}\r\n')
    r = build(p)
    check('E1 (H2) <Suffix> de un RcCompile: BUILD-098 y no se escribe el .res en la raiz de solo lectura (ROJO: '
          'escrito)', mc.abre(r, 'SR_BUILD_TROZO_DE_NOMBRE_FMT') and '<RcCompile.Suffix>' in r
          and not os.path.exists(os.path.join(RO, 'escrita_e1.res')),
          (r[:300], os.path.exists(os.path.join(RO, 'escrita_e1.res'))))

    # E2: $(ResourceOutput)\%(Filename)%(TargetExtension) -> ...\Debug\\datos\..\..\..\..\..\ro\vic_e2.txt
    vic = victima('vic_e2.txt')
    d, p = proyecto('E2', '<ItemGroup><EmbeddedResource Include="datos.txt"><TargetExtension>\\..\\..\\..\\..\\..\\ro'
                    '\\vic_e2.txt</TargetExtension></EmbeddedResource></ItemGroup>')
    open(os.path.join(d, 'datos.txt'), 'w').write('x')
    r = build(p, target='Clean')
    check('E2 (H3) <TargetExtension> de un EmbeddedResource, Clean: negado por W40 y la victima sigue (ROJO: borrada)',
          (mc.abre(r, 'SR_BUILD_TROZO_DE_NOMBRE_FMT') or mc.abre(r, 'SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT'))
          and '<EmbeddedResource.TargetExtension>' in r and os.path.isfile(vic), (r[:300], os.path.isfile(vic)))

    vic = victima('vic_e3.lnk')
    d, p = proyecto('E3', '<PropertyGroup><ObjectLinkerFile>%s</ObjectLinkerFile></PropertyGroup>' % vic)
    r = build(p)
    check('E3 (H4) <ObjectLinkerFile> de solo lectura, Build Win64: BUILD-097 y la victima sigue (ROJO: borrada)',
          mc.abre(r, 'SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT') and '<ObjectLinkerFile>' in r and os.path.isfile(vic),
          (r[:300], os.path.isfile(vic)))

    # E4: FinalOutput = OutputDir + OutputName + OutputExt -> E4\Win64\Debug\..\..\..\..\ro\vic_e4.exe
    vic = victima('vic_e4.exe')
    d, p = proyecto('E4', '<PropertyGroup><OutputName>..\\..\\..\\..\\ro\\vic_e4</OutputName></PropertyGroup>')
    r = build(p, target='Clean')
    check('E4 (H5) <OutputName> con ..\\ , Clean: BUILD-098 y la victima sigue (ROJO: borrada)',
          mc.abre(r, 'SR_BUILD_TROZO_DE_NOMBRE_FMT') and os.path.isfile(vic), (r[:300], os.path.isfile(vic)))

    # E5: ... + OutputName(E5) + DllSuffix + OutputExt -> Debug\E5x\..\..\..\..\..\ro\vic_e5.exe
    vic = victima('vic_e5.exe')
    d, p = proyecto('E5', '<PropertyGroup><DllSuffix>x\\..\\..\\..\\..\\..\\ro\\vic_e5</DllSuffix></PropertyGroup>')
    r = build(p, target='Clean')
    check('E5 (H5) <DllSuffix> con ..\\ , Clean: BUILD-098 y la victima sigue (ROJO: borrada)',
          mc.abre(r, 'SR_BUILD_TROZO_DE_NOMBRE_FMT') and os.path.isfile(vic), (r[:300], os.path.isfile(vic)))

    vic = victima('vic_e6.txt')
    antes = open(vic, 'rb').read()
    d, p = proyecto('E6', '<PropertyGroup><CmdsFileOutput>%s</CmdsFileOutput><DCC_ForceExecute>true'
                    '</DCC_ForceExecute></PropertyGroup>' % vic)
    r = build(p)
    check('E6 (H6) <CmdsFileOutput> de solo lectura: BUILD-097 y la victima no cambia (ROJO: reescrita)',
          mc.abre(r, 'SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT') and open(vic, 'rb').read() == antes,
          (r[:300], open(vic, 'rb').read()[:40]))

    carpeta = os.path.join(RO, 'victima_appx'); os.makedirs(carpeta)
    open(os.path.join(carpeta, 'no_me_borres.txt'), 'w').write('x')
    d, p = proyecto('E7', '<PropertyGroup><UWP_Platform>true</UWP_Platform><APPX_RootDir>%s</APPX_RootDir>'
                    '</PropertyGroup>' % carpeta)
    r = build(p, target='Clean')
    check('E7 (W43) <APPX_RootDir> de solo lectura con UWP_Platform, Clean: BUILD-097 y la carpeta sigue (ROJO: '
          'borrada entera)', mc.abre(r, 'SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT') and os.path.isfile(
              os.path.join(carpeta, 'no_me_borres.txt')), (r[:300], os.path.isdir(carpeta)))

    d, p = proyecto('E8', '<PropertyGroup><DebugKeyStoreFile>%s</DebugKeyStoreFile></PropertyGroup>'
                    % os.path.join(RO, 'nuevo.keystore'), 'project-fmx', plataforma='Android64')
    r = build(p, plataforma='Android64', target='Deploy')
    check('E8 <DebugKeyStoreFile> de solo lectura, Deploy de Android64 (keytool lo crea si no existe): BUILD-097',
          mc.abre(r, 'SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT') and '<DebugKeyStoreFile>' in r, r[:300])

    # E9: lo de E3 escrito con %XX, que msbuild desescapa: ..\..\ro\vic_e9.lnk desde la carpeta del proyecto
    vic = victima('vic_e9.lnk')
    d, p = proyecto('E9', '<PropertyGroup><ObjectLinkerFile>%2E%2E%5C%2E%2E%5Cro%5Cvic_e9.lnk</ObjectLinkerFile>'
                    '</PropertyGroup>')
    r = build(p)
    check('E9 (ronda 5) <ObjectLinkerFile> con %2E%2E%5C (..\\ escapado): BUILD-097 y la victima sigue',
          mc.abre(r, 'SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT') and '<ObjectLinkerFile>' in r and os.path.isfile(vic),
          (r[:300], os.path.isfile(vic)))

    # E10: lo de E5 con la barra escapada (%5C)
    vic = victima('vic_e10.exe')
    d, p = proyecto('E10', '<PropertyGroup><DllSuffix>x%5C..%5C..%5C..%5C..%5C..%5Cro%5Cvic_e10</DllSuffix>'
                    '</PropertyGroup>')
    r = build(p, target='Clean')
    check('E10 (ronda 5) <DllSuffix> con %5C (\\ escapada), Clean: BUILD-098 y la victima sigue',
          mc.abre(r, 'SR_BUILD_TROZO_DE_NOMBRE_FMT') and os.path.isfile(vic), (r[:300], os.path.isfile(vic)))

    # E11/E12: CleanReadFiles (CodeGear.Common.Targets) lee las lineas de $(ProducedFileList) a @(_DeleteFiles) y
    # el CleanOutputs de Delphi las borra; el .filelist.txt lo escribe el agente, en cada sitio de $(OutputDir)
    for caso, extra in (
            ('E11', '<Target Name="SondaE11" BeforeTargets="CleanOutputs" DependsOnTargets="CleanReadFiles"/>'),
            ('E12', '<Target Name="SondaE12" BeforeTargets="CleanOutputs"><CallTarget Targets="CleanReadFiles"/>'
                    '</Target>')):
        vic = victima('vic_%s.txt' % caso.lower())
        d, p = proyecto(caso, extra)
        for sub in ('', os.path.join('Win64', 'Debug')):
            os.makedirs(os.path.join(d, sub), exist_ok=True)
            open(os.path.join(d, sub, caso + '.dproj.filelist.txt'), 'w').write(vic + '\r\n')
        r = build(p, target='Clean')
        check('%s (ronda 5) un <Target> propio que hace correr CleanReadFiles del IDE (%s), Clean: BUILD-099 y la '
              'victima que lista el .filelist.txt sigue (ROJO: borrada)' % (caso, extra[30:60]),
              mc.abre(r, 'SR_BUILD_TARGET_DEL_IDE_FMT') and 'CleanReadFiles' in r and os.path.isfile(vic),
              (r[:300], os.path.isfile(vic)))

    d, p = proyecto('E13', '<Target Name="CleanOutputs"/>')
    r = build(p)
    check('E13 (ronda 5) un <Target> propio que REEMPLAZA uno del IDE (CleanOutputs): BUILD-099',
          mc.abre(r, 'SR_BUILD_TARGET_DEL_IDE_FMT') and 'CleanOutputs' in r, r[:300])

    d, p = proyecto('C4', '<Target Name="SondaC4" AfterTargets="Build"><Message Text="hola"/></Target>')
    r = build(p)
    check('C4 control: un <Target> propio que solo se engancha (AfterTargets) y hace lo suyo compila', compila(r),
          r[:300])

    d, p = proyecto('C1')
    r1, r2 = build(p), build(p, target='Clean')
    check('C1 control: un proyecto de consola compila y su Clean pasa', compila(r1) and compila(r2), (r1[:200], r2[:200]))

    d, p = proyecto('C2', '<PropertyGroup><DllSuffix>$(Auto)</DllSuffix></PropertyGroup>', 'project-package')
    r = build(p)
    check('C2 control: un paquete con <DllSuffix>$(Auto)</DllSuffix> compila', compila(r), r[:300])

    d, p = proyecto('C3', '<PropertyGroup><Icon_MainIcon>$(BDS)\\bin\\delphi_PROJECTICON.ico</Icon_MainIcon>'
                    '</PropertyGroup>', 'project-vcl')
    r = build(p)
    check('C3 control: <Icon_MainIcon> con el icono del IDE compila en Win64 (las Condition: su Delete es de macOS)',
          compila(r), r[:300])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('1.35 (W40): lo que el proyecto escribe no mueve adonde escriben o borran los targets')
