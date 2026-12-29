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
     E11/E12 (revisores) un item ya roto: un valor bueno en otro entra; un segundo malo igual se niega
     I1-I7 (revisores) una propiedad con punto (Columns[0].Title.Caption), un item de un item, una coleccion
        dentro de un item (DSGN-252), un evento (su juez: un metodo que no hay se niega), un literal en un
        Variant, la clave de un item en la RAIZ (su linea no se quitaba como "no guardada")
  M  FILE-051 decia "copiado sin su .fmx" con el .fmx ya en el destino
     M1 copiado el .dfm y luego el .pas: sin FILE-051
     M2 el .pas solo a otra carpeta: FILE-051 (el control)
     M3 en el destino un .dfm DISTINTO: FILE-051
     M4 al MOVER, con el mismo .dfm en el destino: FILE-051 (el del origen se queda huerfano)
  Rondas de Haiku del 15-dic: lo que el servidor hace por su cuenta, dicho
     I5c el nil de un evento de un item: removed, y sin una linea que no hay (decia line 0)
     N1 renombrar un componente cuyo Caption era su nombre: le sigue, como el SetName del IDE, y la
        respuesta lo dice con su linea (textFollowed; lo cambiaba sin decirlo)
     N2 con un Caption que no es su nombre: ni lo toca ni lo dice (el control)
  O  informe de campo del 15-dic: set props=Align=None;Position.X=296 de un TLayout alineado a la izquierda daba
     la X notStored. Lo puesto iba al juez en el orden de las LINEAS (una nueva va detras de la cabecera, delante
     del Align) y la X llegaba con el control aun alineado; medido en el ayudante: en el orden pedido se escribe
     O1 Align=None;Position.X=296: la X escrita. ROJO contra la 1.34 sin el arreglo
     O2 Position.X=296;Align=None (el orden del Inspector al reves): notStored, como lo deja la clase
     O3 el form pasa el parser del IDE; O4 VCL, Align=alNone;Left=96: Left = 96 (el control: verde tambien antes)

Uso:  python tests/python/test_campo_134.py [ruta-a-DelphiLspMcp.exe]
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


def par(unidad, clase, usos, campos, dfm, metodos=''):
    """Un form (o un data/web module) con su unidad: la clase, sus campos y sus metodos publicados."""
    decl = ''.join('    procedure %s(Sender: TObject);\n' % m for m in metodos.split()) if metodos else ''
    cuerpo = ''.join('procedure %s.%s(Sender: TObject);\nbegin\nend;\n\n' % (clase, m) for m in metodos.split())
    escribe(unidad + '.pas', 'unit %s;\n\ninterface\n\nuses\n  %s;\n\ntype\n  %s\n%s%s  end;\n\nimplementation\n\n'
            '{$R *.dfm}\n\n%send.\n' % (unidad, usos, clase + ' = class(' + dfm[1] + ')', campos, decl, cuerpo))
    return escribe(unidad + '.dfm', dfm[0])


GRID = par('UGrid', 'TFormGrid', 'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.Grids, Vcl.DBGrids',
           '    Grid: TDBGrid;\n',
           ("object FormGrid: TFormGrid\n  Left = 0\n  Top = 0\n  Caption = 'FormGrid'\n  ClientHeight = 200\n"
            "  ClientWidth = 300\n  object Grid: TDBGrid\n    Left = 0\n    Top = 0\n    Width = 300\n    Height = 200\n"
            "    TabOrder = 0\n    Columns = <\n      item\n        Expanded = False\n        FieldName = 'A'\n"
            "        Title.Caption = 'Uno'\n        Visible = True\n      end>\n  end\nend\n", 'TForm'))
