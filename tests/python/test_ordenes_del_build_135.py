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
  O10 <PF_AliasKey> dado por el <Output> de un <CallTarget>: BUILD-017 desde la 1.39 (antes, BUILD-094)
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
  O14 (W44) <DCC_Define>DEBUG -Uextra</DCC_Define>: la tarea DCC lo pasa TAL CUAL a dcc (-DDEBUG -Uextra) y el blanco
      mete una opcion: BUILD-094, cruda (ROJO: compila con la unidad de la carpeta extra, que no esta en el search path)
  O15 (W44) una comilla en <DCC_UnitSearchPath>, que la tarea pasa entre las suyas: BUILD-094, citada
  O16 (W44) <GENTLB_UserSuppliedOptions>, opciones libres que OPCIONES_LIBRES (a mano) se dejaba: BUILD-093
  O17 (ronda 5) la comilla escapada %22 en <DCC_UnitSearchPath>: BUILD-094, citada (msbuild la desescapa)
  O18 (ronda 5) <DCC_LinkerExecutable> en un Android64: BUILD-093 (ROJO: dcc ejecuto el .bat de la sonda)
  O19 (ronda 5) <NDKStripToolLocation> en un Deploy de Android64: BUILD-093 (ROJO: PAClient ejecuto el .bat)
  O20 (ronda 5) <DCC_LinkerOptions> con --Map=..\\..\\fuera: BUILD-093 (ROJO: el mapa se escribio fuera de la jaula)
  O21 (ronda 5) <BuildDependsOn>, que elige que targets corren: BUILD-093
  O22 (ronda 6) <DCC_StackSize>, que DCC pasa sin comillas (su juez), con un blanco y --doc -NX: BUILD-094, cruda
      (ROJO: dcc escribio fuera); era una lista a mano de cuatro crudos y lo demas, "citado"
  O23 (ronda 6) <DCC_Alignment> con un valor que no es de su lista (su juez): BUILD-094
  O24 (ronda 6) <BRCC_Language> con un -i a otra carpeta: BUILD-094 (ROJO: brcc32 leyo de fuera de toda raiz)
  O25 (ronda 7) <DCC_PlatformTarget>, que elige el compilador: BUILD-093 (ROJO: un build Win64 con Android64 ejecuto el
      .bat de DCC_LinkerExecutable)
  O26 (ronda 7) <BRCC_CodePage> con -i en Android64: BUILD-094 (ROJO: BRCC32 lo pasa fuera de las plataformas de su juez)
  O25b/O26b (report de Mistral 5 Nano, 19-dic) las dos negativas dicen como deshacerlo: delphi_config remove-property
      (o set-property) con ese nombre (ROJO: "Remove it" a secas, y la 094 sin nada)
  O5b-O11b (revisor del diff de la 1.35) la salida segun de donde viene lo culpable: una propiedad del .dproj,
      set-property/remove-property con su nombre; un item (O11) o la salida de una tarea (O10), que delphi_config
      no lo cambia y por que (ROJO: mandaba a remove-property, que contesta CFG-139)
  O25c/O25d la pista de O25 SE SIGUE: el grupo sin Condition tras los Import no lo toca platform=Win64 (CFG-139), y
      remove-property sin platform ni config lo quita y compila (ROJO: CFG-139 sin salida)
  O27 una opcion libre VACIA: BUILD-093 que dice quitarla; remove-property la quita de donde este (CFG-176) y compila
      (ROJO: CFG-133 sin salida); set-property sigue negado
  C11 control (ronda 6): <DCC_LinkerOptions> en un Win64 compila (su juez: solo llega en Android/Linux/iOS/macOS)
  C12 control: valores de lista y un string sin blancos, como los escribe el IDE, compilan
  C13 control: <DCC_DebugInformation>false de un IDE antiguo (82 reales) en Release, compilando Debug: compila
  C8  control (ronda 5): salida C++ con <DCC_HppOutput> declarada, como Abbrevia y MakerAI: compila
  C9  control: ...solo en Release, compilando Debug: compila
  C10 control: un Import de la instalacion que no existe, con su Exists: compila (era BUILD-095)
  C7  control: <DCC_Description> y <DCC_UnitSearchPath> con espacios, como 1.247 y 240 reales, compilan
  C6  control: el valor de O5 sin targets de despliegue en la cadena compila: keytool no puede correr
  (O5-O11 llevan su .deployproj como lo deja el IDE: es el que importa los targets de keytool)

