# -*- coding: utf-8 -*-
"""1.34 (O1, visto al medir C4 con David en el IDE): el IDE guarda los .dfm y .fmx SIN BOM y en ASCII puro (sus
cadenas en #N; medido en oct-2026 y otra vez el 14-dic, FMX y VCL, aun con un form que nacio con BOM), y
delphi_create los nacia con el BOM de los fuentes (la codificacion configurada en el IDE): al primer guardado
del IDE cambiaba su primera linea. Ahora un form en ASCII nace sin BOM, los bytes que deja el escritor del IDE.

  F1 un proyecto VCL: su .dfm sin BOM y en ASCII. ROJO contra la 1.33.0
  F2 un proyecto FMX: su .fmx igual
  F3 un frame FMX y un modulo de datos: igual
  F4 el create de un changeset de un .dfm en ASCII: igual (el gemelo de delphi_create)
  F5 control: un form con el nombre acentuado (no es ASCII) sigue naciendo como antes, y el parser del IDE lo lee
  F1/F2 tambien: CREATE-024 nombra la codificacion del form (decia "Sources in utf8-bom" con el form sin BOM)
  F6 control: un proyecto sin form no lleva esa nota

Uso:  python tests/python/test_form_sin_bom_134.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('form_sin_bom_134')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
BOM = b'\xef\xbb\xbf'


def como_el_ide(p):
    """Sin BOM y en ASCII: los bytes que deja el escritor del IDE."""
    if not os.path.exists(p):
        return False
    b = open(p, 'rb').read()
    return not b.startswith(BOM) and all(c < 128 for c in b)


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='form-sin-bom-134', t=180)
try:
    VCL = os.path.join(JAIL, 'Vcl')
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': 'AppVcl', 'dir': VCL})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    check('F1 el .dfm de un proyecto VCL nace sin BOM y en ASCII, como lo guarda el IDE (ROJO contra la 1.33.0)',
          como_el_ide(os.path.join(VCL, 'UMain.dfm')), open(os.path.join(VCL, 'UMain.dfm'), 'rb').read()[:8])
    # (en vivo tras desplegar O1, 14-dic) CREATE-024 decia "Sources in utf8-bom" con el form ya sin BOM: ahora
    # nombra la del form MEDIDA del disco, la etiqueta de delphi_read (D9 del cierre de la 1.34: decia "utf8")
    NOTA_FORM = mc.trozo_de_formato('SF_CREATE_FORM_ENC_FMT', 0, mc.catalogo()['SF_TEXT_ASCII_COMPATIBLES'])
    check('F1 ...y CREATE-024 lo dice: el form en ascii, como lo guarda el IDE', NOTA_FORM in r, r[:400])
    FMX = os.path.join(JAIL, 'Fmx')
    r = srv.call('delphi_create', {'kind': 'project-fmx', 'name': 'AppFmx', 'dir': FMX})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    check('F2 el .fmx de un proyecto FMX igual, y CREATE-024 lo dice', como_el_ide(os.path.join(FMX, 'UMain.fmx'))
          and NOTA_FORM in r, (open(os.path.join(FMX, 'UMain.fmx'), 'rb').read()[:8], r[:400]))
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'AppCon', 'dir': os.path.join(JAIL, 'Consola')})
    check('F6 control: un proyecto sin form (consola) no lleva la nota del form',
          mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT') and mc.trozos_de_formato('SF_CREATE_FORM_ENC_FMT')[0] not in r,
          r[:400])
    DPROJ = os.path.join(FMX, 'AppFmx.dproj')
    r = srv.call('delphi_create', {'kind': 'frame-fmx', 'name': 'UMarco', 'project': DPROJ})
    assert not mc.fallo(r), r
    r = srv.call('delphi_create', {'kind': 'datamodule', 'name': 'UDatos', 'project': DPROJ})
    assert not mc.fallo(r), r
    disenos = [os.path.join(FMX, n) for n in os.listdir(FMX) if n.startswith(('UMarco.', 'UDatos.'))
               and n.endswith(('.dfm', '.fmx'))]
    check('F3 un frame FMX y un modulo de datos igual', len(disenos) == 2 and all(como_el_ide(p) for p in disenos),
          [(os.path.basename(p), open(p, 'rb').read()[:8]) for p in disenos])

    # F4: el gemelo, el create de un changeset
    NUEVO = os.path.join(JAIL, 'Suelto.dfm')
    r = srv.call('delphi_changeset', {'command': 'begin'})
    cid = r.split('CHANGESET ')[1].split(' ')[0] if 'CHANGESET ' in r else ''
    assert cid, r
    srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'create', 'path': NUEVO,
                                  'content': "object Suelto: TSuelto\r\n  Caption = 'Suelto'\r\nend\r\n"})
    srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    r = srv.call('delphi_changeset', {'command': 'commit', 'id': cid})
    check('F4 el create de un changeset de un .dfm en ASCII: sin BOM', mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT')
          and como_el_ide(NUEVO), (r[:300], open(NUEVO, 'rb').read()[:8] if os.path.exists(NUEVO) else None))

    # F5: control, un nombre acentuado no cabe en ASCII: el camino de antes
    r = srv.call('delphi_create', {'kind': 'form-vcl', 'name': 'UConfig', 'formname': 'Configuración',
                                   'project': os.path.join(VCL, 'AppVcl.dproj')})
    dfm = os.path.join(VCL, 'UConfig.dfm')
    b = open(dfm, 'rb').read() if os.path.exists(dfm) else b''
    # (delphi_create pregunta al parser del IDE antes de escribir un form y lo niega si no lo lee:
    # SR_DSGN_PARSER_NO_ESCRIBE_FMT; creado sin fallo = el IDE lo lee)
    # (B3 del revisor de baterias de la 1.34: miraba solo que no fuera ASCII, y lo salvaba la letra) un NOMBRE
    # con acento solo lo lee el parser del IDE en UTF-8 con BOM - en la ANSI no hay letra alta en un nombre -,
    # sea cual sea la preferencia del IDE: EncDeFormNuevo pregunta al parser y cae ahi
    check('F5 control: un form con el nombre acentuado nace en UTF-8 con BOM (no es ASCII) y el IDE lo lee',
          not mc.fallo(r) and not mc.es(r, 'SR_DSGN_PARSER_NO_ESCRIBE_FMT') and b.startswith(BOM)
          and not all(c < 128 for c in b) and 'Configuración' in b[3:].decode('utf-8', 'replace'), (r[:300], b[:40]))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('un form nace sin BOM, como lo guarda el IDE (O1 de la 1.34)')
