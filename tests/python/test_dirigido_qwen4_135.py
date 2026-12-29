"""1.35: lo que encontro el dirigido de la 1.35 con qwen4-35b-a3b-nvfp4 por Hermes en la VM (18-dic-2026), medido
aqui antes de arreglarlo (los tres primeros, iguales en la 1.34.0: no eran de la 1.35).

  Q1 delphi_move de un .dproj a otro nombre en su carpeta, sin su .dpr: MOVE-029 dice que el .dproj y su fuente
     principal se llaman distinto y que el build fallara (ROJO: nada lo decia). Medido el juez: msbuild nombra el
     .res por el .dproj ($(MSBuildProjectName), CodeGear.Delphi.Targets) y el {$R *.res} del .dpr pide el suyo
  Q2 ...y su build falla (E1026) con projectNameNote, BUILD-085, que dice la causa y save-as (ROJO)
  Q3 (guarda) de vuelta a su nombre: sin MOVE-029, y el build compila sin projectNameNote
  Q4 set con items de DOS entradas del MISMO componente (Text y Tag de un boton): el alsoWritten de la primera no
     trae el Tag de la segunda, y la nota cuenta UN componente (ROJO: "Tag = 2" con DSGN-189, "Set 2 components")
  Q5 (guarda) lo que el escritor del IDE escribe de verdad sigue en alsoWritten: el Width de un TListBox FMX en la
     misma tanda que el Text de otro componente
  Q6 check-binding de un form que cuadra con unitsTheIdeAdds no vacio: su nota lo dice (DSGN-273) (ROJO: solo
     DSGN-034, y quien leia clean=true no lo veia)

Y lo que encontro el COMPLETO con el mismo modelo (preexistente):

  Q7 delphi_create de un proyecto en una unidad virtual que esta sesion no sirve (srvz:\\X): CFG-006 con las que si
     sirve, como delphi_move (ROJO: GUARD-021 "is a RELATIVE path" y "Repeat with the full path")
  Q8 ...y una unidad suelta (kind=unit sin project) en ella: CFG-006 (ROJO: CREATE-002, "dir = the ABSOLUTE folder")
  Q9 (guarda) una de verdad relativa sigue como antes: el proyecto, GUARD-021; la unidad suelta, CREATE-002
"""
import atexit
import glob
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('dirigido_qwen4_135')
JAIL = os.path.join(BASE, 'jail')
for _sub in ('uno', 'dos'):
    os.makedirs(os.path.join(JAIL, _sub))
