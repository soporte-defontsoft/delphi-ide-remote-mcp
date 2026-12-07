# -*- coding: utf-8 -*-
"""DSGN-061 de la 1.20 (Hermes, 12-oct): lo que el LECTOR del IDE no carga de
un form llegaba mal por dos caminos. Un valor de una propiedad que la clase
guarda POR CODIGO (FontColor = -65536 en un TEdit FMX: la tabla no sabe su
tipo) entraba por delphi_edit sin aviso, el lint decia CLEAN y preview
contestaba DSGN-061 INTERNAL. Y un entero que no cabe en una publicada
(TextSettings.FontColor = $FF00A152) lo saltaba el Ignore del renderizador sin
consumirlo, y preview solo decia "Stream read error". Medido en produccion el
16-oct (1.19.3 + ffa2dd1). Ahora preview dice DSGN-153 con lo que dijo el
lector y su linea, y cuando la tabla calla se le pregunta al lector en el lint
(CLEAN solo si carga), tras delphi_edit y el changeset (EDIT-127) y en upload.

  L1 delphi_edit escribe FontColor = -65536: EDIT-127 con su linea y lo que
     dijo el lector (ROJO en produccion: ni una palabra)
  L2 lint de ese form: no CLEAN, el lector con su linea (ROJO: LINT CLEAN)
  L3 preview: DSGN-153, no DSGN-061, con 'Error reading Edit1.FontColor' y su
     linea (ROJO: DSGN-061 INTERNAL)
  L4 TextSettings.FontColor = $FF00A152: preview DSGN-153 con la CAUSA
     (Edit1.TextSettings.FontColor), no solo "Stream read error" (ROJO)
  L5 un changeset que escribe FontColor = -65536: EDIT-127 en sus avisos (ROJO)
  L6 upload de un form entero con FontColor = -65536: "designer" con EDIT-127
     (ROJO: ok y nada mas)
  L7 upload a trozos: el primero (a medias, sin sha256) no se juzga, pero lo
     DICE (designerNote, UPLOAD-013, con lo que dijo el parser); el ultimo,
     con sha256, si
  L8 el control: un form sano con lineas que la clase guarda por codigo
     (DesignerMasterStyle, la raiz juzgada por su .pas): lint CLEAN y
     delphi_edit sin EDIT-127
  L9 una clase de terceros que no esta (el ayudante la sustituye): lo que el
     lector se salta de ELLA no es un aviso del lector (es la nota DSGN-039)
  L10 upload ENTERO sin sha256 de un form con el BOM mal transcrito (Hermes,
     hermes-120 de la 1.20: ok:true y nada mas): designerNote con UPLOAD-013
     y lo que dijo el parser (ROJO en 708ed8b)
  L9b control de L9: en ese mismo form, lo que la edicion trae y el lector no
     carga SI es su aviso (EDIT-127), y lo de X1 no
  L11 con el lector en ALEMAN (el RTL del ayudante habla el idioma de
     Windows; el servidor partia su mensaje con el ingles, medido el
     18-oct-2026). Desde V65 de la 1.24 el idioma de un exe no se elige dentro
     del contenedor: se llama al AYUDANTE a mano y se mide que dice lo que no
     cargo en aleman y PARTIDO (|Edit1|FontColor|), lo que el lint necesita
     para ponerle su linea; que el servidor lo lee en cualquier idioma lo mide
     una unitaria. (El L12 de antes, L9 en aleman, se fue con el: no hay
     check suyo aqui; revisor de baterias de la 1.27)

Uso:  python tests/test_lector_puertas_120.py [ruta-a-DelphiLspMcp.exe]
"""
import base64
import hashlib
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('lector_puertas_120')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)

FMX = ("object FormC: TFormC\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'C'\r\n  ClientHeight = 480\r\n"
       "  ClientWidth = 640\r\n  FormFactor.Width = 320\r\n  FormFactor.Height = 480\r\n"
       "  FormFactor.Devices = [Desktop]\r\n  DesignerMasterStyle = 0\r\n{otro}"
       "  object Edit1: TEdit\r\n    Position.X = 10.000000000000000000\r\n"
       "    Position.Y = 10.000000000000000000\r\n    TabOrder = 0\r\n{dentro}  end\r\nend\r\n")
