# -*- coding: utf-8 -*-
"""W37 del cierre de la 1.35 (MEDIDO el 19-dic-2026 con sondas inertes): un .dproj ELEGIA lo que se ejecutaba
en el build. <JavaCCommand> en un Android64 con <AndroidServiceType> y <CustomToolCommand> con un item
<UserTool> en un Win64 corrian su texto con la cuenta del servicio (aparecia el fichero de la sonda). Ahora la
puerta pregunta a los targets del IDE que nombres llegan a una orden (NombresQueLleganAUnaOrden) y en que
posicion: un PROGRAMA definido por el proyecto se niega (BUILD-093); un argumento, por la forma de lo que vale
(BUILD-094); una orden que lleva una lista de items sin comillas (la javac del servicio Android), si la Condition
de su target puede ser cierta en este build (BUILD-096, por EvaluaCondicion: ningun interruptor a mano). Censo:
ninguno de los 3.329 .dproj de las raices queda negado.

  O1  <JavaCCommand> + <AndroidServiceType> en Android64: BUILD-096 que nombra <AndroidServiceType> y la sonda no
      aparece (ROJO: aparece)
  O2  <JavaCCommand> en un Win64: BUILD-093
  O3  <UserTool> + <CustomToolCommand> en un Win64: BUILD-093 y la sonda no aparece (ROJO: aparece)
  O4  ...con el grupo tras una Condition que nunca se cumple (A1 de la ronda 4): BUILD-093
  O5  <PF_AliasKey> (suelto, a keytool) con un trozo "-J...": BUILD-094, opcion
  O6  <KeyStorePass> (suelto) con "&": BUILD-094, caracter de cmd
  O7  <PF_AliasKey>$(MiAlias)</PF_AliasKey> y MiAlias con "|": BUILD-094 nombrando a MiAlias
  O8  <DebugKeyStoreFile> (entre comillas) con "%": BUILD-094, entre comillas
  O9  <PF_KeyStorePass> con un salto de linea: BUILD-094
  O10 <PF_AliasKey> dado por el <Output> de un <CallTarget>: BUILD-094, no se puede juzgar
  O11 un item <JavaSourceFiles> (suelto, a javac) con "-J...": BUILD-094, opcion
  C1  control (regla 7): <PF_AliasKeyDebug> como los reales y una salida con espacios: compila
  C2  control: un <PostBuildEvent> sigue vaciado como antes: compila
  C3  control: un proyecto en una carpeta con "&" (82 reales en esta maquina): compila
  C4  control: <AndroidServiceType> en un Win64: compila (la Condition del target es falsa)
  C5  control: un FMX como lo crea delphi_create compila para Android64 (lo nego un ...Location sin mayusculas:
      el permiso ACCESS_COARSE_LOCATION, medido por test_build_carpeta_1231)
  O12 ...y en un FMX SIN .deployproj, un Deploy de Android64 (lo escribe y vuelve a pasar por la puerta): BUILD-094
  O13 <GetItPackages> en un Win64: BUILD-093. _CheckGetItPackageDependencies (3a de CoreBuild) corre GetItCmd con
      InstallPackages=$(GetItPackages) y Accept_eulas=true cuando no lanza el IDE (BDSHost vacio en los builds del
      servidor, MEDIDO con el log detallado). Para que el ROJO no instale nada, el caso redefine cWin64Platform: el
      Error de _CheckPlatformVariable (2a) corta antes de GetIt
  C6  control: el valor de O5 sin targets de despliegue en la cadena compila: keytool no puede correr
  (O5-O11 llevan su .deployproj como lo deja el IDE: es el que importa los targets de keytool)

Uso:  python tests/test_ordenes_del_build_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os, sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('ordenes_build_135')
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None),
               mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='ordenes135', t=600)
CAT = mc.catalogo()


# lo que escribe el IDE: el .dproj importa su .deployproj, y el .deployproj los targets de despliegue (keytool...)
IMPORT_DEPLOYPROJ = ('<Import Project="$(MSBuildProjectName).deployproj" '
                     'Condition="Exists(\'$(MSBuildProjectName).deployproj\')"/>')
DEPLOYPROJ = ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\r\n'
              '    <Import Condition="Exists(\'$(BDS)\\bin\\CodeGear.Deployment.targets\')" '
              'Project="$(BDS)\\bin\\CodeGear.Deployment.targets"/>\r\n'
              '    <ProjectExtensions>\r\n        <ProjectFileVersion>12</ProjectFileVersion>\r\n'
              '    </ProjectExtensions>\r\n</Project>\r\n')


def proyecto(nombre, extra='', tipo='project-console', carpeta=None, plataforma=None, despliegue=False):
    """Un proyecto de delphi_create con extra (XML) DETRAS de los Import, donde gana a lo de los targets; con
    despliegue, su .deployproj como lo deja el IDE: la cadena importa entonces los targets de despliegue."""
    d = os.path.join(carpeta or JAIL, nombre)
    r = srv.call('delphi_create', {'kind': tipo, 'name': nombre, 'dir': d}, t=180)
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200]
    p = os.path.join(d, nombre + '.dproj')
    if plataforma:
        r = srv.call('delphi_config', {'command': 'add-platform', 'project': p, 'platform': plataforma}, t=180)
    if despliegue:
        open(os.path.join(d, nombre + '.deployproj'), 'w', encoding='utf-8-sig', newline='').write(DEPLOYPROJ)
        x = open(p, encoding='utf-8-sig').read()
        if '.deployproj' not in x:
            extra = IMPORT_DEPLOYPROJ + extra
    if extra:
        x = open(p, encoding='utf-8-sig').read()
        i = x.rindex('</Project>')
        x = x[:i] + '    ' + extra + '\r\n' + x[i:]
        open(p, 'w', encoding='utf-8-sig', newline='').write(x)
    return d, p


def build(p, plataforma='Win64'):
    return srv.call('delphi_build', {'project': p, 'platform': plataforma}, t=600)


def negado(r, mensaje, fragmento=None):
    return mc.abre(r, mensaje) and (fragmento is None or CAT[fragmento] in r)


def compila(r):
    return (mc.como_json(r) or {}).get('success') is True


try:
    d, p = proyecto('O1', '<PropertyGroup><AndroidServiceType>local</AndroidServiceType><JavaCCommand>type nul '
                    '&gt; sonda_o1.txt &amp; rem</JavaCCommand></PropertyGroup>', 'project-fmx', plataforma='Android64')
    r = build(p, 'Android64')
    check('O1 <JavaCCommand> + <AndroidServiceType> en Android64: BUILD-096 que nombra <AndroidServiceType> y la '
          'sonda no aparece (ROJO: aparece)',
          negado(r, 'SR_BUILD_LISTA_SIN_COMILLAS_FMT') and '<AndroidServiceType>' in r
          and not os.path.exists(os.path.join(d, 'sonda_o1.txt')),
          (r[:300], os.path.exists(os.path.join(d, 'sonda_o1.txt'))))

    d, p = proyecto('O2', '<PropertyGroup><JavaCCommand>type nul &gt; sonda_o2.txt &amp; rem</JavaCCommand>'
                    '</PropertyGroup>')
    r = build(p)
    check('O2 <JavaCCommand> en un Win64: BUILD-093 que lo nombra',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<JavaCCommand>' in r, r[:300])

    d, p = proyecto('O3', '<ItemGroup><UserTool Include="O3.dpr"><ToolName>sonda</ToolName></UserTool></ItemGroup>'
                    '<PropertyGroup><CustomToolCommand>type nul &gt; sonda_o3.txt</CustomToolCommand></PropertyGroup>')
    r = build(p)
    check('O3 <UserTool> + <CustomToolCommand> en un Win64: BUILD-093 y la sonda no aparece (ROJO: aparece)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and not os.path.exists(os.path.join(d, 'sonda_o3.txt')),
          (r[:300], os.path.exists(os.path.join(d, 'sonda_o3.txt'))))

    d, p = proyecto('O4', '<ItemGroup><UserTool Include="O4.dpr"><ToolName>sonda</ToolName></UserTool></ItemGroup>'
                    '<PropertyGroup Condition="\'$(Config)\'==\'Nunca\'"><CustomToolCommand>type nul &gt; '
                    'sonda_o4.txt</CustomToolCommand></PropertyGroup>')
    r = build(p)
    check('O4 ...con el grupo tras una Condition que nunca se cumple: BUILD-093 (la Condition no esconde nada)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT'), r[:300])

    for etiqueta, extra, fragmento, nombre in (
            ('O5 <PF_AliasKey> (suelto, a keytool) con un trozo "-J...": BUILD-094, opcion',
             '<PropertyGroup><PF_AliasKey>x -J-javaagent:a.jar</PF_AliasKey></PropertyGroup>',
             'SF_BUILD_ORDEN_OPCION', 'PF_AliasKey'),
            ('O6 <KeyStorePass> (suelto) con "&": BUILD-094, caracter de cmd',
             '<PropertyGroup><KeyStorePass>a&amp;calc</KeyStorePass></PropertyGroup>',
             'SF_BUILD_ORDEN_CARACTER_DE_CMD', 'KeyStorePass'),
            ('O7 <PF_AliasKey>$(MiAlias)</PF_AliasKey> y MiAlias con "|": BUILD-094 nombrando a MiAlias',
             '<PropertyGroup><MiAlias>x|y</MiAlias><PF_AliasKey>$(MiAlias)</PF_AliasKey></PropertyGroup>',
             'SF_BUILD_ORDEN_CARACTER_DE_CMD', 'MiAlias'),
            ('O8 <DebugKeyStoreFile> (entre comillas) con "%": BUILD-094, entre comillas',
             '<PropertyGroup><DebugKeyStoreFile>a%PATH%b.keystore</DebugKeyStoreFile></PropertyGroup>',
             'SF_BUILD_ORDEN_ENTRE_COMILLAS', 'DebugKeyStoreFile'),
            ('O9 <PF_KeyStorePass> con un salto de linea: BUILD-094',
             '<PropertyGroup><PF_KeyStorePass>abc&#10;calc</PF_KeyStorePass></PropertyGroup>',
             'SF_BUILD_ORDEN_CARACTER_DE_CMD', 'PF_KeyStorePass'),
            ('O10 <PF_AliasKey> dado por el <Output> de un <CallTarget>: BUILD-094, no se puede juzgar',
             '<Target Name="SondaO10"><CallTarget Targets="Build"><Output TaskParameter="TargetOutputs" '
             'PropertyName="PF_AliasKey"/></CallTarget></Target>',
             'SF_BUILD_ORDEN_NO_JUZGABLE', 'PF_AliasKey'),
            ('O11 un item <JavaSourceFiles> (suelto, a javac) con "-J...": BUILD-094, opcion',
             '<ItemGroup><JavaSourceFiles Include="-J-javaagent:a.jar"/></ItemGroup>',
             'SF_BUILD_ORDEN_OPCION', 'JavaSourceFiles')):
        d, p = proyecto(etiqueta.split()[0], extra, despliegue=True)
        r = build(p)
        check(etiqueta, negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', fragmento) and '<%s>' % nombre in r, r[:400])

    d, p = proyecto('O12', '<PropertyGroup><PF_AliasKey>x -J-javaagent:a.jar</PF_AliasKey></PropertyGroup>',
                    'project-fmx', plataforma='Android64')
    r = srv.call('delphi_build', {'project': p, 'platform': 'Android64', 'target': 'Deploy'}, t=900)
    check('O12 ...y SIN .deployproj, un Deploy de Android64 (que lo escribe y vuelve a pasar por la puerta): '
          'BUILD-094', negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_OPCION'), r[:400])

    d, p = proyecto('O13', '<PropertyGroup><GetItPackages>SondaInexistenteW38-1.0</GetItPackages>'
                    '<cWin64Platform>NuncaEsEsta</cWin64Platform></PropertyGroup>')
    r = build(p)
    check('O13 <GetItPackages> en un Win64: BUILD-093 que lo nombra (ROJO, sin instalar nada: el Error de la '
          'plataforma corta antes de GetIt)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<GetItPackages>' in r, r[:300])

    d, p = proyecto('C6', '<PropertyGroup><PF_AliasKey>x -J-javaagent:a.jar</PF_AliasKey></PropertyGroup>')
    r = build(p)
    check('C6 control: el valor de O5 en un proyecto SIN targets de despliegue compila (keytool no esta en su '
          'cadena: el juez es lo que importa)', compila(r), r[:300])

    d, p = proyecto('C1', '<PropertyGroup><PF_AliasKeyDebug>defontsoft</PF_AliasKeyDebug><DCC_ExeOutput>.\\Mi '
                    'Salida\\$(Platform)\\$(Config)</DCC_ExeOutput></PropertyGroup>')
    r = build(p)
    check('C1 control: <PF_AliasKeyDebug> como los reales y una salida con espacios: compila', compila(r), r[:300])

    d, p = proyecto('C2', '<PropertyGroup><PostBuildEvent>echo hola</PostBuildEvent></PropertyGroup>')
    r = build(p)
    check('C2 control: un <PostBuildEvent> sigue vaciado como antes: compila', compila(r), r[:300])

    rd = os.path.join(JAIL, 'R&D'); os.makedirs(rd)
    d, p = proyecto('C3', carpeta=rd)
    r = build(p)
    check('C3 control: un proyecto en una carpeta con "&" (82 reales en esta maquina): compila', compila(r), r[:300])

    d, p = proyecto('C4', '<PropertyGroup><AndroidServiceType>local</AndroidServiceType></PropertyGroup>')
    r = build(p)
    check('C4 control: <AndroidServiceType> en un Win64: compila (la Condition del target es falsa)', compila(r),
          r[:300])

    d, p = proyecto('C5', tipo='project-fmx', plataforma='Android64')
    r = build(p, 'Android64')
    check('C5 control: un FMX como lo crea delphi_create compila para Android64', compila(r), r[:300])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('1.35 (W37): lo que el proyecto escribe no elige que se ejecuta en el build')
