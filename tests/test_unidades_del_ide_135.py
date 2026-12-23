"""1.35 (W12, informe de campo de fable, 18-dic-2026): las unidades que el IDE pone en el uses de la INTERFAZ al
guardar un form son las de la CADENA de la clase de cada componente, y las pone sin mirar la implementacion.

MEDIDO CON EL JUEZ (David en el IDE, 18-dic-2026 09:34, test-mcp-server\\vivo135uses): un form FMX con un
TFDMemTable, un TButton, un TEdit, un TListBox y un TMemo puestos por insert, y Data.DB en el uses de la
implementacion. Al guardarlo, el IDE anadio a la interfaz Data.DB, FireDAC.Comp.DataSet, FMX.ScrollBox, FMX.Layouts y
FMX.Controls.Presentation, las unidades de sus clases madre, y el build dio E2004 en Data.DB. Lo predicho antes de
guardar y lo que salio, exacto. El informe: lint CLEAN y, tras guardar en el IDE, el proyecto no compilaba.

  U1 insert de esos cinco en un form FMX nuevo: las cinco en el uses de la interfaz, y compila (ROJO contra c50fd3a0:
     solo la unidad de cada clase y las de sus editores)
  U2 con Data.DB en la implementacion ANTES del insert: pasa a la interfaz con DSGN-272, sale de la implementacion, y
     el proyecto compila (ROJO: se decia y se quedaba)
  U3 check-binding con una de ellas quitada de la interfaz: unitsTheIdeAdds la nombra y clean sigue true (compila
     igual)
  U4 ...y con ella en la implementacion: unitsTheIdeRedeclares la nombra y clean=false (ROJO: clean true)
  U5 adduses SIN section en la unidad del form: la que el form pide, a la interfaz con USES-029, y la que no, a la
     implementacion en la misma llamada (ROJO: las dos a la implementacion); una sola que no pide, a la
     implementacion y sin USES-029; con section=implementation, donde se dice (guardas, regla 7)
  U6 VCL: insert de un TDBGrid pone Vcl.Grids, la de su TCustomGrid (la misma regla en el otro marco)
  U7 (guarda, regla 7) un uses de la interfaz partido en ramas {$IFDEF}: el insert de un TButton con FMX.StdCtrls ya
     puesta se escribe igual, con DSGN-271 por las de su cadena (ni niega ni las mete)
  U8 (guarda, regla 7: el nucleo de removeuses es ahora compartido) removeuses de dos, una que no esta: quita la que
     esta y dice la otra
  U9 (revisor de correccion de la 1.35) adduses SIN section que mezcla una que el form pide y otra que no, con el
     uses de la implementacion partido por un {$IFDEF} (USES-030, una unidad por rama): TODO O NADA, la llamada falla al
     principio y la unidad queda byte a byte como estaba (ROJO: la interfaz se quedaba escrita y la respuesta, que
     empezaba por USES-029, no era un fallo)
"""
import atexit
import glob
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('unidades_del_ide_135')
JAIL = os.path.join(BASE, 'jail')
for _sub in ('fmx', 'fmx2', 'vcl', 'ramas', 'todo'):
    os.makedirs(os.path.join(JAIL, _sub))
atexit.register(mc.borra, BASE)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='unidades-ide-135', t=300)

# lo que el IDE anadio al guardar (medido): las unidades de las clases madre de los cinco
DEL_IDE = ['Data.DB', 'FireDAC.Comp.DataSet', 'FMX.ScrollBox', 'FMX.Layouts', 'FMX.Controls.Presentation']
CINCO = [('TFDMemTable', 'Tabla'), ('TButton', 'Boton'), ('TEdit', 'Entrada'), ('TListBox', 'Lista'),
         ('TMemo', 'Nota')]


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def e(**kw):
    return s.call('delphi_edit', kw, t=120)


def call(tool, args, t=600):
    return s.call(tool, args, t=t)


def uses_de(pas, sec):
    """Las unidades del uses de la seccion sec ('interface' o 'implementation') de pas, sin directivas."""
    txt = mc.lee(pas)
    m = re.search(r'^\s*' + sec + r'\b', txt, re.M | re.I)
    if not m:
        return []
    resto = txt[m.end():]
    if sec == 'interface':
        f = re.search(r'^\s*implementation\b', resto, re.M | re.I)
        resto = resto[:f.start()] if f else resto
    u = re.search(r'^\s*uses\b(.*?);', resto, re.S | re.I | re.M)
    if not u:
        return []
    cuerpo = re.sub(r'\{[^}]*\}', '', u.group(1))
    return [x.strip() for x in cuerpo.split(',') if x.strip()]