CATS = par('UCats', 'TFormCats', 'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.CategoryButtons',
           '    Cats: TCategoryButtons;\n',
           ("object FormCats: TFormCats\n  Left = 0\n  Top = 0\n  Caption = 'FormCats'\n  ClientHeight = 200\n"
            "  ClientWidth = 300\n  object Cats: TCategoryButtons\n    Left = 0\n    Top = 0\n    Width = 200\n"
            "    Height = 150\n    Categories = <\n      item\n        Caption = 'Cat'\n        Color = 16771818\n"
            "        Collapsed = False\n        Items = <\n          item\n            Caption = 'A'\n          end>\n"
            "      end>\n    TabOrder = 0\n  end\nend\n", 'TForm'))
GRUPO = par('UGrupo', 'TFormGrupo', 'System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ButtonGroup',
            '    Grupo: TButtonGroup;\n',
            ("object FormGrupo: TFormGrupo\n  Left = 0\n  Top = 0\n  Caption = 'FormGrupo'\n  ClientHeight = 200\n"
             "  ClientWidth = 300\n  object Grupo: TButtonGroup\n    Left = 0\n    Top = 0\n    Width = 200\n"
             "    Height = 150\n    Items = <\n      item\n        Caption = 'A'\n        OnClick = UnoClick\n      end>\n"
             "    TabOrder = 0\n  end\nend\n", 'TForm'), 'UnoClick DosClick')
DATOS = par('UDatos', 'TFormDatos', 'System.Classes, Vcl.Controls, Vcl.Forms, Data.DB, Datasnap.DBClient',
            '    CDS: TClientDataSet;\n',
            ("object FormDatos: TFormDatos\n  Left = 0\n  Top = 0\n  Caption = 'FormDatos'\n  ClientHeight = 200\n"
             "  ClientWidth = 300\n  object CDS: TClientDataSet\n    Aggregates = <>\n    Params = <\n      item\n"
             "        DataType = ftInteger\n        Name = 'P'\n        ParamType = ptInput\n        Value = 5\n"
             "      end>\n    Left = 40\n    Top = 40\n  end\nend\n", 'TForm'))
