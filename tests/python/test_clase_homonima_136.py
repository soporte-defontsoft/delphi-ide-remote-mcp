# -*- coding: utf-8 -*-
"""F24 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: delphi_designer set ClassName
decidia "ya lo era" por el NOMBRE CORTO. Con dos TColumn instaladas (la de FMX.Grid y la de TeeGrid,
Tee.Grid.Columns), set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn contestaba
"[DSGN-259] Column1 is already a TColumn: nothing to change". Ahora se compara la identidad de las dos por la tabla.

Necesita TeeGrid instalado (el "hecho X" de DSGN-056): sin el, la bateria lo dice y no mide. Y "sin el" lo dice
info con DSGN-015 (la clase no esta en la tabla) o DSGN-218 (la unidad de delante no la declara): un timeout o un
INTERNAL de info no son eso (D11 de la auditoria diferencial de la 1.36.0: cualquier fallo de info saltaba la
bateria como "TeeGrid no esta instalado").

  H0b la rama de lo que contesta una maquina sin TeeGrid (DSGN-218: la unidad de delante no declara la clase, que
      esta en otra) contesta 218, medido con una clase que no depende de lo instalado (Zzz.NoExiste.TButton). Con
      TColumn la respuesta dependia de la tabla: 015 si se perdia la rama, 056 si la tabla trae la X de TColumn (K06
      de la auditoria diferencial de la 1.36.2; ROJO contra la 1.36.1)
  H0 info de Tee.Grid.Columns.TColumn contesta: la clase, o DSGN-015 / DSGN-218 y se salta
  H1 set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: el diagnostico de la instalacion (DSGN-268,
     o DSGN-276 si el form no dice cual de las dos es) y nada escrito (ROJO contra la 1.35.0: DSGN-259). Pedia solo
     "un fallo" y no DSGN-259: un timeout o un INTERNAL tambien pasaban (D11, medido por el auditor)
  H1b (D11) el juez de H1, el del salto y el de H2/H3 no aceptan un timeout, un INTERNAL ni un error que cite su
      etiqueta (H2/H3 aceptaban un INTERNAL que citara DSGN-259: K06 de la auditoria diferencial de la 1.36.2)
  H1c el juez del salto acepta DSGN-015 y DSGN-218, los del catalogo, y no DSGN-056 (la tabla con la X no es "no
      instalado"), y el de H2/H3 acepta DSGN-259 (K06)
  H2 (guarda) la misma, con su unidad delante (FMX.Grid.TColumn): sigue siendo "ya lo era", nada escrito
  H3 (guarda) sin unidad (TColumn): "ya lo era"

Uso:  python tests/python/test_clase_homonima_136.py [exe]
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
    """La evidencia POSITIVA de que TeeGrid no esta: info CONTESTA que la clase no esta en la tabla - DSGN-015, o
    DSGN-218 (Tee.Grid.Columns no declara TColumn, que esta en FMX.Grid), que es lo que contesta una maquina sin
    TeeGrid: con solo DSGN-015, la bateria salia roja alli en vez de saltarse (H6 del revisor de la 1.36.2)."""
    return mc.abre(i, 'SR_DESIGNER_CLASS_FMT') or mc.abre(i, 'SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT')


def ya_lo_era(r):
    """H2/H3: "ya lo era" ABRE la respuesta (DSGN-259); con mc.es valia un INTERNAL que lo citara (K06 de la
    auditoria diferencial de la 1.36.2)."""
    return mc.abre(r, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT')


def diagnostico_de_h1(r):
    """Lo que promete el CHANGELOG de la 1.36.0 (F24): DSGN-268, o DSGN-276 cuando el form no dice cual es."""
    return mc.abre(r, 'SR_DESIGNER_CLASE_OTRA_LINEA_FMT') or mc.abre(r, 'SR_DESIGNER_CLASE_DEL_OBJETO_AMBIGUA_FMT')


# ...ni otro error que CITE su etiqueta en el detalle: el diagnostico tiene que ABRIR la respuesta (E02 de la auditoria
# diferencial de la 1.36.1; ROJO contra la 1.36.1, que lo buscaba en cualquier parte con mc.es)
CITAN = ['[SYS-001 INTERNAL] detalle: [%s] citado' % mc.id_de(n) for n in
         ('SR_DESIGNER_CLASS_FMT', 'SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT', 'SR_DESIGNER_CLASE_OTRA_LINEA_FMT',
          'SR_DESIGNER_CLASE_DEL_OBJETO_AMBIGUA_FMT', 'SN_DESIGNER_YA_ES_DE_CLASE_FMT')]
check('H1b (D11) el juez de H1, el del salto y el de H2/H3 no aceptan un timeout, un INTERNAL ni un error que cite su '
      'etiqueta (los casos del auditor de la 1.36.0, de la 1.36.1 y de la 1.36.2)',
      not any(diagnostico_de_h1(x) or no_instalado(x) or ya_lo_era(x)
              for x in [mc.SIN_TIMEOUT, '[SYS-001 INTERNAL] Access violation at address 0000000000000000'] + CITAN), '')
CAT = mc.catalogo()
check('H1c (K06) el juez del salto acepta DSGN-015 y DSGN-218 del catalogo y no DSGN-056 (la tabla con la X de una '
      'clase no es "no instalado"); el de H2/H3 acepta DSGN-259',
      no_instalado(CAT['SR_DESIGNER_CLASS_FMT']) and no_instalado(CAT['SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT'])
      and not no_instalado(CAT['SR_DESIGNER_CLASE_AMBIGUA_FMT']) and ya_lo_era(CAT['SN_DESIGNER_YA_ES_DE_CLASE_FMT']), '')


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='clase-homonima', t=300)
try:
    # la rama de lo que contesta una maquina SIN TeeGrid (Lsp.DesignerMeta.ClaseQueNoEsta: la unidad de delante no la
    # declara y la clase esta en otra), medida con una clase cuya respuesta no depende de lo instalado: con TColumn
    # salia 015 si la rama se perdia, y 056 con la X de TColumn en la tabla (K06 de la auditoria diferencial de la 1.36.2)
    o = srv.call('delphi_designer', {'command': 'info', 'classname': 'Zzz.NoExiste.TButton', 'framework': 'fmx'}, t=300)
    check('H0b la rama de una maquina sin TeeGrid contesta DSGN-218: la unidad de delante no declara TButton, que esta '
          'en otra (ROJO contra la 1.36.1: solo DSGN-015 saltaba, y sin TeeGrid la bateria salia roja en H0 - H6 del '
          'revisor del paisaje de la 1.36.2)', mc.abre(o, 'SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT'), o[:300])
    i = srv.call('delphi_designer', {'command': 'info', 'classname': 'Tee.Grid.Columns.TColumn', 'framework': 'fmx'},
                 t=300)
    if no_instalado(i):
        mc.fin('clase homonima (F24)', sin_checks='TeeGrid no esta instalado: Tee.Grid.Columns.TColumn no esta en la '
                                                  'tabla FMX de esta maquina (%s)' % i[:120])
        raise SystemExit
    check('H0 info de Tee.Grid.Columns.TColumn contesta con la clase', not mc.fallo(i)
          and (mc.como_json(i) or {}).get('class') == 'TColumn', i[:300])
    antes = bytes_de()
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Column1', 'prop': 'ClassName',
                                     'value': 'Tee.Grid.Columns.TColumn'}, t=300)
    check('H1 Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: DSGN-268 o DSGN-276, no "ya lo era", y nada '
          'escrito (ROJO contra la 1.35.0: DSGN-259)', diagnostico_de_h1(r) and not mc.es(r, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT')
          and bytes_de() == antes, r[:400])
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Column1', 'prop': 'ClassName',
                                     'value': 'FMX.Grid.TColumn'}, t=300)
    check('H2 (guarda) la misma con su unidad (FMX.Grid.TColumn): "ya lo era" y nada escrito',
          ya_lo_era(r) and bytes_de() == antes, r[:300])
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Column1', 'prop': 'ClassName',
                                     'value': 'TColumn'}, t=300)
    check('H3 (guarda) sin unidad (TColumn): "ya lo era"', ya_lo_era(r) and bytes_de() == antes, r[:300])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('set ClassName no confunde dos clases homonimas (F24 de la auditoria externa de la 1.35)')
