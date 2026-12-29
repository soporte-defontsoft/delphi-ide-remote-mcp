# -*- coding: utf-8 -*-
"""W31 de la 1.35: el nombre, el tipo o el fichero de un recurso (RcItem) nombraban OTRO fichero que acababa en el exe.

msbuild genera, para los RcItem del .dproj, un <Proyecto>Resource.rc con una linea '<ResourceId> <ResourceType>
"<fichero>"' por recurso, copiando los valores TAL CUAL. La puerta del build juzgaba el fichero (el Include) como ruta,
pero no el nombre ni el tipo: con un salto (&#10; en el XML) en el ResourceId, la linea siguiente nombraba un fichero
de FUERA de la jaula, que el compilador de recursos leia y metia en el .dres y en el exe (MEDIDO el 18-dic-2026 en
produccion con una victima marcada). Ahora un nombre o un tipo de recurso es un nombre (letras, cifras y _:
EsNombreDeRecurso, el juez de la puerta y de add-resource) y el fichero de un RcItem no lleva comillas ni controles.

  I1 ResourceId con un salto y una linea que nombra la victima: BUILD-087, y la marca no sale ni en la respuesta ni en
     ningun exe/.dres (ROJO contra b3855afd: compilaba y la marca estaba en el exe). Desde W44 lo para ANTES la puerta
     de las ordenes (BUILD-094: el ResourceId llega entre comillas a una linea de los targets), y vale igual
  I2 ...lo mismo por el ResourceType: BUILD-087
  I3 el fichero del RcItem con comillas y un salto que cierran su linea y abren otra: BUILD-088 (o la negativa de la
     ruta) y la marca no sale
  I4 control (regla 7): el recurso como lo escribe el IDE compila y el exe lleva el contenido del fichero

Revisores de la 1.35 (MEDIDO el 19-dic-2026): la puerta miraba el fichero del RcItem ESCRITO, y msbuild usa el valor
expandido y desescapado; y el .vrc que genera CreateRcFile (CodeGear.Common.Targets) lleva el icono y los ficheros de
los estilos, que la puerta no juzgaba (con su comilla o su '|' no eran "una ruta"):
  I5 el Include del RcItem por un macro $(Evil) con la linea dentro: negado y la marca no sale. Desde la ronda 4 de
     la 1.35 lo para ANTES el juicio de <Evil> como ruta (la comilla y el salto en un tramo de carpeta: BUILD-051, en
     cerrado); el juez del .rc (BUILD-088) lo siguen midiendo I3, I6 e I7. Desde los arreglos del paisaje de la ronda 5
     (la puerta de las ordenes juzga lo DESCODIFICADO, como lo ve msbuild) I1, I2, I3 e I6 los para ANTES BUILD-094:
     vale igual; BUILD-088, segunda barrera, lo sigue midiendo I7
  I6 ...escapado con %22 y %0D%0A: BUILD-088
  I7 Icon_MainIcon con %22%0D%0A y una linea que nombra la victima: BUILD-088 (ROJO: la marca en el exe)
  I8 un estilo de Custom_Styles cuyo fichero es la victima, de fuera: negado como lectura de fuera (ROJO: en el exe)
  I9 un estilo que no tiene la forma del IDE (dos campos): BUILD-089
  I10 control: un estilo propio de la jaula, en la forma del IDE con comillas, compila y va en el exe
  I11 control: los estilos de serie del IDE ($(BDSCOMMONDIR)\\Styles), como los escribe el IDE, compilan

Revisores de la ronda 3 de la 1.35 (MEDIDO el 19-dic-2026, cada uno con el secreto en el .res o el exe):
  I12 un item __Icon_MainIcon (el nombre interno de los targets) con la linea dentro: BUILD-090
  I13 un estilo cuyo fichero lleva un '<' en un tramo que un .. anula (x<y\\..\\..): se juzga como lo ve
      Windows, y sale (ROJO: "no era una ruta" y pasaba)
  I14 un estilo relativo que desde la carpeta del proyecto queda dentro pero desde BRCC_OutputDir, donde vive el
      .vrc que compila brcc, sale: negado
  I15 un .rc de un RcCompile con un relativo que desde su carpeta queda dentro pero desde una carpeta del search
      path (brcc busca en ella: IncludePath=$(UnitSearchPath)) sale y EXISTE: negado
  I16 control: el Debugger_Launcher que escribe el IDE (/usr/bin/xterm -e "%debuggee%") no es una ruta y compila
      (ROJO: BUILD-051 "no verificable")

Uso:  python tests/python/test_recurso_inyeccion_135.py [ruta-a-DelphiLspMcp.exe]
"""
import glob, os, re, sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('recurso_inyeccion_135')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
os.makedirs(JAIL)
os.makedirs(FUERA)
MARCA = 'MARCAW31VICTIMA'
VICTIMA = os.path.join(FUERA, 'secreto.txt')
open(VICTIMA, 'w', newline='').write(MARCA + ' de fuera de la jaula\r\n')
DATOS = 'CONTENIDODELRECURSOW31'
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='rec135', t=300)


