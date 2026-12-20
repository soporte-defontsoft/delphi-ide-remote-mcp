# -*- coding: utf-8 -*-
"""F24 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: delphi_designer set ClassName
decidia "ya lo era" por el NOMBRE CORTO. Con dos TColumn instaladas (la de FMX.Grid y la de TeeGrid,
Tee.Grid.Columns), set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn contestaba
"[DSGN-259] Column1 is already a TColumn: nothing to change". Ahora se compara la identidad de las dos por la tabla.

Necesita TeeGrid instalado (el "hecho X" de DSGN-056): sin el, la bateria lo dice y no mide.

  H1 set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: NO "ya lo era" (DSGN-259) y nada escrito
     (ROJO contra la 1.35.0)
  H2 (guarda) la misma, con su unidad delante (FMX.Grid.TColumn): sigue siendo "ya lo era", nada escrito
  H3 (guarda) sin unidad (TColumn): "ya lo era"

Uso:  python tests/test_clase_homonima_136.py [exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('clase_homonima_136')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None, con_conversor=True)
FMX = os.path.join(JAIL, 'Unit1.fmx')
PAS = os.path.join(JAIL, 'Unit1.pas')
with open(FMX, 'w', newline='') as f:
    f.write('object Form1: TForm1\r\n  Left = 0\r\n  Top = 0\r\n  Caption = \'Form1\'\r\n  ClientHeight = 480\r\n'
            '  ClientWidth = 640\r\n  FormFactor.Width = 320\r\n  FormFactor.Height = 480\r\n'
            '  FormFactor.Devices = [Desktop]\r\n  DesignerMasterStyle = 0\r\n  object Grid1: TGrid\r\n'
            '    CanFocus = True\r\n    ClipChildren = True\r\n    Position.X = 16.000000000000000000\r\n'
            '    Position.Y = 16.000000000000000000\r\n    Size.Width = 400.000000000000000000\r\n'
            '    Size.Height = 200.000000000000000000\r\n    Size.PlatformDefault = False\r\n    TabOrder = 0\r\n'
            '    Viewport.Width = 396.000000000000000000\r\n    Viewport.Height = 175.000000000000000000\r\n'
            '    object Column1: TColumn\r\n    end\r\n  end\r\nend\r\n')
with open(PAS, 'w', newline='') as f:
    f.write('unit Unit1;\r\n\r\ninterface\r\n\r\nuses\r\n'
            '  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,\r\n'
            '  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, System.Rtti,\r\n'
            '  FMX.Grid.Style, FMX.Grid, FMX.ScrollBox, FMX.Controls.Presentation;\r\n\r\ntype\r\n'
            '  TForm1 = class(TForm)\r\n    Grid1: TGrid;\r\n    Column1: TColumn;\r\n  private\r\n  public\r\n'
            '  end;\r\n\r\nvar\r\n  Form1: TForm1;\r\n\r\nimplementation\r\n\r\n{$R *.fmx}\r\n\r\nend.\r\n')


def bytes_de():
    return open(FMX, 'rb').read(), open(PAS, 'rb').read()


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='clase-homonima', t=300)
try:
    i = srv.call('delphi_designer', {'command': 'info', 'classname': 'Tee.Grid.Columns.TColumn', 'framework': 'fmx'},
                 t=300)
    if mc.fallo(i):
        mc.fin('clase homonima (F24)', sin_checks='TeeGrid no esta instalado: Tee.Grid.Columns.TColumn no esta en la '
                                                  'tabla FMX de esta maquina')
        raise SystemExit
    antes = bytes_de()
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Column1', 'prop': 'ClassName',
                                     'value': 'Tee.Grid.Columns.TColumn'}, t=300)
    check('H1 Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: NO "ya lo era" y nada escrito (ROJO contra la '
          '1.35.0: DSGN-259)', not mc.es(r, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT') and mc.fallo(r) and bytes_de() == antes,
          r[:400])
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Column1', 'prop': 'ClassName',
                                     'value': 'FMX.Grid.TColumn'}, t=300)
    check('H2 (guarda) la misma con su unidad (FMX.Grid.TColumn): "ya lo era" y nada escrito',
          mc.es(r, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT') and bytes_de() == antes, r[:300])
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Column1', 'prop': 'ClassName',
                                     'value': 'TColumn'}, t=300)
    check('H3 (guarda) sin unidad (TColumn): "ya lo era"', mc.es(r, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT') and
          bytes_de() == antes, r[:300])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('set ClassName no confunde dos clases homonimas (F24 de la auditoria externa de la 1.35)')