atexit.register(mc.borra, BASE)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='dirigido-qwen4-135', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])

    # Q1-Q3
    UNO = os.path.join(JAIL, 'uno')
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Uno', 'dir': UNO})
    r = s.call('delphi_move', {'path': os.path.join(UNO, 'Uno.dproj'), 'dest': os.path.join(UNO, 'UnoB.dproj')})
    check('Q1 un .dproj renombrado sin su .dpr: MOVE-029, con su fuente y save-as (ROJO: nada lo decia)',
          not mc.fallo(r) and mc.es(r, 'SN_MOVE_PROYECTO_OTRO_NOMBRE_FMT') and 'Uno.dpr' in r and 'save-as' in r,
          r[:600])
    b = s.call('delphi_build', {'project': os.path.join(UNO, 'UnoB.dproj')}, t=600)
    j = mc.como_json(b) or {}
    check('Q2 ...su build falla (E1026 del .res) con projectNameNote, BUILD-085 (ROJO)',
          j.get('success') is False and 'E1026' in str(j.get('errors'))
          and mc.es(j.get('projectNameNote') or '', 'SN_BUILD_PROYECTO_OTRO_NOMBRE_FMT'), b[:700])
    r = s.call('delphi_move', {'path': os.path.join(UNO, 'UnoB.dproj'), 'dest': os.path.join(UNO, 'Uno.dproj')})
    b = s.call('delphi_build', {'project': os.path.join(UNO, 'Uno.dproj')}, t=600)
    j = mc.como_json(b) or {}
    check('Q3 (guarda) de vuelta a su nombre: sin MOVE-029, y compila sin projectNameNote',
          not mc.fallo(r) and not mc.es(r, 'SN_MOVE_PROYECTO_OTRO_NOMBRE_FMT') and j.get('success') is True
          and 'projectNameNote' not in j, (r[:300], b[:400]))

    # Q4-Q5
    DOS = os.path.join(JAIL, 'dos')
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Dos', 'dir': DOS})
    F = (glob.glob(os.path.join(DOS, '*.fmx')) or [''])[0]
    P = F[:-4] + '.pas'
    r0 = d(command='insert', path=F, items=[{'classname': 'TButton', 'component': 'Boton', 'props': 'Text=F1'},
                                            {'classname': 'TListBox', 'component': 'Lista'}])
    r = d(command='set', path=F, items=[{'component': 'Boton', 'prop': 'Text', 'value': 'F1b'},
                                        {'component': 'Boton', 'prop': 'Tag', 'value': '2'}])
    j = mc.como_json(r) or {}
    items = j.get('items') or []
    primero = items[0] if items else {}
    check('Q4 set con items de dos entradas del mismo componente: el alsoWritten de la primera no trae el Tag de la '
          'segunda, y la nota cuenta un componente (ROJO: "Tag = 2" y "Set 2 components")',
          # (desde la 1.38 van en UNA respuesta, la del componente, con sus dos propiedades)
          not mc.fallo(r0) and not mc.fallo(r)
          and [x.get('prop') for i in items for x in i.get('props') or []] == ['Text', 'Tag']
          and 'Tag = 2' not in str(primero.get('alsoWritten') or '') and 'Set 1 component(s)' in (j.get('note') or ''),
          r[:700])
    r = d(command='set', path=F, items=[{'component': 'Boton', 'prop': 'Text', 'value': 'F1c'},
                                        {'component': 'Lista', 'prop': 'Width', 'value': '150'}])
    j = mc.como_json(r) or {}
    items = j.get('items') or []
    lista = items[1] if len(items) > 1 else {}
    check('Q5 (guarda) el Width de un TListBox FMX en una tanda con otro componente: su alsoWritten sigue diciendo lo '
          'que escribe el escritor del IDE (Size.*), y la nota cuenta dos componentes',
          not mc.fallo(r) and 'Size.' in str(lista.get('alsoWritten') or '') + str(lista.get('props') or '')
          and 'Set 2 component(s)' in (j.get('note') or ''), r[:900])

    # Q6
    r0 = s.call('delphi_edit', {'path': P, 'removeuses': 'FMX.Controls.Presentation', 'section': 'interface'})
    cb = mc.como_json(d(command='check-binding', path=F)) or {}
    check('Q6 check-binding de un form que cuadra con unitsTheIdeAdds no vacio: su nota lo dice (DSGN-273) (ROJO)',
          not mc.fallo(r0) and cb.get('clean') is True and cb.get('unitsTheIdeAdds')
          and mc.es(cb.get('note') or '', 'SN_DESIGNER_BINDING_IDE_ANADE_FMT'), str(cb)[:700])

    # Q7-Q9
    r1 = s.call('delphi_create', {'kind': 'project-console', 'name': 'PFuera', 'dir': 'srvz:\\TestFuera'})
    s.call('delphi_workspace', {})
    check('Q7 un proyecto en una unidad virtual que la sesion no sirve: CFG-006, como delphi_move (ROJO: GUARD-021)',
          mc.abre(r1, 'SR_UNIT_UNKNOWN_FMT') and not mc.es(r1, 'SR_GUARD_RUTA_RELATIVA_FMT'), r1[:400])
    r2 = s.call('delphi_create', {'kind': 'unit', 'name': 'UFuera', 'dir': 'srvz:\\TestFuera'})
    s.call('delphi_workspace', {})
    check('Q8 ...y una unidad suelta en ella: CFG-006 (ROJO: CREATE-002)',
          mc.abre(r2, 'SR_UNIT_UNKNOWN_FMT') and not mc.es(r2, 'SR_CREATE_UNIT_NEED_PROJECT'), r2[:400])
    r3 = s.call('delphi_create', {'kind': 'project-console', 'name': 'PRel', 'dir': 'Relativa'})
    s.call('delphi_workspace', {})
    r4 = s.call('delphi_create', {'kind': 'unit', 'name': 'URel', 'dir': 'Relativa'})
    check('Q9 (guarda) una de verdad relativa, como antes: el proyecto GUARD-021, la unidad suelta CREATE-002',
          mc.abre(r3, 'SR_GUARD_RUTA_RELATIVA_FMT') and mc.abre(r4, 'SR_CREATE_UNIT_NEED_PROJECT'), (r3[:300], r4[:300]))
finally:
    s.cierra()

mc.fin('1.35: lo que encontro el dirigido con Qwen4 por Hermes')
