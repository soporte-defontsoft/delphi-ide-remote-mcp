# -*- coding: utf-8 -*-
"""E2E battery for 1.33 - delphi_designer set on the ROOT form to its property's default stores nothing.

Field report (an agent on a real FMX project, 1.31.0, reproduced against 1.32.0): `set` of `Quality=SystemDefault`
on the form - its default (`property Quality ... default TCanvasQuality.SystemDefault`) - left
`Quality = SystemDefault` in the .fmx; on a component inside the form the same answers `notStored` (DSGN-165)
and writes nothing, as the IDE stores it. The judge of the IDE's writer was never asked for the root
(Lsp.DesignerEdit.ConLasPropiedadesDelIde, since 1.22.1: "the root, as is"). Now it is asked, narrowly: only
whether it stores what was SET; a property it does not store is taken out and answered DSGN-165, the rest of
the root's block is untouched, and only when what the writer writes of the root is already in ours (one stored
under another name would bring a new line and be lost).

  R1 FMX root: Quality=HighQuality is written; Quality=SystemDefault takes the line out, notStored DSGN-165
  R2 FMX root: Transparency=True is written; Transparency=False takes it out, notStored
  R3 control: a root value that is not the default (Caption) is written as before, no notStored
  R4 control: a component inside (Enabled back to True): notStored as before
  R5 VCL root: AlphaBlend=True is written; AlphaBlend=False takes it out, notStored
  R6 control: the rest of the root block is byte for byte as before the round trip (FMX and VCL)
  R7 VCL root: set OnCreate=FormCreate (a published method) keeps its line, no notStored - the judge cannot apply
     an event (no code there) and the root's first version took it out (D1 of the 1.33 reviewers; RED against the
     build of 10-dec 14:12, which had the root judge without LaConservaDelFichero)
  R8 VCL root with ClientWidth written: set Width=800 is not a false DSGN-165 - the judge reads what was set LAST
     (D4; RED against that build) - and it is what the IDE stores for it: ClientWidth, changed, with no Width line, said
     in storedIn (1.38; RED against 1.37: "ok" with Width = 800 in front of a ClientWidth = 620, the one the form loads)
  R9 the same with Width and Height in one call, and with an anchored child that moves
  R10 FMX root: Width and Height too

Usage:  python tests/test_designer_raiz_defecto_133.py [path-to-DelphiLspMcp.exe]
"""
import glob, json, os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('designer_raiz_defecto_133')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
RAIZ = os.path.join(BASE, 'raiz')
os.makedirs(RAIZ)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ}), nombre='designer-raiz', t=300)
call = srv.call


def form_de(kind, nombre, ext):
    d = os.path.join(RAIZ, nombre)
    r = call('delphi_create', {'kind': kind, 'name': nombre, 'dir': d}, 300)
    check('preparacion: %s %s' % (kind, nombre), not mc.fallo(r), r[:200])
    return glob.glob(os.path.join(d, '*.' + ext))[0]


def raiz_de(path):
    j = mc.como_json(call('delphi_designer', {'command': 'tree', 'path': path, 'maxdepth': 1}))
    return (j.get('root') or {}).get('name', '')


def pon(path, comp, prop, valor):
    return mc.como_json(call('delphi_designer', {'command': 'set', 'path': path, 'component': comp,
                                                 'prop': prop, 'value': valor}, 300))


def bloque_raiz(path):
    # las lineas de propiedades de la raiz (hasta el primer hijo o su end)
    lineas = open(path, encoding='utf-8-sig').read().splitlines()
    out = []
    for l in lineas[1:]:
        if l.startswith('  object ') or l.startswith('  inherited ') or l == 'end':
            break
        out.append(l)
    return out


def linea(path, prop):
    return any(l.strip().startswith(prop + ' = ') for l in bloque_raiz(path))


