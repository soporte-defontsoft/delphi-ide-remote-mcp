# -*- coding: utf-8 -*-
"""W31 de la 1.35: el nombre, el tipo o el fichero de un recurso (RcItem) nombraban OTRO fichero que acababa en el exe.

msbuild genera, para los RcItem del .dproj, un <Proyecto>Resource.rc con una linea '<ResourceId> <ResourceType>
"<fichero>"' por recurso, copiando los valores TAL CUAL. La puerta del build juzgaba el fichero (el Include) como ruta,
pero no el nombre ni el tipo: con un salto (&#10; en el XML) en el ResourceId, la linea siguiente nombraba un fichero
de FUERA de la jaula, que el compilador de recursos leia y metia en el .dres y en el exe (MEDIDO el 18-dic-2026 en
produccion con una victima marcada). Ahora un nombre o un tipo de recurso es un nombre (letras, cifras y _:
EsNombreDeRecurso, el juez de la puerta y de add-resource) y el fichero de un RcItem no lleva comillas ni controles.

  I1 ResourceId con un salto y una linea que nombra la victima: BUILD-087, y la marca no sale ni en la respuesta ni en
     ningun exe/.dres (ROJO contra b3855afd: compilaba y la marca estaba en el exe)
  I2 ...lo mismo por el ResourceType: BUILD-087
  I3 el fichero del RcItem con comillas y un salto que cierran su linea y abren otra: BUILD-088 (o la negativa de la
     ruta) y la marca no sale
  I4 control (regla 7): el recurso como lo escribe el IDE compila y el exe lleva el contenido del fichero

Uso:  python tests/test_recurso_inyeccion_135.py [ruta-a-DelphiLspMcp.exe]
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


def proyecto(nombre, id_='Resource_1', tipo='RCDATA', include='datos.txt'):
    """Un proyecto VCL de delphi_create con un recurso como lo deja el IDE (Resources and Images, medido el 18-dic:
    {$R *.dres} tras la cabecera del .dpr y el RcItem detras de las DCCReference); id_, tipo e include van al XML tal
    cual (ya escapados)."""
    d = os.path.join(JAIL, nombre)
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
          mc.abre(r, 'SR_BUILD_RECURSO_NOMBRE_FMT') and MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec2', tipo='RCDATA &quot;%s&quot;&#13;&#10;Resource_9 RCDATA' % VIC)
    r = build(dproj)
    check('I2 ...lo mismo por el ResourceType: BUILD-087 y la marca no sale',
          mc.abre(r, 'SR_BUILD_RECURSO_NOMBRE_FMT') and MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

    d, dproj = proyecto('Inyec3', include='datos.txt&quot;&#13;&#10;Resource_7 RCDATA &quot;%s' % VIC)
    r = build(dproj)
    check('I3 el fichero del RcItem con comillas y un salto: negado (BUILD-088 o la de su ruta) y la marca no sale',
          mc.rechazado(r) and MARCA not in r and not marca_en(d), (r[:300], marca_en(d)))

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
mc.fin('1.35 (W31): el nombre, el tipo o el fichero de un recurso no nombran otro fichero')