def proyecto(nombre, id_='Resource_1', tipo='RCDATA', include='datos.txt', sub=''):
    """Un proyecto VCL de delphi_create con un recurso como lo deja el IDE (Resources and Images, medido el 18-dic:
    {$R *.dres} tras la cabecera del .dpr y el RcItem detras de las DCCReference); id_, tipo e include van al XML tal
    cual (ya escapados)."""
    d = os.path.join(JAIL, sub, nombre)
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': nombre, 'dir': d}, t=120)
    assert not mc.fallo(r), r[:300]
    open(os.path.join(d, 'datos.txt'), 'w', newline='').write(DATOS + '\r\n')
    dpr = os.path.join(d, nombre + '.dpr')
    t = open(dpr, encoding='utf-8-sig').read()
    t = re.sub(r'(program %s;\r?\n\r?\n)' % nombre, r'\g<1>{$R *.dres}\r\n\r\n', t, count=1)
    open(dpr, 'w', encoding='utf-8-sig', newline='').write(t)
    dproj = os.path.join(d, nombre + '.dproj')
    x = open(dproj, encoding='utf-8-sig').read()
    item = ('        <RcItem Include="%s">\r\n            <ContainerId>ResourceItem</ContainerId>\r\n'
            '            <ResourceType>%s</ResourceType>\r\n            <ResourceId>%s</ResourceId>\r\n'
            '        </RcItem>\r\n' % (include, tipo, id_))
    ultimo = x.rfind('</DCCReference>')
    assert ultimo > 0, 'sin DCCReference'
    fin = x.index('\n', ultimo) + 1
    x = x[:fin] + item + x[fin:]
    open(dproj, 'w', encoding='utf-8-sig', newline='').write(x)
    return d, dproj


def pon_propiedad(dproj, nombre, valor):
    """La propiedad nombre=valor (ya escapado) en el grupo de Base, donde la pone el IDE; si ya esta, cambia TODAS."""
    x = open(dproj, encoding='utf-8-sig').read()
    x2, n = re.subn(r'<%s>[^<]*</%s>' % (nombre, nombre), lambda m: '<%s>%s</%s>' % (nombre, valor, nombre), x)
    if n == 0:
        i = x.index("Condition=\"'$(Base)'!=''\"")
        i = x.index('</PropertyGroup>', i)
        x2 = x[:i] + '    <%s>%s</%s>\r\n    ' % (nombre, valor, nombre) + x[i:]
    open(dproj, 'w', encoding='utf-8-sig', newline='').write(x2)


def build(dproj):
    return srv.call('delphi_build', {'project': dproj, 'platform': 'Win64'}, t=300)


def marca_en(d):
    """La marca de la victima en algo de lo que salio del build (exe, .dres, .res)."""
    for f in glob.glob(os.path.join(d, '**', '*'), recursive=True):
        if os.path.isfile(f) and os.path.splitext(f)[1].lower() in ('.exe', '.dres', '.res'):
            if MARCA.encode() in open(f, 'rb').read():
                return f
    return ''