TERCEROS = "  object X1: TComponenteQueNoExiste1201\r\n    Foo = 1\r\n  end\r\n"
PAS = ("unit {u};\r\n\r\ninterface\r\n\r\nuses\r\n  System.SysUtils, System.Types, System.UITypes, "
       "System.Classes, System.Variants,\r\n  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, "
       "FMX.Edit;\r\n\r\ntype\r\n  TFormC = class(TForm)\r\n    Edit1: TEdit;\r\n  end;\r\n\r\nvar\r\n"
       "  FormC: TFormC;\r\n\r\nimplementation\r\n\r\n{$R *.fmx}\r\n\r\nend.\r\n")


def texto(dentro='', otro=''):
    return FMX.replace('{otro}', otro).replace('{dentro}', dentro)


def form(nombre, dentro='', otro=''):
    p = os.path.join(JAIL, nombre + '.fmx')
    open(p, 'wb').write(b'\xef\xbb\xbf' + texto(dentro, otro).encode('utf-8'))
    open(os.path.join(JAIL, nombre + '.pas'), 'wb').write(PAS.replace('{u}', nombre).encode('utf-8'))
    return p


def linea_de(p, trozo):
    """La linea (1-based) del form en disco que contiene trozo."""
    for i, l in enumerate(open(p, 'rb').read().decode('utf-8-sig').split('\r\n')):
        if trozo in l:
            return i + 1
    return 0


MALO = '    FontColor = -65536'
# lo que dice el lector sale en el idioma de SU RTL, el de Windows (en uno aleman, "Fehler beim Lesen
# von Edit1.FontColor: ..."): no se copia su ingles, se le pregunta al juez - el ayudante que lanza
# ESTE servidor (copia_exe lo puso a su lado), a mano y sin elegirle idioma (mc.juez_en_idioma)
RENDER = os.path.join(os.path.dirname(EXE), 'DelphiFormRenderFmx.exe')
# lo que dice el parser del IDE de un form que no lee (DSGN-123), por su formato: el fichero, la linea
# y lo que dijo el parser, tambien en el idioma de su RTL
PARSER = re.compile(mc.patron_de_formato('SN_DSGN_PARSER_FMT'), re.S)


def dijo_el_lector(p, propiedad, componente='Edit1'):
    """El mensaje entero del lector sobre componente.propiedad al cargar p, segun el juez."""
    return mc.lo_que_dijo_el_lector(mc.juez_en_idioma(RENDER, p), componente, propiedad)[1]


def en_la_linea(n):
    """'  line N: ', como el servidor pone su linea a lo que dijo el lector (SF_DSGN_LINEA_AVISO_FMT)."""
    return mc.trozo_de_formato('SF_DSGN_LINEA_AVISO_FMT', 0, n)


