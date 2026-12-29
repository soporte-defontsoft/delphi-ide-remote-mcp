"""1.32.0 (P4 y C8 del cierre): set de una lista (un TStrings) o de una coleccion, con su valor ENTERO.

Dos informes de campo (diciembre de 2026): set de la Consulta (un TStrings) de un dataset decia DSGN-091 con el valor
en varias lineas y DSGN-092 en una, "lists ... with delphi_edit"; y las columnas de una rejilla igual. Ahora el valor
de una lista ( 'a' 'b' ) o de una coleccion < item ... end > va entero, en varias lineas si hace falta; el conversor
de forms del IDE (en su ayudante de 32 bits) dice si se lee y lo escribe como el IDE; una lista va en Prop.Strings.

  L1 VCL TMemo: set prop=Lines con una lista: escrita como Lines.Strings, como la escribe el IDE, acentos como #N
     (ROJO contra la 1.31: DSGN-092)
  L2 ...una lista en varias lineas sustituye a la que habia, entera (ROJO contra la 1.31: DSGN-091)
  L3 VCL TStatusBar: set de su coleccion Panels: dos items escritos como el IDE (ROJO contra la 1.31: DSGN-092)
  L4 una lista mal formada: DSGN-227 con lo que dice el parser, y nada escrito
  L5 una lista en Prop.Strings de una propiedad que no es un TStrings: DSGN-225, nada escrito
  L5b (guarda) una cadena sin comillas que empieza por ( o < (Caption=(beta)) sigue siendo una cadena
  L6 FMX TMemo: set de Lines.Strings, y el form se dibuja (preview)
"""
import glob
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('listas_colecciones_132')
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
FMX = os.path.join(JAIL, 'fmx')
for c in (VCL, FMX):
    os.makedirs(c)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='listas-colecciones-132', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def bloque(fichero, nombre):
    lineas = mc.lee(fichero).splitlines()
    for i, l in enumerate(lineas):
        if l.strip().startswith('object ' + nombre + ':'):
            sangria = len(l) - len(l.lstrip())
            res = [l.strip()]
            for m in lineas[i + 1:]:
                res.append(m.strip())
                if m.strip() == 'end' and len(m) - len(m.lstrip()) == sangria:
                    break
            return res
    return []


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Lc', 'dir': VCL})
    V = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    r = d(command='insert', path=V, items=[{'classname': 'TMemo', 'component': 'Memo1'},
                                           {'classname': 'TStatusBar', 'component': 'Barra'}])
    check('fixture VCL: un memo y una barra de estado', not mc.fallo(r) and bloque(V, 'Barra'), r[:200])

    # L1
    r = d(command='set', path=V, component='Memo1', prop='Lines', value="('uno' 'Acción')")
    blo = bloque(V, 'Memo1')
    check('L1 VCL TMemo, set prop=Lines con una lista: escrita como Lines.Strings, como la escribe el IDE (el acento '
          'como #N) (ROJO contra la 1.31: DSGN-092)',
          not mc.fallo(r) and 'Lines.Strings = (' in blo and "'uno'" in blo and "'Acci'#243'n')" in blo, (r[:400], blo))

    # L2
    r = d(command='set', path=V, component='Memo1', prop='Lines.Strings', value="(\n  'a'\n  'b'\n  'c')")
    blo = bloque(V, 'Memo1')
    check('L2 ...una lista en varias lineas sustituye a la que habia, entera (ROJO contra la 1.31: DSGN-091)',
          not mc.fallo(r) and blo.count('Lines.Strings = (') == 1 and "'uno'" not in blo
          and [l for l in blo if l in ("'a'", "'b'", "'c')")] == ["'a'", "'b'", "'c')"], (r[:400], blo))

    # L3
    r = d(command='set', path=V, component='Barra', prop='Panels',
          value="<item Text = 'Listo' Width = 120 end item Width = 50 end>")
    blo = bloque(V, 'Barra')
    check('L3 VCL TStatusBar, set de la coleccion Panels: dos items escritos como el IDE (ROJO contra la 1.31: DSGN-092)',
          not mc.fallo(r) and 'Panels = <' in blo and blo.count('item') == 2 and "Text = 'Listo'" in blo
          and 'Width = 120' in blo, (r[:400], blo))

    # L4
    antes = open(V, 'rb').read()
    r = d(command='set', path=V, component='Memo1', prop='Lines', value="('uno'")
    check('L4 una lista mal formada: DSGN-227 con lo que dice el parser, y nada escrito',
          mc.abre(r, 'SR_DESIGNER_SET_BLOQUE_NO_FMT') and open(V, 'rb').read() == antes, r[:300])

    # L5
    r = d(command='set', path=V, component='Memo1', prop='HelpKeyword.Strings', value="('a' 'b')")
    check('L5 una lista en Prop.Strings de una propiedad que no es un TStrings: DSGN-225, nada escrito',
          mc.abre(r, 'SR_DESIGNER_SET_BLOQUE_TIPO_FMT') and open(V, 'rb').read() == antes, r[:300])
    # L5b (guarda, regla 7): una cadena sin comillas que empieza por ( o < sigue siendo una cadena
    r1 = d(command='set', path=V, component='Memo1', prop='HelpKeyword', value='(beta)')
    r2 = d(command='set', path=V, component='Memo1', prop='Hint', value='<ninguno>')
    blo = bloque(V, 'Memo1')
    check('L5b (guarda) una cadena sin comillas que empieza por ( o por < se escribe como cadena, como en la 1.31',
          not mc.fallo(r1) and not mc.fallo(r2) and "HelpKeyword = '(beta)'" in blo and "Hint = '<ninguno>'" in blo,
          (r1[:200], r2[:200], blo))

    # L6
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Lf', 'dir': FMX})
    F = (glob.glob(os.path.join(FMX, '*.fmx')) or [''])[0]
    r = d(command='insert', path=F, classname='TMemo', component='MemoF')
    r = d(command='set', path=F, component='MemoF', prop='Lines.Strings', value="('primera' 'segunda')")
    blo = bloque(F, 'MemoF')
    p = d(command='preview', path=F, out=F[:-4] + '.png')
    check('L6 FMX TMemo: set de Lines.Strings, escrita como el IDE, y el form se dibuja',
          not mc.fallo(r) and 'Lines.Strings = (' in blo and "'segunda')" in blo and not mc.fallo(p)
          and os.path.isfile(F[:-4] + '.png'), (r[:300], blo, p[:200]))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.32.0: set de listas y colecciones con su valor entero')