Uso:  python tests/python/test_ordenes_del_build_135.py [ruta-a-DelphiLspMcp.exe]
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
            ('O9c <AliasKey> con una coma y otro almacen detras: BUILD-094, coma (ROJO: java abria el de fuera)',
             '<PropertyGroup><AliasKey>alias1,..\\..\\fuera\\otro.keystore</AliasKey></PropertyGroup>',
             'SF_BUILD_ORDEN_COMA', 'AliasKey'),
            ('O9d <PF_KeyStorePass> con una coma: BUILD-094, coma (llega por KeyStorePass)',
             '<PropertyGroup><PF_KeyStorePass>una,dos</PF_KeyStorePass></PropertyGroup>',
             'SF_BUILD_ORDEN_COMA', 'PF_KeyStorePass'),
            ('O9e <PF_KeyStore> con una coma (dos rutas en una): BUILD-094, coma (llega por KeyStoreFile)',
             '<PropertyGroup><PF_KeyStore>a.keystore,b.keystore</PF_KeyStore></PropertyGroup>',
             'SF_BUILD_ORDEN_COMA', 'PF_KeyStore'),
            ('O11 un item <JavaSourceFiles> (suelto, a javac) con "-J...": BUILD-094, opcion',
             '<ItemGroup><JavaSourceFiles Include="-J-javaagent:a.jar"/></ItemGroup>',
             'SF_BUILD_ORDEN_OPCION', 'JavaSourceFiles')):
        d, p = proyecto(etiqueta.split()[0], extra, despliegue=True)
        r = build(p)
        check(etiqueta, negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', fragmento) and '<%s>' % nombre in r, r[:400])
        # como se deshace, segun de donde viene (revisor del diff de la 1.35): una propiedad del .dproj, con
        # delphi_config; un item, delphi_config no lo cambia (mandaba a remove-property)
        salida = {'O11': 'SF_BUILD_DESHAZ_ES_ITEM'}.get(etiqueta.split()[0])
        if salida:
            check(etiqueta.split()[0] + 'b ...dice que delphi_config no lo cambia, y por que (ROJO: mandaba a '
                  'remove-property, que contesta CFG-139)',
                  mc.trozo_de_formato('SF_BUILD_DESHAZ_A_MANO_FMT', 0, nombre) in r and CAT[salida] in r, r[:700])
        else:
            check(etiqueta.split()[0] + 'b ...dice como cambiarlo con delphi_config set-property o remove-property',
                  mc.trozo_de_formato('SF_BUILD_DESHAZ_CAMBIALA_FMT', 0, nombre) in r, r[:700])

    d, p = proyecto('O10', '<Target Name="SondaO10"><CallTarget Targets="Build"><Output TaskParameter="TargetOutputs" '
                    'PropertyName="PF_AliasKey"/></CallTarget></Target>', despliegue=True)
    r = build(p)
    check('O10 <PF_AliasKey> dado por el <Output> de un <CallTarget>: BUILD-017, un valor puesto mientras el build corre',
          negado(r, 'SR_BUILD_HAZARD_FMT') and 'a <Output> inside a <Target>' in r, r[:400])

    d, p = proyecto('O9f', '<PropertyGroup><PF_KeyStore>claves - mias\\a &amp; b.keystore</PF_KeyStore>'
                    '</PropertyGroup>', despliegue=True)
    r = build(p)
    check('O9f (control) <PF_KeyStore> con " - " y "&", sin coma: compila', '"success":true' in r, r[:400])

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

    d, p = proyecto('O14', '<PropertyGroup><DCC_Define>DEBUG -Uextra</DCC_Define></PropertyGroup>')
    os.makedirs(os.path.join(d, 'extra'))
    open(os.path.join(d, 'extra', 'Sonda44.pas'), 'w').write('unit Sonda44;\ninterface\nimplementation\nend.\n')
    dpr = os.path.join(d, 'O14.dpr')
    t = open(dpr, encoding='utf-8-sig').read()
    open(dpr, 'w', encoding='utf-8-sig', newline='').write(t.replace('{$APPTYPE CONSOLE}', '{$APPTYPE CONSOLE}\r\nuses Sonda44;', 1))
    r = build(p)
    check('O14 (W44) <DCC_Define>DEBUG -Uextra</DCC_Define>: BUILD-094, cruda (ROJO: compila con la opcion colada)',
          negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_CRUDA') and '<DCC_Define>' in r, r[:300])

    d, p = proyecto('O15', '<PropertyGroup><DCC_UnitSearchPath>a&quot;b</DCC_UnitSearchPath></PropertyGroup>')
    r = build(p)
    check('O15 (W44) una comilla en <DCC_UnitSearchPath>: BUILD-094, citada',
          negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_CITADA') and '<DCC_UnitSearchPath>' in r, r[:300])

    d, p = proyecto('O16', '<PropertyGroup><GENTLB_UserSuppliedOptions>-x</GENTLB_UserSuppliedOptions></PropertyGroup>')
    r = build(p)
    check('O16 (W44) <GENTLB_UserSuppliedOptions>: BUILD-093 (opciones libres, derivadas de los targets)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<GENTLB_UserSuppliedOptions>' in r, r[:300])

    d, p = proyecto('O17', '<PropertyGroup><DCC_UnitSearchPath>a%22b</DCC_UnitSearchPath></PropertyGroup>')
    r = build(p)
    check('O17 (ronda 5) la comilla escapada %22 en <DCC_UnitSearchPath> (msbuild la desescapa): BUILD-094, citada',
          negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_CITADA') and '<DCC_UnitSearchPath>' in r, r[:300])

    def sonda_bat(nombre):
        """Un .bat inerte en la carpeta del proyecto que solo crea una marca vacia junto a el."""
        bat = os.path.join(JAIL, nombre, 'sonda.bat')
        marca = os.path.join(JAIL, nombre, 'marca_%s.txt' % nombre.lower())
        return bat, marca, '@type nul > "%s"\r\n' % marca

    bat, marca, texto = sonda_bat('O18')
    d, p = proyecto('O18', '<PropertyGroup><DCC_LinkerExecutable>%s</DCC_LinkerExecutable></PropertyGroup>' % bat,
                    'project-fmx', plataforma='Android64')
    open(bat, 'w').write(texto)
    r = build(p, 'Android64')
    check('O18 (ronda 5) <DCC_LinkerExecutable>, el enlazador que lanza dcc en un Android64: BUILD-093 y la marca no '
          'aparece (ROJO: dcc ejecuto el .bat)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<DCC_LinkerExecutable>' in r and not os.path.exists(marca),
          (r[:300], os.path.exists(marca)))

    bat, marca, texto = sonda_bat('O19')
    d, p = proyecto('O19', '<PropertyGroup><NDKStripToolLocation>%s</NDKStripToolLocation></PropertyGroup>' % bat,
                    'project-fmx', plataforma='Android64')
    open(bat, 'w').write(texto)
    r = srv.call('delphi_build', {'project': p, 'platform': 'Android64', 'target': 'Deploy'}, t=900)
    check('O19 (ronda 5) <NDKStripToolLocation>, el strip de PAClient (StripExePath) en un Deploy de Android64: '
          'BUILD-093 y la marca no aparece (ROJO: PAClient ejecuto el .bat)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<NDKStripToolLocation>' in r and not os.path.exists(marca),
          (r[:300], os.path.exists(marca)))

    fuera = os.path.join(BASE, 'fuera_o20'); os.makedirs(fuera)
    d, p = proyecto('O20', '<PropertyGroup><DCC_LinkerOptions>--Map=..\\..\\fuera_o20\\mapa.txt</DCC_LinkerOptions>'
                    '</PropertyGroup>', 'project-fmx', plataforma='Android64')
    r = build(p, 'Android64')
    check('O20 (ronda 5) <DCC_LinkerOptions>, opciones libres al enlazador, con un --Map relativo que sale de la '
          'jaula: BUILD-093 y nada escrito fuera (ROJO: el mapa aparecia fuera)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<DCC_LinkerOptions>' in r and not os.listdir(fuera),
          (r[:300], os.listdir(fuera)))

    d, p = proyecto('O21', '<PropertyGroup><BuildDependsOn>$(BuildDependsOn);SondaO21</BuildDependsOn></PropertyGroup>')
    r = build(p)
    check('O21 (ronda 5) <BuildDependsOn>, que elige que targets del IDE corren: BUILD-093',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<BuildDependsOn>' in r, r[:300])

    # O22-O24 (ronda 6, revisor del juez): lo que DCC y BRCC32 pasan sin comillas lo dice su juez (el TaskMetadata);
    # la puerta lo daba por citado. La inyeccion pide a dcc la documentacion XML en otra carpeta (inerte)
    fuera22 = os.path.join(BASE, 'fuera_o22'); os.makedirs(fuera22)
    d, p = proyecto('O22', '<PropertyGroup><DCC_StackSize>16384,1048576 --doc -NX..\\..\\fuera_o22</DCC_StackSize>'
                    '</PropertyGroup>')
    r = build(p)
    check('O22 (ronda 6) <DCC_StackSize> (string que la tarea pasa TAL CUAL) con un blanco y otra opcion: BUILD-094, '
          'cruda, y nada escrito fuera (ROJO: dcc escribio la documentacion fuera)',
          negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_CRUDA') and '<DCC_StackSize>' in r
          and not os.listdir(fuera22), (r[:300], os.listdir(fuera22)))

    # (un valor que no empieza por '-': el de la lista lo juzga EL de la lista; con '-' lo para antes la posicion
    # cruda, que pide lo de suelta desde la ronda 7, O23b)
    d, p = proyecto('O23', '<PropertyGroup><DCC_Alignment>..\\x</DCC_Alignment></PropertyGroup>')
    r = build(p)
    check('O23 (ronda 6) <DCC_Alignment> (lista de valores) con uno que no es suyo ni un nombre suelto: BUILD-094, '
          'fuera de su lista',
          mc.abre(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT') and '<DCC_Alignment>' in r and
          mc.trozo_de_formato('SF_BUILD_ORDEN_FUERA_DE_SU_LISTA_FMT', 0) in r, r[:300])
    d, p = proyecto('O23b', '<PropertyGroup><DCC_Alignment>-NX..\\x</DCC_Alignment></PropertyGroup>')
    r = build(p)
    check('O23b (ronda 7) ...y uno que empieza por "-": BUILD-094, una opcion (la cruda pide lo de suelta)',
          negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_OPCION') and '<DCC_Alignment>' in r, r[:300])

    d, p = proyecto('O24', '<PropertyGroup><BRCC_Language>0x0409 -i..\\..</BRCC_Language></PropertyGroup>')
    r = build(p)
    check('O24 (ronda 6) <BRCC_Language> (brcc32 -l, sin comillas) con un -i a otra carpeta: BUILD-094, cruda (ROJO: '
          'brcc32 leyo de fuera de toda raiz)',
          negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_CRUDA') and '<BRCC_Language>' in r, r[:300])

    # O25/O26 (ronda 7, revisor del diff, MEDIDOS): el salto por plataforma del juez lo esquivaba el proyecto
    d, p = proyecto('O25', '<PropertyGroup><DCC_PlatformTarget>Win32</DCC_PlatformTarget></PropertyGroup>')
    r = build(p)
    check('O25 (ronda 7) <DCC_PlatformTarget>, que elige el COMPILADOR (con Android64 en un build Win64 corrio '
          'dccaarm64 y su --linker: ejecuto el .bat del agente): BUILD-093 (ROJO: corria dcc32)',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT') and '<DCC_PlatformTarget>' in r, r[:300])
    # el report de Mistral 5 Nano Preview (dirigido de la 1.35, 19-dic): la negativa decia "Remove it" sin el como
    check('O25b ...y dice como deshacerlo: delphi_config remove-property con ESE nombre (ROJO: solo "Remove it")',
          mc.trozo_de_formato('SF_BUILD_DESHAZ_QUITALA_FMT', 0, 'DCC_PlatformTarget') in r, r[:500])
    # ...y la pista SE SIGUE en este mismo proyecto, que la pone en un grupo SIN Condition detras de los Import
    # (revisor del diff de la 1.35: remove-property no llegaba a el, CFG-139 "a group with no condition")
    r = srv.call('delphi_config', {'command': 'remove-property', 'project': p, 'name': 'DCC_PlatformTarget',
                                   'platform': 'Win64'}, t=120)
    check('O25c remove-property con platform=Win64 no toca un grupo de todas las plataformas: nada que quitar',
          mc.abre(r, 'SN_CFG_PROPERTY_NO_ESTABA_FMT') and 'DCC_PlatformTarget' in open(p, encoding='utf-8-sig').read(),
          r[:300])
    r = srv.call('delphi_config', {'command': 'remove-property', 'project': p, 'name': 'DCC_PlatformTarget'}, t=120)
    rb = build(p)
    check('O25d ...sin platform ni config la quita tambien de ese grupo, y compila (ROJO: CFG-139 y BUILD-093 otra vez)',
          mc.abre(r, 'SN_CFG_PROPERTY_QUITADA_FMT') and mc.trozo_de_formato('SF_CFG_QUITADA_DONDE_NINGUN_BUILD_FMT', 0) in r
          and 'DCC_PlatformTarget' not in open(p, encoding='utf-8-sig').read() and compila(rb), (r[:400], rb[:300]))

    # O27: una opcion LIBRE vacia: BUILD-017 no la niega (solo las que tienen texto), BUILD-093 si; y remove-property
    # contestaba CFG-133 tambien al quitarla: sin salida (revisor del diff de la 1.35, medido)
    d, p = proyecto('O27', '<PropertyGroup><DCC_AdditionalSwitches></DCC_AdditionalSwitches></PropertyGroup>')
    r = build(p)
    check('O27 <DCC_AdditionalSwitches> vacia: BUILD-093 que dice quitarla con remove-property',
          negado(r, 'SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT')
          and mc.trozo_de_formato('SF_BUILD_DESHAZ_QUITALA_FMT', 0, 'DCC_AdditionalSwitches') in r, r[:500])
    r = srv.call('delphi_config', {'command': 'remove-property', 'project': p, 'name': 'DCC_AdditionalSwitches',
                                   'platform': 'Win64'}, t=120)
    rb = build(p)
    check('O27b ...remove-property la quita de donde este y compila (ROJO: CFG-133, sin salida)',
          mc.abre(r, 'SN_CFG_TEXTO_LIBRE_QUITADO_FMT')
          and 'DCC_AdditionalSwitches' not in open(p, encoding='utf-8-sig').read() and compila(rb), (r[:400], rb[:300]))
    r = srv.call('delphi_config', {'command': 'set-property', 'project': p, 'name': 'DCC_AdditionalSwitches',
                                   'value': '-$O-'}, t=120)
    check('O27c ...y set-property de una opcion libre sigue negado (CFG-133): se quita, no se pone',
          mc.abre(r, 'SR_CFG_NAME_ES_TEXTO_LIBRE_FMT')
          and 'DCC_AdditionalSwitches' not in open(p, encoding='utf-8-sig').read(), r[:300])

    d, p = proyecto('O26', '<PropertyGroup><BRCC_CodePage>65001 -i..\\..</BRCC_CodePage></PropertyGroup>',
                    'project-fmx', plataforma='Android64')
    r = build(p, 'Android64')
    check('O26 (ronda 7) <BRCC_CodePage> con un -i en un build Android64: la tarea BRCC32 lo pasa tambien fuera de '
          'las plataformas de su juez: BUILD-094, cruda (ROJO: el secreto de fuera en el .res)',
          negado(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT', 'SF_BUILD_ORDEN_CRUDA') and '<BRCC_CodePage>' in r, r[:300])
    check('O26b ...y dice como deshacerlo: set-property o remove-property con ESE nombre (ROJO: no decia el como)',
          mc.trozo_de_formato('SF_BUILD_DESHAZ_CAMBIALA_FMT', 0, 'BRCC_CodePage') in r, r[:600])

    d, p = proyecto('C11', '<PropertyGroup><DCC_LinkerOptions>--version-script=goExports.vsr</DCC_LinkerOptions>'
                    '</PropertyGroup>')
    r = build(p)
    check('C11 control (ronda 6): <DCC_LinkerOptions> en un Win64 compila: su juez dice que solo llega al enlazador '
          'de Android, Linux, iOS y macOS (los 4 de pruebas de Skia4Delphi; en Android64 lo niega O20)', compila(r), r[:300])

    d, p = proyecto('C12', '<PropertyGroup><DCC_Alignment>4</DCC_Alignment><DCC_Inlining>auto</DCC_Inlining>'
                    '<DCC_StackSize>16384,1048576</DCC_StackSize></PropertyGroup>')
    r = build(p)
    check('C12 control: valores de su lista y un string sin blancos, como los escribe el IDE, compilan', compila(r),
          r[:300])

    d, p = proyecto('C13', '<PropertyGroup Condition="\'$(Config)\'==\'Release\'"><DCC_DebugInformation>false'
                    '</DCC_DebugInformation></PropertyGroup>')
    r = build(p)
    check('C13 control: <DCC_DebugInformation>false</DCC_DebugInformation> de un IDE antiguo (82 proyectos reales; no es '
          'de su lista y la tarea lo pasa solo, como un fichero: un nombre suelto vale, la puerta no mira su '
          'Condition) en un grupo de Release, compilando Debug: compila', compila(r), r[:300])

    d, p = proyecto('C8', '<PropertyGroup><DCC_CBuilderOutput>All</DCC_CBuilderOutput>'
                    '<DCC_HppOutput>.\\hpp</DCC_HppOutput></PropertyGroup>')
    r = build(p)
    check('C8 control (ronda 5): salida C++ con <DCC_HppOutput> declarada (Abbrevia y MakerAI, 11 reales): compila '
          '(BUILD-097 sobre <DelphiCompile>: "\'$(DCC_HppOutput)\'==\'\'" no se sabia)', compila(r), r[:300])

    d, p = proyecto('C9', '<PropertyGroup Condition="\'$(Config)\'==\'Release\'"><DCC_CBuilderOutput>All'
                    '</DCC_CBuilderOutput><DCC_HppOutput>.\\hpp</DCC_HppOutput></PropertyGroup>')
    r = build(p)
    check('C9 control: ...la misma solo en Release, compilando Debug (la suple el build): compila', compila(r), r[:300])

    d, p = proyecto('C10', '<Import Project="$(BDS)\\bin\\CodeGear.NoExisteSonda.targets" '
                    'Condition="Exists(\'$(BDS)\\bin\\CodeGear.NoExisteSonda.targets\')"/>')
    r = build(p)
    check('C10 control: un Import de la instalacion que no existe, con su Exists, compila (msbuild lo salta; era '
          'BUILD-095)', compila(r), r[:300])

    d, p = proyecto('C7', '<PropertyGroup><DCC_Description>Mi Paquete Sonda</DCC_Description>'
                    '<DCC_UnitSearchPath>dir con espacio;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>')
    os.makedirs(os.path.join(d, 'dir con espacio'))
    r = build(p)
    check('C7 control: <DCC_Description> y <DCC_UnitSearchPath> con espacios compilan', compila(r), r[:300])

    d, p = proyecto('C6', '<PropertyGroup><PF_AliasKey>x -J-javaagent:a.jar</PF_AliasKey></PropertyGroup>')
    r = build(p)
    check('C6 control: el valor de O5 en un proyecto SIN targets de despliegue compila (keytool no esta en su '
          'cadena: el juez es lo que importa)', compila(r), r[:300])

    d, p = proyecto('C1', '<PropertyGroup><PF_AliasKeyDebug>defontsoft</PF_AliasKeyDebug><DCC_ExeOutput>.\\Mi '
                    'Salida\\$(Platform)\\$(Config)</DCC_ExeOutput></PropertyGroup>')
    r = build(p)
    check('C1 control: <PF_AliasKeyDebug> como los reales y una salida con espacios: compila', compila(r), r[:300])

    d, p = proyecto('C2', '<PropertyGroup><PostBuildEvent>echo hola&gt; corrio.txt</PostBuildEvent></PropertyGroup>')
    r = build(p)
    check('C2 control: un <PostBuildEvent> sigue vaciado como antes: compila, y no corrio', compila(r)
          and not any('corrio.txt' in fs for _r, _d, fs in os.walk(JAIL)), r[:300])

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