def lo_lleva(r, dicho):
    """r trae lo que dijo el lector; sin nada dicho (el juez no contesto) no pasa en verde."""
    return bool(dicho) and dicho in r


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='lector-puertas', t=240)
try:
    # la auditoria de una edicion no espera a las tablas: tienen que estar
    for fw, r in mc.espera_tablas(srv.call):
        check('L0 la tabla %s esta lista' % fw, mc.tabla_lista(r), r[:200])

    p = form('UL1')
    r = srv.call('delphi_edit', {'path': p, 'old': '    TabOrder = 0', 'new': '    TabOrder = 0\r\n' + MALO}, t=240)
    n = linea_de(p, 'FontColor = -65536')
    LECTOR = dijo_el_lector(p, 'FontColor')
    check('L1 delphi_edit escribe FontColor = -65536: EDIT-127 con su linea (%d) y lo que dijo el lector' % n,
          not mc.rechazado(r) and mc.es(r, 'SN_EDIT_AVISO_LECTOR_FMT') and en_la_linea(n) in r and lo_lleva(r, LECTOR),
          (LECTOR, r[-700:]))

    r = srv.call('delphi_designer', {'path': p, 'command': 'lint'}, t=240)
    check('L2 lint de ese form: no CLEAN, el lector con su linea',
          not mc.es(r, 'SN_DESIGNER_LINT_OK_FMT') and mc.es(r, 'SN_DESIGNER_LINT_BAD_FMT') and en_la_linea(n) in r
          and lo_lleva(r, LECTOR),
          r[:600])

    r = srv.call('delphi_designer', {'path': p, 'command': 'preview', 'maxwidth': 200}, t=240)
    check('L3 preview: DSGN-153 (el fichero), no DSGN-061 INTERNAL, con lo que dijo el lector y su linea',
          mc.abre(r, 'SR_DESIGNER_NO_CARGA_FMT') and not mc.es(r, 'SR_DESIGNER_RENDER_FALLO_FMT') and lo_lleva(r, LECTOR)
          and en_la_linea(n) in r, r[:600])

    p = form('UL4', dentro='    TextSettings.FontColor = $FF00A152\r\n')
    n = linea_de(p, 'TextSettings.FontColor')
    causa = dijo_el_lector(p, 'TextSettings.FontColor')
    r = srv.call('delphi_designer', {'path': p, 'command': 'preview', 'maxwidth': 200}, t=240)
    check('L4 un entero que no cabe: preview DSGN-153 con la CAUSA y su linea (%d), no solo Stream read error' % n,
          mc.abre(r, 'SR_DESIGNER_NO_CARGA_FMT') and lo_lleva(r, causa)
          and en_la_linea(n) in r, (causa, r[:600]))

    p = form('UL5')
    r = srv.call('delphi_changeset', {'command': 'begin'})
    m = re.search(r'CHANGESET (\S+) opened', r)
    cid = m.group(1) if m else ''
    srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'edit', 'path': p,
                                  'old': '    TabOrder = 0', 'new': '    TabOrder = 0\r\n' + MALO})
    srv.call('delphi_changeset', {'command': 'preview', 'id': cid}, t=240)
    r = srv.call('delphi_changeset', {'command': 'commit', 'id': cid}, t=240)
    check('L5 un changeset que escribe FontColor = -65536: EDIT-127 en sus avisos',
          bool(cid) and not mc.rechazado(r) and mc.es(r, 'SN_EDIT_AVISO_LECTOR_FMT') and lo_lleva(r, LECTOR), r[-700:])

    malo = b'\xef\xbb\xbf' + texto(MALO + '\r\n').encode('utf-8')
    open(os.path.join(JAIL, 'UL6.pas'), 'wb').write(PAS.replace('{u}', 'UL6').encode('utf-8'))
    p = os.path.join(JAIL, 'UL6.fmx')
    r = srv.call('delphi_upload', {'path': p, 'offset': 0, 'chunkbase64': base64.b64encode(malo).decode()}, t=240)
    j = mc.como_json(r)
    check('L6 upload de un form entero con FontColor = -65536: "designer" con EDIT-127, sin designerNote',
          not mc.fallo(r) and mc.es(' '.join(j.get('designer') or []), 'SN_EDIT_AVISO_LECTOR_FMT')
          and 'designerNote' not in j, r[:600])

    open(os.path.join(JAIL, 'UL7.pas'), 'wb').write(PAS.replace('{u}', 'UL7').encode('utf-8'))
    p = os.path.join(JAIL, 'UL7.fmx')
    mitad = len(malo) // 2
    r1 = srv.call('delphi_upload', {'path': p, 'offset': 0,
                                    'chunkbase64': base64.b64encode(malo[:mitad]).decode()}, t=240)
    r2 = srv.call('delphi_upload', {'path': p, 'offset': mitad,
                                    'chunkbase64': base64.b64encode(malo[mitad:]).decode(),
                                    'sha256': hashlib.sha256(malo).hexdigest()}, t=240)
    j1, j2 = mc.como_json(r1), mc.como_json(r2)
    check('L7 a trozos: el primero (a medias, sin sha256) no se juzga pero lo dice; el ultimo, con sha256, si',
          not mc.fallo(r1) and 'designer' not in j1 and mc.es(j1.get('designerNote') or '', 'SN_UPLOAD_FORM_SIN_JUZGAR')
          and j2.get('verified') is True and 'designerNote' not in j2
          and mc.es(' '.join(j2.get('designer') or []), 'SN_EDIT_AVISO_LECTOR_FMT'), (r1[:300], r2[:500]))

    roto = b'\xef\xcb\xe8' + texto().encode('utf-8')
    open(os.path.join(JAIL, 'UL10.pas'), 'wb').write(PAS.replace('{u}', 'UL10').encode('utf-8'))
    p = os.path.join(JAIL, 'UL10.fmx')
    r = srv.call('delphi_upload', {'path': p, 'offset': 0, 'chunkbase64': base64.b64encode(roto).decode()}, t=240)
    j = mc.como_json(r)
    nota = j.get('designerNote') or ''
    m = PARSER.search(nota)
    check('L10 upload entero sin sha256 con el BOM mal transcrito: designerNote con UPLOAD-013 y el parser',
          not mc.fallo(r) and mc.es(nota, 'SN_UPLOAD_FORM_SIN_JUZGAR') and m is not None
          and m.group(2) == '1' and m.group(1).strip() != '' and m.group(3).strip() != '', r[:700])

    p = form('UL8')
    r = srv.call('delphi_designer', {'path': p, 'command': 'lint'}, t=240)
    e = srv.call('delphi_edit', {'path': p, 'old': '    TabOrder = 0', 'new': '    TabOrder = 1'}, t=240)
    # (revisor de baterias, 18-oct-2026) el edit ESCRIBIO (un INTERNAL no
    # trae EDIT-127 y pasaba), y los ids por su constante
    check('L8 el control: un form sano con lineas guardadas por codigo: lint CLEAN y delphi_edit sin EDIT-127',
          mc.es(r, 'SN_DESIGNER_LINT_OK_FMT') and not mc.fallo(e) and not mc.es(e, 'SN_EDIT_AVISO_LECTOR_FMT')
          and b'TabOrder = 1' in open(p, 'rb').read(), (r[:300], e[-400:]))

    p = form('UL9', otro=TERCEROS)
    e = srv.call('delphi_edit', {'path': p, 'old': '    TabOrder = 0', 'new': '    TabOrder = 1'}, t=240)
    check('L9 una clase de terceros sustituida: lo que el lector se salta de ella no es un aviso del lector',
          not mc.fallo(e) and not mc.es(e, 'SN_EDIT_AVISO_LECTOR_FMT') and 'X1.Foo' not in e
          and b'TabOrder = 1' in open(p, 'rb').read(), e[-600:])
    # el control de L9: con la clase sustituida, el lector SI sigue avisando de lo que la edicion trae de
    # verdad (EDIT-127 de Edit1.FontColor), y de X1 no; sin el, "no es un aviso" pasaba tambien con un lector
    # que no corriera en un form con una clase que no esta (revisor de baterias de la 1.27)
    p = form('UL9b', otro=TERCEROS)
    e = srv.call('delphi_edit', {'path': p, 'old': '    TabOrder = 0', 'new': '    TabOrder = 0\r\n' + MALO}, t=240)
    check('L9b control: en ese form, lo que el lector no carga de verdad SI es su aviso (EDIT-127), y lo de X1 no',
          not mc.fallo(e) and mc.es(e, 'SN_EDIT_AVISO_LECTOR_FMT') and lo_lleva(e, LECTOR) and 'X1.Foo' not in e, e[-600:])

    # el ayudante que lanza ESTE servidor (copia_exe lo puso a su lado), a mano:
    # el idioma de un exe no se elige dentro del contenedor (V65 de la 1.24). Que
    # el servidor lee sus partes en cualquier idioma lo mide una unitaria
    p = form('UL11', dentro=MALO + '\r\n')
    # en aleman = su motivo NO es el de la base (el RTL sin recursos de idioma: 'EN' no tiene
    # rtlNNN.en); sin el rtlNNN.de del IDE junto a su rtlNNN.bpl no hay aleman que medir
    if mc.rtl_tiene_idioma('DE'):
        d = mc.juez_en_idioma(RENDER, p, 'DE')
        base = mc.juez_en_idioma(RENDER, p, 'EN')
        motivo = lambda t: mc.lo_que_dijo_el_lector(t, 'Edit1', 'FontColor')[0]
        check('L11 con el lector en aleman: dice lo que no cargo en aleman y partido, para que el lint le ponga su linea',
              motivo(d) != '' and motivo(base) != '' and motivo(d) != motivo(base), (motivo(base), d[:600]))
    else:
        mc.imprime('SKIP L11: el RTL del IDE no trae el aleman (rtlNNN.de junto a rtlNNN.bpl)')

    # L12 lo que el lector no carga de la PROPUESTA del juez (un insert en un form que ya no cargaba): su
    # DSGN-153 con la linea, como el preview del mismo texto. La leia por la jaula, que no lee el temporal
    # del servidor, y salia sin ella (B1 del paisaje de la 1.32.0; ROJO contra e109b1cd, medido)
    p = form('UL12', dentro=MALO + '\r\n')
    n = linea_de(p, 'FontColor = -65536')
    r = srv.call('delphi_designer', {'command': 'insert', 'path': p, 'classname': 'TButton', 'parent': 'FormC'},
                 t=240)
    check('L12 insert en un form que el lector no carga: su DSGN-153 (orderNote) con la linea (%d), como preview' % n,
          mc.es(r, 'SR_DESIGNER_NO_CARGA_FMT') and en_la_linea(n) in r and lo_lleva(r, LECTOR), r[-900:])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('el lector del IDE en todas las puertas 120 (DSGN-061)')