def tiene(lista, unidad):
    return unidad.lower() in [x.lower() for x in lista]


def proyecto(kind, nombre, sub):
    s.call('delphi_create', {'kind': kind, 'name': nombre, 'dir': os.path.join(JAIL, sub)})
    ext = '.fmx' if kind == 'project-fmx' else '.dfm'
    f = (glob.glob(os.path.join(JAIL, sub, '*' + ext)) or [''])[0]
    return f, f[:-4] + '.pas', os.path.join(JAIL, sub, nombre + '.dproj')


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])

    # U1
    F, P, DPROJ = proyecto('project-fmx', 'Uf', 'fmx')
    r = d(command='insert', path=F, items=[{'classname': c, 'component': n} for c, n in CINCO])
    faltan = [u for u in DEL_IDE if not tiene(uses_de(P, 'interface'), u)]
    ok, errores = mc.build_ok(call, DPROJ)
    check('U1 insert de un TFDMemTable, un TButton, un TEdit, un TListBox y un TMemo: las cinco unidades de sus '
          'clases madre que el IDE anade al guardar estan en el uses de la interfaz, y compila (ROJO contra c50fd3a0)',
          not mc.fallo(r) and not faltan and ok, (r[:300], faltan, errores))

    # U2
    F2, P2, DPROJ2 = proyecto('project-fmx', 'Uf2', 'fmx2')
    r0 = e(path=P2, adduses='Data.DB', section='implementation')
    r = d(command='insert', path=F2, classname='TFDMemTable', component='Tabla')
    ok, errores = mc.build_ok(call, DPROJ2)
    check('U2 con Data.DB en la implementacion antes del insert de un TFDMemTable: pasa a la interfaz (DSGN-272), sale '
          'de la implementacion y el proyecto compila (ROJO: se decia y se quedaba)',
          not mc.fallo(r0) and not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_USES_MOVIDA_FMT')
          and tiene(uses_de(P2, 'interface'), 'Data.DB') and not tiene(uses_de(P2, 'implementation'), 'Data.DB')
          and ok, (r0[:200], r[:400], uses_de(P2, 'implementation'), errores))

    # U3
    r0 = e(path=P, removeuses='FMX.Controls.Presentation', section='interface')
    cb = mc.como_json(d(command='check-binding', path=F)) or {}
    nombrada = [x for x in cb.get('unitsTheIdeAdds') or [] if 'FMX.Controls.Presentation' in x]
    check('U3 check-binding sin FMX.Controls.Presentation en la interfaz: unitsTheIdeAdds la nombra y clean sigue '
          'true (compila igual)', not mc.fallo(r0) and nombrada and cb.get('clean') is True
          and not cb.get('unitsTheIdeRedeclares'), (r0[:200], str(cb)[:600]))

    # U4
    r0 = e(path=P, adduses='FMX.Controls.Presentation', section='implementation')
    cb = mc.como_json(d(command='check-binding', path=F)) or {}
    nombrada = [x for x in cb.get('unitsTheIdeRedeclares') or [] if 'FMX.Controls.Presentation' in x]
    lint = d(command='lint', path=F)
    check('U4 ...y con ella en la implementacion: unitsTheIdeRedeclares la nombra (E2004 desde que el IDE guarde) y '
          'clean=false; el lint del form lo dice tambien (ROJO: clean true)',
          not mc.fallo(r0) and nombrada and cb.get('clean') is False and 'FMX.Controls.Presentation' in lint,
          (r0[:200], str(cb)[:600], lint[:300]))

    # U5
    r0 = e(path=P, removeuses='FMX.Controls.Presentation', section='implementation')
    r = e(path=P, adduses='FMX.Controls.Presentation;System.Hash')
    mezcla = (not mc.fallo(r0) and not mc.fallo(r) and mc.es(r, 'SN_ADDUSES_LAS_PIDE_EL_FORM_FMT')
              and tiene(uses_de(P, 'interface'), 'FMX.Controls.Presentation')
              and tiene(uses_de(P, 'implementation'), 'System.Hash')
              and not tiene(uses_de(P, 'implementation'), 'FMX.Controls.Presentation'))
    r2 = e(path=P, adduses='System.JSON')
    r3 = e(path=P, adduses='System.Math', section='implementation')
    guardas = (not mc.fallo(r2) and not mc.es(r2, 'SN_ADDUSES_LAS_PIDE_EL_FORM_FMT')
               and tiene(uses_de(P, 'implementation'), 'System.JSON')
               and not mc.fallo(r3) and tiene(uses_de(P, 'implementation'), 'System.Math'))
    check('U5 adduses SIN section en la unidad del form: la que el form pide (FMX.Controls.Presentation) a la interfaz '
          'con USES-029 y la que no (System.Hash) a la implementacion, en la misma llamada (ROJO: las dos a la '
          'implementacion); una sola que no pide, a la implementacion sin USES-029; con section, donde se dice',
          mezcla and guardas, (r[:500], r2[:200], r3[:200], uses_de(P, 'interface'), uses_de(P, 'implementation')))

    # U6
    FV, PV, _ = proyecto('project-vcl', 'Uv', 'vcl')
    r = d(command='insert', path=FV, classname='TDBGrid', component='Rejilla')
    check('U6 VCL: insert de un TDBGrid pone Vcl.Grids (la unidad de su TCustomGrid) y Vcl.DBGrids en la interfaz',
          not mc.fallo(r) and tiene(uses_de(PV, 'interface'), 'Vcl.Grids')
          and tiene(uses_de(PV, 'interface'), 'Vcl.DBGrids'), (r[:300], uses_de(PV, 'interface')))

    # U7
    FR, PR, _ = proyecto('project-fmx', 'Ur', 'ramas')
    ultima = [ln for ln in mc.lee(PR).splitlines() if ln.strip().startswith('FMX.Types,')]
    r0 = e(path=PR, old=ultima[0].strip() if ultima else 'NO HAY',
           new='  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls\n'
               '  {$IFDEF DEBUG}, System.Diagnostics;{$ELSE};{$ENDIF}')
    r = d(command='insert', path=FR, classname='TButton', component='Boton')
    check('U7 (guarda) un uses de la interfaz partido en ramas {$IFDEF} con FMX.StdCtrls: el insert de un TButton se '
          'escribe igual, con DSGN-271 por las de su cadena, que no entran',
          not mc.fallo(r0) and not mc.fallo(r) and 'object Boton: TButton' in mc.lee(FR)
          and mc.es(r, 'SN_DESIGNER_UNIDADES_DE_LA_CADENA_FUERA_FMT')
          and 'FMX.Controls.Presentation' not in mc.lee(PR), (r0[:300], r[:500]))

    # U8
    r = e(path=P, removeuses='System.Variants;NoEstaEnElUses', section='interface')
    check('U8 (guarda) removeuses de dos, una que no esta: quita la que esta y dice la otra (el nucleo, compartido)',
          not mc.fallo(r) and mc.es(r, 'SN_REMOVEUSES_REMOVED_FMT') and 'NoEstaEnElUses' in r
          and not tiene(uses_de(P, 'interface'), 'System.Variants'), r[:400])

    # U9
    F9, P9, _ = proyecto('project-vcl', 'Ut', 'todo')
    r0 = d(command='insert', path=F9, classname='TButton', component='Boton')
    r1 = e(path=P9, removeuses='Vcl.StdCtrls', section='interface')
    r2 = e(path=P9, old='implementation',
           new='implementation\n\nuses\n  {$IFDEF DEBUG}System.Math{$ELSE}System.Types{$ENDIF};')
    antes = open(P9, 'rb').read()
    r = e(path=P9, adduses='Vcl.StdCtrls;System.Hash')
    check('U9 adduses sin section que mezcla (Vcl.StdCtrls la pide el form, System.Hash no) con un {$IFDEF} en el uses '
          'de la implementacion: falla (USES-030 desde la 1.38) y la unidad queda como estaba (ROJO: la interfaz se '
          'quedaba escrita y la respuesta no era un fallo)',
          not mc.fallo(r0) and not mc.fallo(r1) and not mc.fallo(r2) and mc.fallo(r)
          and mc.abre(r, 'SR_USES_ENTRADA_EN_RAMAS_FMT') and open(P9, 'rb').read() == antes,
          (r0[:150], r1[:150], r2[:150], r[:400]))
finally:
    s.cierra()

mc.fin('1.35: las unidades que el IDE pone en la interfaz al guardar un form (W12)')
