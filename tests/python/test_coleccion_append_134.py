# -*- coding: utf-8 -*-
"""1.34 (C1, informe de campo de un agente, 10-dic-2026): delphi_designer set toma una coleccion ENTERA; para
anadir 2 iconos a un TImageList FMX con 25 el agente tenia que mandar ~4300 lineas de hex (o rodearlo con
delphi_edit anclando en el ultimo item). Ahora set con append=true toma solo los items NUEVOS: el servidor
compone la coleccion entera (los de antes tal como estan, detras los nuevos) y la pasa por el mismo set - el
convertidor y el escritor del IDE la dejan como la guarda el IDE -, y la respuesta no repite los de antes.

Los items de antes se comparan con el formato del IDE: cada fixture se pasa primero por set ENTERO, que la
deja como la escribe el IDE, y la foto se toma despues.

  A1 VCL, Panels de un TStatusBar: append de uno; los de antes byte a byte y la respuesta sin ellos (DSGN-248)
  A2 ...append de dos en una llamada
  A3 ...append a una coleccion vacia (la propiedad no estaba escrita)
  B1 FMX, TImageList: append en Source y en Destination en UNA escritura (items, "append": true), con un PNG;
     los de antes (su hex) intactos y fuera de la respuesta
  C1 value que no es una lista de items: DSGN-245; append con props, en Name o con items suelto: DSGN-247 /
     el de items; append en una propiedad que no es una coleccion: DSGN-249 (en Hint escribia la lista como su
     texto: lo vio esta bateria). Nada escrito
  C2 la coleccion de un componente heredado que no la escribe en el hijo: DSGN-246 (sustituiria las del ancestro)
  D1 los dos forms pasan el lint (el parser del IDE)

Uso:  python tests/python/test_coleccion_append_134.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import struct
import sys
import time
import zlib
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('coleccion_append_134')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None, con_render=True)


def escribe(nombre, texto):
    p = os.path.join(JAIL, nombre)
    open(p, 'w', encoding='ascii', newline='\r\n').write(texto)
    return p


def png_1x1(rgba):
    """Un PNG de 1x1, compuesto aqui: ningun fichero de fuera."""
    def trozo(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n' + trozo(b'IHDR', struct.pack('>IIBBBBB', 1, 1, 8, 6, 0, 0, 0)) +
            trozo(b'IDAT', zlib.compress(b'\x00' + bytes(rgba))) + trozo(b'IEND', b''))


def bloque(texto, prop, sangria):
    """Las lineas de la coleccion prop escrita con esa sangria: de 'prop = <' a su 'end>'."""
    lineas = texto.split('\r\n')
    ini = lineas.index(' ' * sangria + prop + ' = <')
    fin = lineas.index(' ' * (sangria + 2) + 'end>', ini)
    return lineas[ini:fin + 1]


def de_antes_intactos(antes, despues):
    """Los items de antes, byte a byte: todas sus lineas menos el 'end>' que cerraba la coleccion."""
    return (len(despues) > len(antes) and despues[:len(antes) - 1] == antes[:-1]
            and antes[-1].strip() == 'end>' and despues[len(antes) - 1].strip() == 'end')


BARRA_PAS = escribe('UBarra.pas',
                    'unit UBarra;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls;\n\n'
                    'type\n  TFormBarra = class(TForm)\n    StatusBar1: TStatusBar;\n    StatusBar2: TStatusBar;\n'
                    '  end;\n\nvar\n  FormBarra: TFormBarra;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n')
BARRA = escribe('UBarra.dfm',
                "object FormBarra: TFormBarra\n  Left = 0\n  Top = 0\n  Caption = 'FormBarra'\n  ClientHeight = 200\n"
                "  ClientWidth = 300\n  object StatusBar1: TStatusBar\n    Left = 0\n    Top = 162\n    Width = 300\n"
                "    Height = 19\n  end\n  object StatusBar2: TStatusBar\n    Left = 0\n    Top = 181\n    Width = 300\n"
                "    Height = 19\n  end\nend\n")
ICONOS_PAS = escribe('UIconos.pas',
                     'unit UIconos;\n\ninterface\n\nuses\n  System.SysUtils, System.Types, System.UITypes, System.Classes,\n'
                     '  FMX.Types, FMX.Controls, FMX.Forms, FMX.ImgList;\n\ntype\n  TFormIconos = class(TForm)\n'
                     '    ImageList1: TImageList;\n  end;\n\nvar\n  FormIconos: TFormIconos;\n\nimplementation\n\n'
                     '{$R *.fmx}\n\nend.\n')
ICONOS = escribe('UIconos.fmx',
                 "object FormIconos: TFormIconos\n  Left = 0\n  Top = 0\n  Caption = 'FormIconos'\n  ClientHeight = 480\n"
                 "  ClientWidth = 640\n  FormFactor.Width = 320\n  FormFactor.Height = 480\n"
                 "  FormFactor.Devices = [Desktop]\n  DesignerMasterStyle = 0\n  object ImageList1: TImageList\n"
                 "    Left = 40\n    Top = 40\n  end\nend\n")
ROJO = png_1x1((255, 0, 0, 255)).hex().upper()
VERDE = png_1x1((0, 255, 0, 255)).hex().upper()


def fuente(nombre, hexa):
    return ('< item MultiResBitmap = < item Width = 1 Height = 1 PNG = {%s} end > Name = \'%s\' end >'
            % (hexa, nombre))


def destino(nombre):
    return ('< item Layers = < item Name = \'%s\' SourceRect.Right = 1.000000000000000000 '
            'SourceRect.Bottom = 1.000000000000000000 end > end >' % nombre)


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='append-134', t=300)
try:
    for fw, rt in mc.espera_tablas(srv.call):
        assert mc.tabla_lista(rt), (fw, rt[:300])
    # ---- los fixtures, por el escritor del IDE: set ENTERO ----
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels',
                                     'value': "< item Text = 'Uno' Width = 80 end item Text = 'Dos' Width = 80 end >"})
    assert not mc.fallo(r), r[:400]
    r = srv.call('delphi_designer', {'command': 'set', 'path': ICONOS, 'items': [
        {'component': 'ImageList1', 'prop': 'Source', 'value': fuente('uno', ROJO)},
        {'component': 'ImageList1', 'prop': 'Destination', 'value': destino('uno')}]})
    assert not mc.fallo(r), r[:400]

    # ---- A: VCL, los Panels de un TStatusBar ----
    antes = bloque(mc.lee(BARRA), 'Panels', 4)
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels',
                                     'value': "< item Text = 'Tres' Width = 50 end >", 'append': True})
    despues = bloque(mc.lee(BARRA), 'Panels', 4)
    check('A1 append de un panel: los de antes byte a byte y el nuevo detras',
          not mc.fallo(r) and de_antes_intactos(antes, despues) and "Text = 'Tres'" in '\n'.join(despues[len(antes):]),
          (r[:400], antes, despues))
    check('A1 la respuesta dice lo anadido y no repite los de antes (DSGN-248)',
          mc.es(r, 'SN_DESIGNER_APPEND_FMT') and "'Tres'" in r and "'Uno'" not in r and "'Dos'" not in r, r[:600])
    antes = despues
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels',
                                     'value': "< item Text = 'Cuatro' end item Text = 'Cinco' end >", 'append': True})
    despues = bloque(mc.lee(BARRA), 'Panels', 4)
    nuevos = '\n'.join(despues[len(antes):])
    check('A2 append de dos en una llamada, en su orden', not mc.fallo(r) and de_antes_intactos(antes, despues)
          and 0 <= nuevos.find("'Cuatro'") < nuevos.find("'Cinco'"), (r[:300], despues))
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar2', 'prop': 'Panels',
                                     'value': "< item Text = 'Solo' end >", 'append': True})
    segunda = mc.lee(BARRA).split('object StatusBar2')[1]
    check('A3 append a una coleccion vacia (la propiedad no estaba escrita): la coleccion son los nuevos',
          not mc.fallo(r) and 'Panels = <' in segunda and "Text = 'Solo'" in segunda, (r[:300], segunda[:400]))

    # ---- B: FMX, un TImageList: Source y Destination en una escritura ----
    fu_antes, de_antes = bloque(mc.lee(ICONOS), 'Source', 4), bloque(mc.lee(ICONOS), 'Destination', 4)
    t0 = time.time()
    r = srv.call('delphi_designer', {'command': 'set', 'path': ICONOS, 'items': [
        {'component': 'ImageList1', 'prop': 'Source', 'value': fuente('dos', VERDE), 'append': True},
        {'component': 'ImageList1', 'prop': 'Destination', 'value': destino('dos'), 'append': True}]})
    ms = int((time.time() - t0) * 1000)
    fu, de = bloque(mc.lee(ICONOS), 'Source', 4), bloque(mc.lee(ICONOS), 'Destination', 4)
    check('B1 TImageList: Source y Destination con su nuevo item, los de antes intactos (%d ms)' % ms,
          not mc.fallo(r) and de_antes_intactos(fu_antes, fu) and de_antes_intactos(de_antes, de)
          and "Name = 'dos'" in '\n'.join(fu[len(fu_antes):]) and "Name = 'dos'" in '\n'.join(de[len(de_antes):]),
          (r[:400], fu[-12:], de[-8:]))
    # (los dos PNG empiezan igual: la firma y el IHDR de un 1x1; se busca un trozo que solo tiene el de antes)
    solo_rojo = next(ROJO[i:i + 24] for i in range(len(ROJO) - 24) if ROJO[i:i + 24] not in VERDE)
    # (con su ancla positiva: un fallo o un timeout tampoco lo repetian; B9 del revisor de baterias de la 1.34)
    solo_verde = next(VERDE[i:i + 24] for i in range(len(VERDE) - 24) if VERDE[i:i + 24] not in ROJO)
    check('B1 la respuesta trae lo anadido y no repite el hex de los de antes',
          not mc.fallo(r) and solo_verde in r and solo_rojo not in r, r[:300])

    # ---- C: lo que no es, sin escribir nada ----
    foto = (open(BARRA, 'rb').read(), open(ICONOS, 'rb').read())
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Panels',
                                     'value': "'Seis'", 'append': True})
    check('C1 value que no es una lista de items: DSGN-245', mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_APPEND_NO_ITEMS_FMT'),
          r[:300])
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'props': 'Height=20',
                                     'append': True})
    check('C1 append con props: DSGN-247', mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_APPEND_SOLO'), r[:300])
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Name',
                                     'value': 'Otra', 'append': True})
    check('C1 append en Name: DSGN-247', mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_APPEND_SOLO'), r[:300])
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'append': True, 'items': [
        {'component': 'StatusBar1', 'prop': 'Panels', 'value': "< item Text = 'Siete' end >"}]})
    check('C1 append suelto con items: el de items (cada entrada lleva el suyo)',
          mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_SET_ITEMS_Y_SUELTO'), r[:300])
    r = srv.call('delphi_designer', {'command': 'set', 'path': BARRA, 'component': 'StatusBar1', 'prop': 'Hint',
                                     'value': "< item Text = 'Ocho' end >", 'append': True})
    check('C1 append en una propiedad que no es una coleccion (Hint): DSGN-249; la lista se escribia como su texto',
          mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_APPEND_NO_COLECCION_FMT'), r[:300])
    check('C1 nada escrito', (open(BARRA, 'rb').read(), open(ICONOS, 'rb').read()) == foto, '')
    # C2: un componente heredado que no escribe su coleccion aqui: anadir sustituiria los del ancestro
    escribe('UHija.pas', 'unit UHija;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls, UBarra;\n\n'
                         'type\n  TFormHija = class(TFormBarra)\n  end;\n\nvar\n  FormHija: TFormHija;\n\nimplementation\n\n'
                         '{$R *.dfm}\n\nend.\n')
    HIJA = escribe('UHija.dfm', "inherited FormHija: TFormHija\n  Caption = 'FormHija'\n"
                                "  inherited StatusBar1: TStatusBar\n  end\nend\n")
    antes_hija = open(HIJA, 'rb').read()
    r = srv.call('delphi_designer', {'command': 'set', 'path': HIJA, 'component': 'StatusBar1', 'prop': 'Panels',
                                     'value': "< item Text = 'Nueve' end >", 'append': True})
    check('C2 la coleccion heredada sin escribir en el hijo: DSGN-246 y nada escrito (sustituiria los del ancestro)',
          mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_APPEND_HEREDADA_FMT') and open(HIJA, 'rb').read() == antes_hija,
          r[:400])

    # ---- D: el parser del IDE los lee ----
    for p in (BARRA, ICONOS):
        r = srv.call('delphi_designer', {'command': 'lint', 'path': p})
        check('D1 %s pasa el lint' % os.path.basename(p), mc.es(r, 'SN_DESIGNER_LINT_OK_FMT'), r[:400])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('set append: anadir items a una coleccion sin mandarla entera (C1 de la 1.34)')
