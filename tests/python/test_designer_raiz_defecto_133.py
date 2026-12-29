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
  R11 a data module (VCL project and FMX project): Height and Width are written as such - the judge reads a data module
     inside a hidden form, whose ClientHeight a data module does not have (RED against c21d17a7, the first cut of R8)
  R12 ...and a key of an item of the root (TWebModule.Actions) that changes, changes (RED against c21d17a7: the line was
     taken out, and the answer did not say so)
  R13 a form with a component whose class is not installed changes its Width too (RED against c21d17a7: ok and nothing
     done, in 10 of the 138 VCL forms of the samples)
  R14 ...and when the judge of the root is not valid (a component whose code fails while loading: a jump nobody owns),
     the answer says so, DSGN-164, as for any component (it was silent). With the TitlebarPanel sample of RAD Studio
  R15 two properties of the root that undo each other in one call: the one that lost says so (DSGN-278), with what it holds
     if the file has it (RED against c21d17a7: Width was "the value its class already gives", ClientWidth said nothing)

Usage:  python tests/python/test_designer_raiz_defecto_133.py [path-to-DelphiLspMcp.exe]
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
    r = call('delphi_designer', {'command': 'set', 'path': path, 'component': comp, 'prop': prop, 'value': valor}, 300)
    return mc.como_json(r) or {'respuesta': r}  # la negativa, para el detalle: salia {}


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

    # R11: un modulo de datos en cada marco (el .dfm es .dfm en los dos)
    for marco, form in (('VCL', vcl), ('FMX', fmx2)):
        d = os.path.dirname(form)
        r = call('delphi_create', {'kind': 'datamodule', 'name': 'UDatos' + marco, 'project': glob.glob(os.path.join(d, '*.dproj'))[0]}, 300)
        dm = os.path.join(d, 'UDatos%s.dfm' % marco)
        check('preparacion: un modulo de datos %s' % marco, not mc.fallo(r) and os.path.isfile(dm), r[:300])
        r = call('delphi_designer', {'command': 'set', 'path': dm, 'component': raiz_de(dm), 'props': 'Height=333;Width=444'})
        b = bloque_raiz(dm)
        check('R11 un modulo de datos %s guarda su Height y su Width por su nombre' % marco,
              not mc.fallo(r) and medida(dm, 'Height') == 333 and medida(dm, 'Width') == 444
              and not any('Client' in l for l in b) and 'storedIn' not in r, (r[:500], b))

    # R12: un item de una coleccion de la raiz
    web = os.path.join(RAIZ, 'UWeb.dfm')
    mc.escribe_bytes(os.path.join(RAIZ, 'UWeb.pas'), b'unit UWeb;\r\n\r\ninterface\r\n\r\nuses\r\n  System.SysUtils, System.Classes, Web.HTTPApp;\r\n'
                     b'\r\ntype\r\n  TWebModule1 = class(TWebModule)\r\n  end;\r\n\r\nimplementation\r\n\r\n{$R *.dfm}\r\n\r\nend.\r\n')
    mc.escribe_bytes(web, b"object WebModule1: TWebModule1\r\n  Actions = <\r\n    item\r\n      Name = 'A0'\r\n      PathInfo = '/b'\r\n    end\r\n"
                     b"    item\r\n      Name = 'A1'\r\n      PathInfo = '/a'\r\n    end>\r\n  Height = 230\r\n  Width = 415\r\nend\r\n")
    j = pon(web, 'WebModule1', 'Actions[1].PathInfo', "'/c'")
    check('R12 la clave de un item de la raiz cambia, y la respuesta da su linea', j.get('ok') and j.get('line') == 9
          and "PathInfo = '/c'" in mc.lee(web) and "PathInfo = '/a'" not in mc.lee(web), (j, mc.lee(web)))

    # R13: un hijo de una clase sin instalar; R14: uno cuyo codigo falla al cargar
    def form_vcl(nombre, dentro):
        p = os.path.join(RAIZ, nombre + '.dfm')
        mc.escribe_bytes(os.path.join(RAIZ, nombre + '.pas'), ('unit %s;\r\n\r\ninterface\r\n\r\nuses\r\n  Vcl.Forms;\r\n\r\ntype\r\n  T%s = class(TForm)\r\n'
                         '  end;\r\n\r\nimplementation\r\n\r\n{$R *.dfm}\r\n\r\nend.\r\n' % (nombre, nombre)).encode())
        mc.escribe_bytes(p, ("object %s: T%s\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'x'\r\n  ClientHeight = 200\r\n  ClientWidth = 300\r\n"
                             '%send\r\n' % (nombre, nombre, dentro)).encode())
        return p

    f13 = form_vcl('FrmSinInstalar', '  object Raro1: TNoInstaladaR13\r\n    Left = 8\r\n    Top = 8\r\n    Algo = 3\r\n  end\r\n')
    j = pon(f13, 'FrmSinInstalar', 'Width', '800')
    cw = medida(f13, 'ClientWidth')
    check('R13 un form con un componente sin instalar: su Width, en ClientWidth, y el componente como estaba', j.get('ok')
          and cw is not None and 760 <= cw < 800 and medida(f13, 'Width') is None and 'Algo = 3' in mc.lee(f13)
          and not mc.es(str(j), 'SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT'), (str(j)[:500], mc.lee(f13)))
    # R15: la ultima gana, y la otra lo dice
    f15 = form_vcl('FrmDosTamanos', '')
    r = call('delphi_designer', {'command': 'set', 'path': f15, 'component': 'FrmDosTamanos', 'props': 'Width=800;ClientWidth=700'})
    ps = {x.get('prop'): x for x in mc.como_json(r).get('props', [])}
    check('R15 Width=800;ClientWidth=700: queda 700 y Width dice que otra la cambio (DSGN-278)', medida(f15, 'ClientWidth') == 700
          and medida(f15, 'Width') is None and mc.es(ps.get('Width', {}).get('notStored', ''), 'SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT'), r[:900])
    r = call('delphi_designer', {'command': 'set', 'path': f15, 'component': 'FrmDosTamanos', 'props': 'ClientWidth=600;Width=800'})
    ps = {x.get('prop'): x for x in mc.como_json(r).get('props', [])}
    cw = medida(f15, 'ClientWidth')
    check('R15 ...y al reves, manda Width y ClientWidth dice como queda (storedAs y DSGN-278)', cw is not None and 760 <= cw < 800
          and str(ps.get('ClientWidth', {}).get('storedAs')) == '%d' % cw
          and mc.es(ps.get('ClientWidth', {}).get('storedNote', ''), 'SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT')
          and 'ClientWidth = %d' % cw == ps.get('Width', {}).get('storedIn'), r[:900])

    muestra = os.path.join(os.environ.get('PUBLIC', r'C:\Users\Public'), 'Documents', 'Embarcadero', 'Studio', '37.0', 'Samples',
                           'Object Pascal', 'VCL', 'Titlebar', 'TitlebarPanel', 'Main.dfm')
    if os.path.isfile(muestra):
        d14 = os.path.join(RAIZ, 'titulo')
        os.makedirs(d14)
        for ext in ('.dfm', '.pas'):
            mc.escribe_bytes(os.path.join(d14, 'Main' + ext), open(muestra[:-4] + ext, 'rb').read())
        j = pon(os.path.join(d14, 'Main.dfm'), 'FrmMain', 'Width', '777')
        check('R14 un salto sin dueno al cargar: escrito como se dio y dicho (DSGN-164)', j.get('ok')
              and mc.es(str(j), 'SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT'), str(j)[:600])
    else:
        print('NOTA: R14 no se mide: sin los ejemplos de RAD Studio (%s)' % mc.real(muestra))
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('designer set on the root form to its default stores nothing 1.33')
