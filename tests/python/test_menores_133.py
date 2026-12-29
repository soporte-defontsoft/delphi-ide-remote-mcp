# -*- coding: utf-8 -*-
"""1.33: los menores de texto del test completo de Hermes con qwen3.8-flash-next-unsloth-ud-q4_k_xl
(11-dic-2026), medidos uno a uno: cada uno callaba lo que el agente necesitaba para seguir.

  M1 la regla 5 de las de la casa dice que accents= cuenta el fichero ENTERO, no las lineas mostradas
     (el modelo lo tuvo que deducir); control: una lectura de dos lineas sin acentos de un fichero que
     los tiene mas abajo dice su accents= de todo el fichero
  M2 insert=metodo visibility=published en un form sin linea 'published': va a la seccion sin palabra,
     detras de los campos, y EDIT-144 dice adonde fue y que es esa seccion (un cliente Haiku no vio la
     palabra y dudo); control: en una clase que SI tiene su linea 'published' va debajo de ella, sin nota
Los otros dos menores viven junto a lo suyo: VAULT-013 (un glob casa el nombre ENTERO) en test_vault,
y DSGN-086 de un manejador con SOLO un comentario en test_designer_edit (V6).

ROJAS contra la 1.32.0 / el build de antes de este arreglo: M1 y M2 (no sus controles).

Uso:  python tests/python/test_menores_133.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('menores_133')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
ACE = os.path.join(JAIL, 'acentos_abajo.txt')
# dos lineas sin acentos y, mas abajo, una con dos letras de dos bytes cada una en UTF-8: 4 bytes altos
open(ACE, 'wb').write('uno\r\ndos\r\ntres\r\ncamión y ñu\r\n'.encode('utf-8'))
FRM = os.path.join(JAIL, 'UForm133.pas')
open(FRM, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UForm133;\n\ninterface\n\nuses\n  System.Classes, Vcl.Forms, Vcl.StdCtrls;\n\ntype\n'
    '  TF133 = class(TForm)\n    Button1: TButton;\n  private\n  public\n  end;\n\n'
    '  TG133 = class(TForm)\n  published\n    Button2: TButton;\n  end;\n\nimplementation\n\nend.\n')
# TF133 es un form: su .dfm. Desde la 1.34 (C2) la seccion implicita es la published solo en la clase raiz de
# un designer de la unidad; sin el, una clase sin su linea 'published' la recibe creada (test_published_134)
open(os.path.join(JAIL, 'UForm133.dfm'), 'w', encoding='utf-8', newline='\r\n').write(
    "object F133: TF133\n  Left = 0\n  Top = 0\n  Caption = 'F133'\n  object Button1: TButton\n    Left = 8\n"
    "    Top = 8\n    Width = 75\n    Height = 25\n    Caption = 'Button1'\n    TabOrder = 0\n  end\nend\n")
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='menores-133', t=120)
try:
    r = srv.call('delphi_help', {'command': 'conventions'})
    check('M1 la regla 5 dice que accents= es del fichero ENTERO, no de las lineas mostradas',
          'BYTES above 127 of the WHOLE file (not only the lines shown)' in r, r[:200])
    r = srv.call('delphi_read', {'path': ACE, 'startline': 1, 'endline': 2})
    check('M1 control: leer las lineas 1-2 (sin acentos) dice accents=4, los del fichero entero',
          'accents=4' in r and 'Lines 1-2 of 4' in r, r[:200])
    r = srv.call('delphi_edit', {'path': FRM, 'insert': 'metodo', 'inclass': 'TF133', 'visibility': 'published',
                                 'code': 'procedure Button1Click(Sender: TObject);\nbegin\nend;'})
    src = mc.lee(FRM)
    check('M2 published sin su linea: detras de los campos, y EDIT-144 dice adonde fue',
          mc.abre(r, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT') and mc.es(r, 'SN_EDIT_SECCION_IMPLICITA')
          and 'Button1: TButton;\r\n    procedure Button1Click(Sender: TObject);\r\n  private' in src,
          (r[:400], src[:400]))
    r = srv.call('delphi_edit', {'path': FRM, 'insert': 'metodo', 'inclass': 'TG133', 'visibility': 'published',
                                 'code': 'procedure Button2Click(Sender: TObject);\nbegin\nend;'})
    src = mc.lee(FRM)
    check('M2 control: con su linea published va debajo de ella, sin EDIT-144',
          mc.abre(r, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT') and not mc.es(r, 'SN_EDIT_SECCION_IMPLICITA')
          and '  published\r\n    Button2: TButton;\r\n    procedure Button2Click(Sender: TObject);\r\n  end;' in src,
          (r[:400], src[:600]))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('los menores del test completo 1.33')