try:
    # set valida contra las tablas del disenador y la cache de las baterias empieza vacia: sin
    # esperarlas, R1 caia en DSGN-051 cuando ninguna bateria anterior las habia dejado hechas
    # (medido el 11-dic-2026 con la cache vacia: el primer set espero 30 s y contesto DSGN-051)
    for fw, r in mc.espera_tablas(call):
        check('fixture: la tabla %s del disenador, lista' % fw.upper(), mc.tabla_lista(r), r[:200])
    fmx = form_de('project-fmx', 'PFmx', 'fmx')
    rf = raiz_de(fmx)
    antes_fmx = bloque_raiz(fmx)

    j = pon(fmx, rf, 'Quality', 'HighQuality')
    check('R1 FMX raiz: Quality=HighQuality se escribe', j.get('ok') and linea(fmx, 'Quality'), str(j)[:300])
    j = pon(fmx, rf, 'Quality', 'SystemDefault')
    check('R1 ...y Quality=SystemDefault, su valor por defecto, quita la linea y dice notStored (DSGN-165)',
          j.get('ok') and not linea(fmx, 'Quality') and mc.es(j.get('notStored', ''), 'SN_DESIGNER_IDE_NO_GUARDA_FMT'),
          str(j)[:400] + ' | ' + str(bloque_raiz(fmx)))

    j = pon(fmx, rf, 'Transparency', 'True')
    check('R2 FMX raiz: Transparency=True se escribe', j.get('ok') and linea(fmx, 'Transparency'), str(j)[:300])
    j = pon(fmx, rf, 'Transparency', 'False')
    check('R2 ...y Transparency=False la quita, notStored',
          j.get('ok') and not linea(fmx, 'Transparency') and 'notStored' in j, str(j)[:400])
    check('R6 FMX: el resto del bloque de la raiz queda como estaba', bloque_raiz(fmx) == antes_fmx,
          '%s\n%s' % (antes_fmx, bloque_raiz(fmx)))

    j = pon(fmx, rf, 'Caption', "'Hola'")
    check('R3 control: un valor de la raiz que no es el de la clase (Caption) se escribe, sin notStored',
          j.get('ok') and linea(fmx, 'Caption') and "'Hola'" in ' '.join(bloque_raiz(fmx)) and 'notStored' not in j,
          str(j)[:300])

    j = mc.como_json(call('delphi_designer', {'command': 'insert', 'path': fmx, 'classname': 'TButton',
                                              'component': 'Boton1'}, 300))
    pon(fmx, 'Boton1', 'Enabled', 'False')
    j = pon(fmx, 'Boton1', 'Enabled', 'True')
    check('R4 control: un componente de dentro, Enabled de vuelta a True: notStored como antes',
          j.get('ok') and 'notStored' in j, str(j)[:300])

    vcl = form_de('project-vcl', 'PVcl', 'dfm')
    rv = raiz_de(vcl)
    antes_vcl = bloque_raiz(vcl)
    j = pon(vcl, rv, 'AlphaBlend', 'True')
    check('R5 VCL raiz: AlphaBlend=True se escribe', j.get('ok') and linea(vcl, 'AlphaBlend'), str(j)[:300])
    j = pon(vcl, rv, 'AlphaBlend', 'False')
    check('R5 ...y AlphaBlend=False la quita, notStored',
          j.get('ok') and not linea(vcl, 'AlphaBlend') and 'notStored' in j, str(j)[:400] + ' | ' + str(bloque_raiz(vcl)))
    check('R6 VCL: el resto del bloque de la raiz queda como estaba', bloque_raiz(vcl) == antes_vcl,
          '%s\n%s' % (antes_vcl, bloque_raiz(vcl)))

    vcl2 = form_de('project-vcl', 'PVcl2', 'dfm')
    t2 = mc.como_json(call('delphi_designer', {'command': 'tree', 'path': vcl2, 'maxdepth': 1}))
    rv2, clase2 = (t2.get('root') or {}).get('name', ''), (t2.get('root') or {}).get('class', '')
    r = call('delphi_edit', {'path': vcl2[:-4] + '.pas', 'insert': 'metodo', 'inclass': clase2,
                             'visibility': 'published',
                             'code': 'procedure FormCreate(Sender: TObject);\nbegin\nend;'})
    check('R7 preparacion: FormCreate publicado en %s' % clase2, not mc.fallo(r), r[:200])
    j = pon(vcl2, rv2, 'OnCreate', 'FormCreate')
    check('R7 VCL raiz: OnCreate=FormCreate se queda escrito y sin notStored (ROJO contra el build de las 14:12)',
          j.get('ok') and linea(vcl2, 'OnCreate') and 'notStored' not in j,
          str(j)[:400] + ' | ' + str(bloque_raiz(vcl2)))
    check('R8 preparacion: la raiz VCL trae ClientWidth escrito', linea(vcl2, 'ClientWidth'), bloque_raiz(vcl2))
    ancho = [l for l in bloque_raiz(vcl2) if 'ClientWidth' in l]
    j = pon(vcl2, rv2, 'Width', '800')
    check('R8 VCL raiz: Width=800 con ClientWidth escrito no es un DSGN-165 falso (ROJO contra el build de las 14:12)',
          j.get('ok') and 'notStored' not in j and [l for l in bloque_raiz(vcl2) if 'ClientWidth' in l] != ancho,
          str(j)[:400] + ' | ' + str(bloque_raiz(vcl2)))

    def medida(f, prop):
        return next((float(l.split('=')[1]) for l in bloque_raiz(f) if l.strip().startswith(prop + ' = ')), None)

    cw = medida(vcl2, 'ClientWidth')
    check('R8 ...en su ClientWidth (800 menos el marco), sin linea Width, y storedIn lo dice (ROJO contra la 1.37)',
          cw is not None and 760 <= cw < 800 and medida(vcl2, 'Width') is None
          and str(j.get('storedIn', '')).strip() == 'ClientWidth = %d' % cw, str(j)[:500] + ' | ' + str(bloque_raiz(vcl2)))
    r = call('delphi_designer', {'command': 'insert', 'path': vcl2, 'classname': 'TButton', 'component': 'Der',
                                 'props': 'Left=500;Top=8;Anchors=[akTop, akRight]'})
    check('R9 preparacion: un boton anclado a la derecha', not mc.fallo(r), r[:200])
    r = call('delphi_designer', {'command': 'set', 'path': vcl2, 'component': rv2, 'props': 'Width=900;Height=600'})
    cw2, ch2 = medida(vcl2, 'ClientWidth'), medida(vcl2, 'ClientHeight')
    check('R9 VCL raiz: Width y Height en la misma llamada, en ClientWidth y ClientHeight, y el anclado se mueve con ella',
          not mc.fallo(r) and cw2 == cw + 100 and 540 <= (ch2 or 0) < 600 and medida(vcl2, 'Width') is None
          and medida(vcl2, 'Height') is None and 'Left = %d' % (500 + 100) in mc.lee(vcl2), (cw, cw2, ch2, r[:600]))

    fmx2 = form_de('project-fmx', 'PFmx2', 'fmx')
    t3 = mc.como_json(call('delphi_designer', {'command': 'tree', 'path': fmx2, 'maxdepth': 1}))
    rf2 = (t3.get('root') or {}).get('name', '')
    antes_fmx2 = (medida(fmx2, 'ClientWidth'), medida(fmx2, 'ClientHeight'))
    r = call('delphi_designer', {'command': 'set', 'path': fmx2, 'component': rf2, 'props': 'Width=900;Height=600'})
    check('R10 FMX raiz: Width y Height, en lo que guarda el IDE, y dicho', not mc.fallo(r)
          and medida(fmx2, 'ClientWidth') != antes_fmx2[0] and medida(fmx2, 'Width') is None, (antes_fmx2, r[:500], bloque_raiz(fmx2)))
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('designer set on the root form to its default stores nothing 1.33')
