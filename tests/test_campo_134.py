# -*- coding: utf-8 -*-
"""1.34, informes de campo del 15-dic-2026 (un agente con un proyecto FMX grande):

  C5 delphi_designer set de UNA propiedad de un item de una coleccion por su clave (Columns[5].Header.Text, la
     que el servidor ya escribe en loadWritten): DSGN-105 la negaba, y el agente cambiaba siete rotulos con
     delphi_edit o mandando la coleccion entera (11 columnas) para una tilde.
     E1 Panels[1].Width: escrita en SU item, el otro intacto; previous = el de antes
     E2 Panels[0].Text sin comillas y con acento: una cadena sigue siendo cadena, escrita como el IDE (#N)
     E3 la clave sin mayusculas (panels[0].text) es la misma
     E4 un item que no hay (Panels[5]) y E5 una propiedad que el item no escribe: DSGN-251, nada escrito
     E6 una clave mal formada (Panels[x].Width): DSGN-105
     E7 un bloque como valor: DSGN-252
     E8 un valor que su clase no lee (Width = abc): lo niega el CARGADOR del IDE, nada escrito
     E9 dos de una vez con props
     E10 el form pasa el lint (el parser del IDE)
  C6 check-binding daba clean=true y DSGN-034 ("a published field per object") con un componente sin campo
     cuya clase tenia otro campo (TReader lo crea: carga, pero el codigo no lo nombra, E2003)
     K1 Label2 (otro TLabel con campo) en componentsLoadedWithoutField; Memo1 (ningun TMemo) sigue en
        componentsWithoutField y clean=false
     K2 sin Memo1: clean=true, la nota DSGN-250 (no DSGN-034) y Label2 en su lista
     K3 con el campo de Label2: DSGN-034 y la lista vacia
  M  FILE-051 decia "copiado sin su .fmx" con el .fmx ya en el destino
     M1 copiado el .dfm y luego el .pas: sin FILE-051
     M2 el .pas solo a otra carpeta: FILE-051 (el control)
     M3 en el destino un .dfm DISTINTO: FILE-051

Uso:  python tests/test_campo_134.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('campo_134')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None, con_render=True)


def escribe(nombre, texto):
    p = os.path.join(JAIL, nombre)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w', encoding='ascii', newline='\r\n').write(texto)
    return p


BARRA_PAS = escribe('UBarra.pas',
                    'unit UBarra;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls;\n\n'
                    'type\n  TFormBarra = class(TForm)\n    StatusBar1: TStatusBar;\n  end;\n\nvar\n'
                    '  FormBarra: TFormBarra;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n')
BARRA = escribe('UBarra.dfm',
                "object FormBarra: TFormBarra\n  Left = 0\n  Top = 0\n  Caption = 'FormBarra'\n  ClientHeight = 200\n"
                "  ClientWidth = 300\n  object StatusBar1: TStatusBar\n    Left = 0\n    Top = 181\n    Width = 300\n"
                "    Height = 19\n  end\nend\n")
VISTA_PAS_TXT = ('unit UVista;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;\n\n'
                 'type\n  TFormVista = class(TForm)\n    Label1: TLabel;\n%s  end;\n\nvar\n  FormVista: TFormVista;\n\n'
                 'implementation\n\n{$R *.dfm}\n\nend.\n')
VISTA_PAS = escribe('UVista.pas', VISTA_PAS_TXT % '')
MEMO = "  object Memo1: TMemo\n    Left = 8\n    Top = 60\n    Width = 100\n    Height = 40\n  end\n"
VISTA_TXT = ("object FormVista: TFormVista\n  Left = 0\n  Top = 0\n  Caption = 'FormVista'\n  ClientHeight = 200\n"
             "  ClientWidth = 300\n  object Label1: TLabel\n    Left = 8\n    Top = 8\n    Width = 40\n    Height = 15\n"
             "    Caption = 'Uno'\n  end\n  object Label2: TLabel\n    Left = 8\n    Top = 30\n    Width = 40\n"
             "    Height = 15\n    Caption = 'Dos'\n  end\n%send\n")
VISTA = escribe('UVista.dfm', VISTA_TXT % MEMO)


def items_de_panels(texto):
    """Las lineas de cada item de Panels, por orden."""
    lineas = texto.split('\r\n')
    ini = next(i for i, l in enumerate(lineas) if l.strip() == 'Panels = <')
    items, actual = [], None
    for l in lineas[ini + 1:]:
        s = l.strip()
        if s == 'item':
            actual = []
        elif s in ('end', 'end>'):
            items.append(actual)
            if s == 'end>':
                break
        elif actual is not None:
            actual.append(s)
    return items


def dsg(args):
    return srv.call('delphi_designer', args)


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='campo-134', t=300)
try:
    for fw, rt in mc.espera_tablas(srv.call):
        assert mc.tabla_lista(rt), (fw, rt[:300])
    # el fixture, por el escritor del IDE: la coleccion entera
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels',
             'value': "< item Text = 'Uno' Width = 80 end item Text = 'Dos' Width = 80 end >"})
    assert not mc.fallo(r), r[:400]

    # ---- C5 ----
    antes = items_de_panels(mc.lee(BARRA))
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[1].Width', 'value': '120'})
    despues = items_de_panels(mc.lee(BARRA))
    j = mc.como_json(r)
    check('E1 Panels[1].Width: escrita en su item, el otro intacto, previous el de antes',
          not mc.fallo(r) and despues[0] == antes[0] and 'Width = 120' in despues[1] and 'Width = 80' not in despues[1]
          and j.get('previous') == '80', (r[:400], antes, despues))
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[0].Text',
             'value': 'Teléfono'})
    despues = items_de_panels(mc.lee(BARRA))
    check('E2 Panels[0].Text sin comillas y con acento: una cadena, escrita como el IDE (#233)',
          not mc.fallo(r) and "Text = 'Tel'#233'fono'" in despues[0] and mc.como_json(r).get('quoted') is True,
          (r[:400], despues))
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'panels[0].text', 'value': "'Uno'"})
    check('E3 la clave sin mayusculas es la misma', not mc.fallo(r) and "Text = 'Uno'" in items_de_panels(mc.lee(BARRA))[0],
          r[:400])
    foto = mc.lee(BARRA)
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[5].Width', 'value': '10'})
    check('E4 un item que no hay: DSGN-251, nada escrito',
          mc.rechazado(r) and mc.abre(r, 'SR_DESIGNER_SET_ITEM_NO_ESCRITA_FMT') and mc.lee(BARRA) == foto, r[:300])
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[0].Alignment',
             'value': 'taCenter'})
    check('E5 una propiedad que el item no escribe: DSGN-251, nada escrito',
          mc.rechazado(r) and mc.abre(r, 'SR_DESIGNER_SET_ITEM_NO_ESCRITA_FMT') and mc.lee(BARRA) == foto, r[:300])
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[x].Width', 'value': '10'})
    check('E6 una clave mal formada: DSGN-105', mc.abre(r, 'SR_DESIGNER_SET_PROP_FMT') and mc.lee(BARRA) == foto, r[:300])
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[1].Width',
             'value': "('a' 'b')"})
    check('E7 un bloque como valor: DSGN-252', mc.abre(r, 'SR_DESIGNER_SET_ITEM_BLOQUE_FMT') and mc.lee(BARRA) == foto,
          r[:300])
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[1].Width', 'value': 'abc'})
    # (el lector del IDE SALTA lo que no lee, como su Ignore, y el form carga: lo nuevo que
    # salta lo niega DSGN-253; se escribia, medido en la primera pasada de esta bateria)
    check('E8 un valor que su clase no lee: lo niega el cargador del IDE (DSGN-253), nada escrito',
          mc.abre(r, 'SR_DESIGNER_SET_ITEM_NO_CARGA_FMT') and 'Width' in r and mc.lee(BARRA) == foto, r[:400])
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1',
             'props': 'Panels[0].Width=90;Panels[1].Width=95'})
    despues = items_de_panels(mc.lee(BARRA))
    check('E9 dos de una vez con props', not mc.fallo(r) and 'Width = 90' in despues[0] and 'Width = 95' in despues[1],
          (r[:400], despues))
    r = dsg({'command': 'lint', 'path': BARRA})
    check('E10 el form pasa el parser del IDE (lint sin DSGN-123)', not mc.fallo(r) and not mc.es(r, 'SN_DSGN_PARSER_FMT'),
          r[:400])

    # ---- C6 ----
    r = dsg({'command': 'check-binding', 'path': VISTA})
    j = mc.como_json(r)
    cargan = ' '.join(j.get('componentsLoadedWithoutField', []))
    faltan = ' '.join(j.get('componentsWithoutField', []))
    check('K1 Label2 (otro TLabel con campo) carga sin campo y se lista aparte; Memo1 sigue sin campo, clean=false',
          'Label2' in cargan and 'Memo1' not in cargan and 'Memo1' in faltan and 'Label2' not in faltan
          and j.get('clean') is False, r[:700])
    open(VISTA, 'w', encoding='ascii', newline='\r\n').write(VISTA_TXT % '')
    r = dsg({'command': 'check-binding', 'path': VISTA})
    j = mc.como_json(r)
    check('K2 sin Memo1: clean=true, nota DSGN-250 (no "a published field per object") y Label2 en su lista',
          j.get('clean') is True and j.get('note', '').startswith('[DSGN-250]')
          and 'Label2' in ' '.join(j.get('componentsLoadedWithoutField', [])), r[:700])
    open(VISTA_PAS, 'w', encoding='ascii', newline='\r\n').write(VISTA_PAS_TXT % '    Label2: TLabel;\n')
    r = dsg({'command': 'check-binding', 'path': VISTA})
    j = mc.como_json(r)
    check('K3 con su campo: DSGN-034 y la lista vacia',
          j.get('clean') is True and j.get('note', '').startswith('[DSGN-034]')
          and j.get('componentsLoadedWithoutField') == [], r[:700])

    # ---- M: FILE-051 ----
    sub = os.path.join(JAIL, 'copia1')
    srv.call('delphi_move', {'path': BARRA, 'dest': os.path.join(sub, 'UBarra.dfm'), 'copy': True})
    r = srv.call('delphi_move', {'path': BARRA_PAS, 'dest': os.path.join(sub, 'UBarra.pas'), 'copy': True})
    check('M1 el .dfm ya copiado y luego el .pas: sin FILE-051',
          not mc.fallo(r) and not mc.es(r, 'SN_FILE_PAR_PARTIDO_FMT'), r[:500])
    r = srv.call('delphi_move', {'path': BARRA_PAS, 'dest': os.path.join(JAIL, 'copia2', 'UBarra.pas'), 'copy': True})
    check('M2 el .pas solo: FILE-051 (el control)', not mc.fallo(r) and mc.es(r, 'SN_FILE_PAR_PARTIDO_FMT'), r[:500])
    escribe(os.path.join('copia3', 'UBarra.dfm'), "object FormBarra: TFormBarra\n  Caption = 'Otro'\nend\n")
    r = srv.call('delphi_move', {'path': BARRA_PAS, 'dest': os.path.join(JAIL, 'copia3', 'UBarra.pas'), 'copy': True})
    check('M3 en el destino un .dfm DISTINTO: FILE-051', not mc.fallo(r) and mc.es(r, 'SN_FILE_PAR_PARTIDO_FMT'),
          r[:500])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('informes de campo de la 1.34 (C5, C6, FILE-051)')