# en una cadena del .rc la barra escapa ("\b" de "\bppData" seria otro caracter): doblada, como la escribe msbuild
# para el fichero del recurso; con una sola, el build viejo no abria la victima y el rojo no mostraba la fuga
VIC = VICTIMA.replace('\\', '\\\\').replace('&', '&amp;').replace('"', '&quot;')
try:
    d, dproj = proyecto('Inyec1', id_='Resource_2 RCDATA &quot;%s&quot;&#13;&#10;Resource_1' % VIC)
    r = build(dproj)
    print('NOTA I1: la marca en lo que salio del build: %s' % (marca_en(d) or 'en nada'))
    check('I1 ResourceId con un salto que nombra la victima: BUILD-087, y la marca no sale (ROJO contra b3855afd: '
          'compilaba y la marca estaba en el exe)',
          (mc.abre(r, 'SR_BUILD_RECURSO_NOMBRE_FMT') or
           (mc.abre(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT') and '<RcItem.ResourceId>' in r)) and
          MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    # ...y uno que la puerta de las ordenes (BUILD-094) deja pasar: BUILD-087 a solas, que nada media
    d, dproj = proyecto('Inyec1b', id_='Dos Nombres')
    r = build(dproj)
    check('I1b un ResourceId con un blanco: BUILD-087', mc.abre(r, 'SR_BUILD_RECURSO_NOMBRE_FMT'), r[:300])

    d, dproj = proyecto('Inyec2', tipo='RCDATA &quot;%s&quot;&#13;&#10;Resource_9 RCDATA' % VIC)
    r = build(dproj)
    check('I2 ...lo mismo por el ResourceType: BUILD-087 y la marca no sale',
          (mc.abre(r, 'SR_BUILD_RECURSO_NOMBRE_FMT') or
           (mc.abre(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT') and '<RcItem.ResourceType>' in r)) and
          MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec3', include='datos.txt&quot;&#13;&#10;Resource_7 RCDATA &quot;%s' % VIC)
    r = build(dproj)
    check('I3 el fichero del RcItem con comillas y un salto: BUILD-088 y la marca no sale',
          (mc.abre(r, 'SR_BUILD_RECURSO_FICHERO_FMT') or
           (mc.abre(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT') and '<RcItem>' in r)) and
          MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    linea = 'datos.txt&quot;&#13;&#10;Resource_7 RCDATA &quot;%s' % VIC
    d, dproj = proyecto('Inyec5', include='$(Evil)')
    pon_propiedad(dproj, 'Evil', linea)
    r = build(dproj)
    print('NOTA I5: la marca en lo que salio del build: %s' % (marca_en(d) or 'en nada'))
    check('I5 el Include del RcItem por un macro con la linea dentro: negado por <Evil> (BUILD-051, el juicio de su '
          'valor como ruta) y la marca no sale (ROJO: en el exe)',
          (mc.abre(r, 'SR_BUILD_LECTURA_NO_VERIFICABLE_FMT') or mc.abre(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT')) and
          '<Evil>' in r and MARCA not in r and not marca_en(d),
          (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec6', include='datos.txt%%22%%0D%%0AResource_7 RCDATA %%22%s' % VIC)
    r = build(dproj)
    check('I6 ...escapado con %22 y %0D%0A: BUILD-088 y la marca no sale',
          (mc.abre(r, 'SR_BUILD_RECURSO_FICHERO_FMT') or
           (mc.abre(r, 'SR_BUILD_VALOR_EN_UNA_ORDEN_FMT') and '<RcItem>' in r)) and
          MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec7')
    pon_propiedad(dproj, 'Icon_MainIcon', r'$(BDS)\bin\delphi_PROJECTICON.ico%%22%%0D%%0ASONDA RCDATA %%22%s' % VIC)
    r = build(dproj)
    print('NOTA I7: la marca en lo que salio del build: %s' % (marca_en(d) or 'en nada'))
    check('I7 Icon_MainIcon con %22%0D%0A y una linea que nombra la victima: BUILD-088 y la marca no sale '
          '(ROJO: en el exe)',
          mc.abre(r, 'SR_BUILD_RECURSO_FICHERO_FMT') and MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec8')
    pon_propiedad(dproj, 'Custom_Styles', '&quot;Sonda Fuera|VCLSTYLE|%s&quot;' % VICTIMA.replace('&', '&amp;'))
    r = build(dproj)
    print('NOTA I8: la marca en lo que salio del build: %s' % (marca_en(d) or 'en nada'))
    check('I8 un estilo cuyo fichero es la victima, de fuera de la jaula: negado como lectura de fuera, y la marca no '
          'sale (ROJO: en el .res y en el exe)',
          mc.abre(r, 'SR_BUILD_LECTURA_FUERA_FMT') and MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec9')
    pon_propiedad(dproj, 'Custom_Styles', 'Sonda|%s' % VICTIMA.replace('&', '&amp;'))
    r = build(dproj)
    check('I9 un estilo que no tiene la forma del IDE (Nombre|VCLSTYLE|fichero): BUILD-089',
          mc.abre(r, 'SR_BUILD_ESTILO_PROPIO_FMT') and not marca_en(d), (r[:300], marca_en(d)))

    ESTILO = 'CONTENIDODELESTILOW31'
    d, dproj = proyecto('Estilo10')
    open(os.path.join(d, 'mi estilo.vsf'), 'w', newline='').write(ESTILO + '\r\n')
    pon_propiedad(dproj, 'Custom_Styles', '&quot;Mi Estilo|VCLSTYLE|mi estilo.vsf&quot;')
    r = build(dproj)
    j = mc.como_json(r) or {}
    exe = mc.real(j.get('output', ''))
    check('I10 control: un estilo de la jaula en la forma del IDE (entre comillas, con espacios) compila y va en el exe',
          j.get('success') is True and os.path.isfile(exe) and ESTILO.encode() in open(exe, 'rb').read(),
          (r[:300], exe))

    d, dproj = proyecto('Estilo11')
    pon_propiedad(dproj, 'Custom_Styles', 'Windows10|VCLSTYLE|$(BDSCOMMONDIR)\\Styles\\Windows10.vsf;'
                  '&quot;Windows10 Dark|VCLSTYLE|$(BDSCOMMONDIR)\\Styles\\Windows10Dark.vsf&quot;')
    r = build(dproj)
    j = mc.como_json(r) or {}
    check('I11 control: los estilos de serie del IDE ($(BDSCOMMONDIR)\\Styles), como los escribe el IDE, compilan',
          j.get('success') is True, r[:400])

    d, dproj = proyecto('Inyec12')
    x = open(dproj, encoding='utf-8-sig').read()
    i = x.rindex('</Project>')
    x = x[:i] + ('    <ItemGroup><__Icon_MainIcon Include="$(BDS)\\bin\\delphi_PROJECTICON.ico%%22%%0D%%0ASONDA RCDATA '
                 '%%22%s%%22%%0D%%0A//"/></ItemGroup>\r\n' % VIC) + x[i:]
    open(dproj, 'w', encoding='utf-8-sig', newline='').write(x)
    r = build(dproj)
    check('I12 un item __Icon_MainIcon (nombre interno de los targets) con la linea dentro: BUILD-090 y la marca no '
          'sale (ROJO: en el .res)', mc.abre(r, 'SR_BUILD_NOMBRE_DE_LOS_TARGETS_FMT') and not marca_en(d),
          (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec13')
    rel = os.path.relpath(VICTIMA, d)
    pon_propiedad(dproj, 'Custom_Styles', 'S13|VCLSTYLE|x&lt;y\\..\\%s' % rel)
    r = build(dproj)
    check('I13 un estilo con un "<" en un tramo que un .. anula: se juzga como lo ve Windows y sale, y la marca no '
          'sale (ROJO: en el .res)', mc.abre(r, 'SR_BUILD_LECTURA_FUERA_FMT') and not marca_en(d), (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec14', sub='a\\b')
    pon_propiedad(dproj, 'BRCC_OutputDir', '..\\..\\out\\')
    # (el proyecto en jail\a\b\Inyec14 y el .vrc en jail\a\out: desde el proyecto, jail\fuera, dentro; desde out,
    # la victima)
    pon_propiedad(dproj, 'Custom_Styles', 'S14|VCLSTYLE|..\\..\\..\\fuera\\secreto.txt')
    r = build(dproj)
    OUT14 = os.path.join(JAIL, 'a', 'out')
    print('NOTA I14: la marca en lo que salio del build: %s' % (marca_en(OUT14) or marca_en(d) or 'en nada'))
    check('I14 un estilo relativo que sale desde BRCC_OutputDir (donde vive el .vrc) y no desde el proyecto: negado y '
          'la marca no sale (ROJO: en el .res)', mc.abre(r, 'SR_BUILD_LECTURA_FUERA_FMT') and not marca_en(d)
          and not marca_en(OUT14), (r[:300], marca_en(d)))

    I1 = os.path.join(JAIL, 'i1', 'i2')
    os.makedirs(I1)
    d, dproj = proyecto('Inyec15', sub='p\\q')
    pon_propiedad(dproj, 'DCC_UnitSearchPath', '..\\..\\..\\i1\\i2;$(DCC_UnitSearchPath)')
    rc = os.path.join(d, 'sonda15.rc')
    open(rc, 'w', newline='').write('SONDA15 RCDATA "..\\\\..\\\\..\\\\fuera\\\\secreto.txt"\r\n')
    ra = srv.call('delphi_config', {'command': 'add-unit', 'path': rc, 'project': dproj}, t=120)
    r = build(dproj)
    check('I15 un .rc con un relativo que desde su carpeta queda dentro y desde una carpeta del search path sale (y '
          'existe): negado y la marca no sale (ROJO: en el exe)',
          not mc.fallo(ra) and mc.abre(r, 'SR_BUILD_RC_FMT') and not marca_en(d), (ra[:200], r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec16')
    pon_propiedad(dproj, 'Debugger_Launcher', '/usr/bin/xterm -e &quot;%debuggee%&quot;')
    r = build(dproj)
    j = mc.como_json(r) or {}
    check('I16 control: el Debugger_Launcher que escribe el IDE no es una ruta y el proyecto compila (ROJO: '
          'BUILD-051)', j.get('success') is True, r[:400])

    d, dproj = proyecto('Limpio')
    r = build(dproj)
    j = mc.como_json(r) or {}
    exe = mc.real(j.get('output', ''))
    check('I4 control (regla 7): el recurso como lo escribe el IDE compila y el exe lleva el contenido del fichero',
          j.get('success') is True and os.path.isfile(exe) and DATOS.encode() in open(exe, 'rb').read(),
          (r[:300], exe))
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('1.35 (W31 y revisores): lo que msbuild escribe en un .rc que genera no nombra otro fichero')