WEB = par('UWeb', 'TWebModule1', 'System.SysUtils, System.Classes, Web.HTTPApp', '',
          ("object WebModule1: TWebModule1\n  Actions = <\n    item\n      Name = 'A0'\n      PathInfo = '/b'\n"
           "    end\n    item\n      Name = 'A1'\n      PathInfo = '/a'\n    end>\n  Height = 230\n  Width = 415\nend\n",
           'TWebModule'))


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
    # ('TStatusPanel.Width', lo que dijo el lector: 'Width' sale tambien en el eco de la clave)
    check('E8 un valor que su clase no lee: lo niega el cargador del IDE (DSGN-253), nada escrito',
          mc.abre(r, 'SR_DESIGNER_SET_ITEM_NO_CARGA_FMT') and 'TStatusPanel.Width' in r and mc.lee(BARRA) == foto,
          r[:400])
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1',
             'props': 'Panels[0].Width=90;Panels[1].Width=95'})
    despues = items_de_panels(mc.lee(BARRA))
    check('E9 dos de una vez con props', not mc.fallo(r) and 'Width = 90' in despues[0] and 'Width = 95' in despues[1],
          (r[:400], despues))
    r = dsg({'command': 'lint', 'path': BARRA})
    check('E10 el form pasa el parser del IDE (lint sin DSGN-123)', not mc.fallo(r) and not mc.es(r, 'SN_DSGN_PARSER_FMT'),
          r[:400])
    # E11/E12 (B1 de los revisores): un item ya roto a mano (Width = abc en el primero): un set
    # bueno en el otro entra, y un segundo valor malo de la misma clase es NUEVO (se cuentan)
    # (leido ANTES de abrir para escribir: open(...,'wb') vacia el fichero antes de evaluar su argumento)
    roto = mc.lee(BARRA).replace('Width = 90', 'Width = abc')
    open(BARRA, 'wb').write(roto.encode('ascii'))
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[1].Width', 'value': '130'})
    check('E11 con un item ya roto, un valor bueno en otro entra',
          not mc.fallo(r) and 'Width = 130' in items_de_panels(mc.lee(BARRA))[1], r[:400])
    foto = mc.lee(BARRA)
    # (el MISMO valor malo que el del otro item: un salto identico, que como conjunto ya estaba)
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels[1].Width', 'value': 'abc'})
    check('E12 ...y un segundo valor malo de la misma clase se niega (DSGN-253): se cuentan, no basta con que ya saltara',
          mc.abre(r, 'SR_DESIGNER_SET_ITEM_NO_CARGA_FMT') and mc.lee(BARRA) == foto, r[:400])
    sano = mc.lee(BARRA).replace('Width = abc', 'Width = 90')
    open(BARRA, 'wb').write(sano.encode('ascii'))

    # ---- C5: una propiedad con punto, colecciones anidadas, un evento, un Variant, la raiz ----
    r = dsg({'command': 'set', 'path': GRID, 'component': 'Grid', 'prop': 'Columns[0].Title.Caption', 'value': 'Dos'})
    check('I1 una propiedad con punto dentro de un item (Columns[0].Title.Caption)',
          not mc.fallo(r) and "Title.Caption = 'Dos'" in mc.lee(GRID) and "'Uno'" not in mc.lee(GRID), r[:400])
    r = dsg({'command': 'set', 'path': CATS, 'component': 'Cats', 'prop': 'Categories[0].Items[0].Caption',
             'value': 'B'})
    check('I2 un item de una coleccion de un item (Categories[0].Items[0].Caption)',
          not mc.fallo(r) and "Caption = 'B'" in mc.lee(CATS) and "Caption = 'A'" not in mc.lee(CATS), r[:400])
    foto = mc.lee(CATS)
    r = dsg({'command': 'set', 'path': CATS, 'component': 'Cats', 'prop': 'Categories[0].Items', 'value': 'x'})
    check('I3 una coleccion dentro de un item: DSGN-252 (decia DSGN-251, "no tiene linea")',
          mc.abre(r, 'SR_DESIGNER_SET_ITEM_BLOQUE_FMT') and mc.lee(CATS) == foto, r[:400])
    foto = mc.lee(GRUPO)
    r = dsg({'command': 'set', 'path': GRUPO, 'component': 'Grupo', 'prop': 'Items[0].OnClick', 'value': 'NoExiste'})
    check('I4 un evento de un item con un metodo que no hay: lo niega el juez del set de un evento, nada escrito',
          mc.abre(r, 'SR_DESIGNER_SET_EVENTO_FMT') and mc.lee(GRUPO) == foto, r[:400])
    r = dsg({'command': 'set', 'path': GRUPO, 'component': 'Grupo', 'prop': 'Items[0].OnClick', 'value': 'DosClick'})
    check('I5 ...y con uno publicado de la clase, entra', not mc.fallo(r) and 'OnClick = DosClick' in mc.lee(GRUPO),
          r[:400])
    r = dsg({'command': 'set', 'path': GRUPO, 'component': 'Grupo', 'prop': 'Items[0].OnClick', 'value': 'nil'})
    check('I5b ...y nil quita el enlace, como en un componente (DSGN-088 lo promete; se negaba: nil is not declared)',
          not mc.fallo(r) and 'OnClick' not in mc.lee(GRUPO) and "Caption = 'A'" in mc.lee(GRUPO), r[:400])
    check('I5c ...y su respuesta no da una linea que no hay (decia line 0: Haiku, 15-dic)',
          mc.como_json(r).get('removed') is True and 'line' not in mc.como_json(r), r[:400])
    # un literal con una ruta que el agente ve virtual (srvc:\...): la excepcion declarada de
    # [Contenido] la pasa a la ruta real, y el escritor del IDE no puede (con un acento a secas el
    # escritor del IDE tapaba el crudo: esta pasaba contra la 1.34 sin el arreglo)
    ruta = os.path.join(JAIL, 'datos.db')
    r = dsg({'command': 'set', 'path': DATOS, 'component': 'CDS', 'prop': 'Params[0].Value',
             'value': "'%s'" % mc.virtual(ruta)})
    check('I6 un literal en un item cuyo valor no era una cadena (un Variant): escrito como el IDE, con la ruta real',
          # (una cadena de mas de 64 va en trozos como la escribe el IDE: se mira su principio)
          not mc.fallo(r) and ("'" + ruta[:20]) in mc.lee(DATOS) and mc.virtual(ruta)[:10] not in mc.lee(DATOS),
          (r[:400], mc.lee(DATOS)[-300:]))
    r = dsg({'command': 'set', 'path': WEB, 'component': 'WebModule1', 'prop': 'Actions[1].PathInfo', 'value': "'/b'"})
    # (no se reproduce aqui contra la 1.34 sin el arreglo: el juez de la raiz no llegaba a
    # comparar. Su rojo llego en la 1.38: contra c21d17a7, que trajo el tamano de un form por la
    # raiz, la linea desaparecia)
    check('I7 la clave de un item en la RAIZ, con el mismo valor que otro item: su '
          'linea se queda',
          not mc.fallo(r) and mc.lee(WEB).count("PathInfo = '/b'") == 2, r[:400])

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

    # ---- N (Haiku, 15-dic): el texto que sigue al nombre, dicho ----
    r = dsg({'command': 'insert', 'path': BARRA, 'classname': 'TButton', 'component': 'Boton1'})
    assert not mc.fallo(r), r[:400]
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'Boton1', 'prop': 'Name', 'value': 'Botón1'})
    seguido = mc.como_json(r).get('textFollowed') or ''
    num = seguido.rsplit(':', 1)[-1].rstrip(')')
    lineas = mc.lee(BARRA).split('\r\n')
    check('N1 renombrar un componente cuyo Caption era su nombre: le sigue (el SetName del IDE) y la respuesta '
          'lo dice con su linea (textFollowed; lo cambiaba sin decirlo)',
          not mc.fallo(r) and seguido.startswith('Caption (UBarra.dfm:') and num.isdigit()
          and lineas[int(num) - 1].strip() == "Caption = 'Bot'#243'n1'", (r[:600], seguido))
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'Botón1', 'prop': 'Caption', 'value': "'Otro texto'"})
    assert not mc.fallo(r), r[:400]
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'Botón1', 'prop': 'Name', 'value': 'Boton2'})
    check('N2 ...y con un Caption que no es su nombre, ni lo toca ni lo dice (el control)',
          not mc.fallo(r) and 'textFollowed' not in mc.como_json(r) and "Caption = 'Otro texto'" in mc.lee(BARRA),
          r[:600])

    # ---- O (informe de campo del 15-dic): lo puesto, al juez en el orden pedido ----
    def bloque(texto, nombre):
        """Las lineas del bloque de un componente, sin las de sus hijos (no tienen)."""
        lineas = texto.split('\r\n')
        ini = next(i for i, l in enumerate(lineas) if l.strip().startswith('object %s:' % nombre))
        fin = next(i for i in range(ini + 1, len(lineas)) if lineas[i].strip() == 'end')
        return [l.strip() for l in lineas[ini + 1:fin]]

    def puesta(r, prop):
        return next((p for p in mc.como_json(r).get('props', []) if p.get('prop') == prop), {})

    escribe('UFicha.pas', 'unit UFicha;\n\ninterface\n\nuses\n  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, '
            'FMX.Layouts;\n\ntype\n  TFormFicha = class(TForm)\n    Cuerpo: TLayout;\n    CmpTel: TLayout;\n'
            '    CmpFax: TLayout;\n  end;\n\nvar\n  FormFicha: TFormFicha;\n\nimplementation\n\n{$R *.fmx}\n\nend.\n')
    LADO = ('      Align = Left\n      Size.Width = 280.000000000000000000\n      Size.Height = 480.000000000000000000\n'
            '      Size.PlatformDefault = False\n')
    FICHA = escribe('UFicha.fmx',
                    "object FormFicha: TFormFicha\n  Left = 0\n  Top = 0\n  Caption = 'FormFicha'\n  ClientHeight = 480\n"
                    "  ClientWidth = 640\n  FormFactor.Width = 320\n  FormFactor.Height = 480\n"
                    "  FormFactor.Devices = [Desktop]\n  DesignerMasterStyle = 0\n  object Cuerpo: TLayout\n"
                    "    Align = Client\n    Size.Width = 640.000000000000000000\n"
                    "    Size.Height = 480.000000000000000000\n    Size.PlatformDefault = False\n    TabOrder = 0\n"
                    "    object CmpTel: TLayout\n" + LADO + "      TabOrder = 0\n    end\n"
                    "    object CmpFax: TLayout\n" + LADO + "      TabOrder = 1\n    end\n  end\nend\n")
    r = dsg({'command': 'set', 'path': FICHA, 'component': 'CmpTel', 'props': 'Align=None;Position.X=296'})
    check('O1 Align=None;Position.X=296 en una llamada: la X se escribe (el juez la recibia ANTES que el Align, con '
          'el control aun alineado, y salia notStored; informe de campo del 15-dic)',
          not mc.fallo(r) and 'notStored' not in puesta(r, 'Position.X')
          and 'Position.X = 296.000000000000000000' in bloque(mc.lee(FICHA), 'CmpTel')
          and not any(l.startswith('Align =') for l in bloque(mc.lee(FICHA), 'CmpTel')), r[:700])
    r = dsg({'command': 'set', 'path': FICHA, 'component': 'CmpFax', 'props': 'Position.X=296;Align=None'})
    check('O2 ...y en el otro orden, el del Inspector: la X con el control alineado vuelve a su sitio, y la '
          'respuesta lo dice (notStored); el orden es el pedido, no el de las lineas del fichero',
          not mc.fallo(r) and 'notStored' in puesta(r, 'Position.X')
          and not any(l.startswith('Position.X =') for l in bloque(mc.lee(FICHA), 'CmpFax')), r[:700])
    r = dsg({'command': 'lint', 'path': FICHA})
    check('O3 ...y el form pasa el parser del IDE (lint sin DSGN-123)',
          not mc.fallo(r) and not mc.es(r, 'SN_DSGN_PARSER_FMT'), r[:400])
    # VCL, por el mismo camino (Left va en el fichero DELANTE de Align): el control. Verde tambien contra el build
    # de antes, medido: en VCL el orden no cambiaba lo escrito
    r = dsg({'command': 'insert', 'path': BARRA, 'classname': 'TPanel', 'component': 'PanelIzq',
             'props': 'Align=alLeft'})
    assert not mc.fallo(r), r[:400]
    r = dsg({'command': 'set', 'path': BARRA, 'component': 'PanelIzq', 'props': 'Align=alNone;Left=96'})
    check('O4 VCL: Align=alNone;Left=96 en una llamada deja Left = 96 (el control: el mismo camino en VCL)',
          not mc.fallo(r) and 'Left = 96' in bloque(mc.lee(BARRA), 'PanelIzq'),
          (r[:700], bloque(mc.lee(BARRA), 'PanelIzq')))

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
    # M4: al MOVER, el .dfm del origen se queda huerfano aunque en el destino haya uno igual: se avisa
    sub4 = os.path.join(JAIL, 'copia4')
    srv.call('delphi_move', {'path': BARRA, 'dest': os.path.join(sub4, 'UBarra.dfm'), 'copy': True})
    r = srv.call('delphi_move', {'path': BARRA_PAS, 'dest': os.path.join(sub4, 'UBarra.pas')})
    check('M4 al mover, con el mismo .dfm en el destino, el del origen se queda: FILE-051',
          not mc.fallo(r) and mc.es(r, 'SN_FILE_PAR_PARTIDO_FMT'), r[:500])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('informes de campo de la 1.34 (C5, C6, FILE-051)')
