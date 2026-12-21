# -*- coding: utf-8 -*-
"""F24 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: delphi_designer set ClassName
decidia "ya lo era" por el NOMBRE CORTO. Con dos TColumn instaladas (la de FMX.Grid y la de TeeGrid,
Tee.Grid.Columns), set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn contestaba
"[DSGN-259] Column1 is already a TColumn: nothing to change". Ahora se compara la identidad de las dos por la tabla.

Necesita TeeGrid instalado (el "hecho X" de DSGN-056): sin el, la bateria lo dice y no mide. Y "sin el" lo dice
info con DSGN-015 (la clase no esta en la tabla): un timeout o un INTERNAL de info no son eso (D11 de la auditoria
diferencial de la 1.36.0: cualquier fallo de info saltaba la bateria como "TeeGrid no esta instalado").

  H0 info de Tee.Grid.Columns.TColumn contesta: la clase, o DSGN-015 y se salta
  H1 set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: el diagnostico de la instalacion (DSGN-268,
     o DSGN-276 si el form no dice cual de las dos es) y nada escrito (ROJO contra la 1.35.0: DSGN-259). Pedia solo
     "un fallo" y no DSGN-259: un timeout o un INTERNAL tambien pasaban (D11, medido por el auditor)
  H1b (D11) el juez de H1 y el del salto no aceptan un timeout ni un INTERNAL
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


def no_instalado(i):
    """La evidencia POSITIVA de que TeeGrid no esta: info dice que la clase no esta en la tabla (DSGN-015)."""
    return mc.es(i, 'SR_DESIGNER_CLASS_FMT')


def diagnostico_de_h1(r):
    """Lo que promete el CHANGELOG de la 1.36.0 (F24): DSGN-268, o DSGN-276 cuando el form no dice cual es."""
    return mc.es(r, 'SR_DESIGNER_CLASE_OTRA_LINEA_FMT') or mc.es(r, 'SR_DESIGNER_CLASE_DEL_OBJETO_AMBIGUA_FMT')


check('H1b (D11) el juez de H1 y el del salto no aceptan un timeout ni un INTERNAL (los casos del auditor)',
      not any(diagnostico_de_h1(x) or no_instalado(x)
              for x in (mc.SIN_TIMEOUT, '[SYS-001 INTERNAL] Access violation at address 0000000000000000')), '')


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='clase-homonima', t=300)
try:
    i = srv.call('delphi_designer', {'command': 'info', 'classname': 'Tee.Grid.Columns.TColumn', 'framework': 'fmx'},
                 t=300)
    if no_instalado(i):
        mc.fin('clase homonima (F24)', sin_checks='TeeGrid no esta instalado: Tee.Grid.Columns.TColumn no esta en la '
                                                  'tabla FMX de esta maquina (DSGN-015)')
        raise SystemExit
    check('H0 info de Tee.Grid.Columns.TColumn contesta con la clase', not mc.fallo(i), i[:300])
    antes = bytes_de()
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Column1', 'prop': 'ClassName',
                                     'value': 'Tee.Grid.Columns.TColumn'}, t=300)
    check('H1 Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: DSGN-268 o DSGN-276, no "ya lo era", y nada '
          'escrito (ROJO contra la 1.35.0: DSGN-259)', diagnostico_de_h1(r) and not mc.es(r, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT')
          and bytes_de() == antes, r[:400])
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
