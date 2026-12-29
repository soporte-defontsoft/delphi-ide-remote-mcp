# -*- coding: utf-8 -*-
"""1.34 (C2, medido al cerrar la 1.33 con clientes Haiku): delphi_edit insert=metodo visibility=published en una
clase SIN su linea 'published' iba SIEMPRE a la seccion sin palabra de detras de la cabecera. En la clase raiz de
un form, un frame o un modulo esa seccion es published (ahi pone el IDE los manejadores), pero en otra clase sin
RTTI es PUBLIC: "published" acababa en public, y EDIT-144 lo decia despues. Ahora el juez es el form: si un
designer de la unidad tiene esa clase de raiz, la seccion implicita, como el IDE; si no, la seccion 'published'
se crea, como cualquier otra que falta (EDIT-143).

  P1 la clase raiz de un form VCL (su .dfm): la seccion implicita, detras de los campos, y EDIT-144 (control)
  P2 la raiz de un frame FMX (su .fmx): lo mismo (control)
  P3 una clase normal (class(TObject)) sin 'published': se crea su seccion (EDIT-143), sin EDIT-144. ROJO
     contra la 1.33.0: iba a la implicita, que ahi es public
  P4 una de componente (class(TComponent)) sin form: tambien se crea
  P5 el proyecto compila (dcc: un published en una clase sin RTTI se la pone)
  P6 OTRA clase (no la raiz) en la unidad de un form: se crea su seccion. El juez es la clase de la raiz, no
     "la unidad tiene form" (B2 del revisor de baterias de la 1.34: ninguna clase lo media)

Uso:  python tests/python/test_published_134.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('published_134')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)


def escribe(nombre, texto):
    p = os.path.join(JAIL, nombre)
    open(p, 'w', encoding='utf-8', newline='\r\n').write(texto)
    return p


FORMA = escribe('UForma.pas',
                'unit UForma;\n\ninterface\n\nuses\n  System.Classes, Vcl.Forms, Vcl.StdCtrls;\n\ntype\n'
                '  TForma = class(TForm)\n    Button1: TButton;\n  private\n  public\n  end;\n\n'
                '  TAyuda = class(TObject)\n  private\n  public\n  end;\n\nvar\n  Forma: TForma;\n\n'
                'implementation\n\n{$R *.dfm}\n\nend.\n')
escribe('UForma.dfm', "object Forma: TForma\n  Left = 0\n  Top = 0\n  Caption = 'Forma'\n  ClientHeight = 200\n"
                      "  ClientWidth = 300\n  object Button1: TButton\n    Left = 8\n    Top = 8\n    Width = 75\n"
                      "    Height = 25\n    Caption = 'Button1'\n    TabOrder = 0\n  end\nend\n")
MARCO = escribe('UMarco.pas',
                'unit UMarco;\n\ninterface\n\nuses\n  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls;\n\n'
                'type\n  TMarco = class(TFrame)\n    Boton: TButton;\n  private\n  public\n  end;\n\nimplementation\n\n'
                '{$R *.fmx}\n\nend.\n')
escribe('UMarco.fmx', 'object Marco: TMarco\n  Size.Width = 320.000000000000000000\n'
                      '  Size.Height = 240.000000000000000000\n  Size.PlatformDefault = False\n'
                      '  object Boton: TButton\n    TabOrder = 0\n  end\nend\n')
CLASES = ('unit UClases;\n\ninterface\n\nuses\n  System.Classes;\n\ntype\n'
          '  TPlana = class(TObject)\n  private\n    FX: Integer;\n  public\n    procedure Hola;\n  end;\n\n'
          '  TComp = class(TComponent)\n  private\n  public\n  end;\n\nimplementation\n\n'
          'procedure TPlana.Hola;\nbegin\n  FX := 1;\nend;\n\nend.\n')

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='published-134', t=300)
try:
    r = srv.call('delphi_edit', {'path': FORMA, 'insert': 'metodo', 'inclass': 'TForma', 'visibility': 'published',
                                 'code': 'procedure Button1Click(Sender: TObject);\nbegin\nend;'})
    src = mc.lee(FORMA)
    check('P1 la raiz de un form (.dfm): la seccion implicita, detras de los campos, y EDIT-144',
          mc.abre(r, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT') and mc.es(r, 'SN_EDIT_SECCION_IMPLICITA')
          and 'Button1: TButton;\r\n    procedure Button1Click(Sender: TObject);\r\n  private' in src, (r[:400], src[:400]))
    r = srv.call('delphi_edit', {'path': FORMA, 'insert': 'metodo', 'inclass': 'TAyuda', 'visibility': 'published',
                                 'code': 'procedure Ayuda;\nbegin\nend;'})
    src = mc.lee(FORMA)
    check('P6 otra clase (no la raiz) en la unidad de un form: se crea su seccion (EDIT-143), sin la implicita',
          mc.es(r, 'SN_EDIT_SECCION_CREADA_FMT') and not mc.es(r, 'SN_EDIT_SECCION_IMPLICITA')
          and '  TAyuda = class(TObject)\r\n  private\r\n  public\r\n  published\r\n    procedure Ayuda;\r\n  end;' in src,
          (r[:500], src[:700]))
    r = srv.call('delphi_edit', {'path': MARCO, 'insert': 'metodo', 'inclass': 'TMarco', 'visibility': 'published',
                                 'code': 'procedure BotonClick(Sender: TObject);\nbegin\nend;'})
    src = mc.lee(MARCO)
    check('P2 la raiz de un frame (.fmx): lo mismo',
          mc.abre(r, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT') and mc.es(r, 'SN_EDIT_SECCION_IMPLICITA')
          and 'Boton: TButton;\r\n    procedure BotonClick(Sender: TObject);\r\n  private' in src, (r[:400], src[:400]))

    # ---- una clase que no es de ningun form, en un proyecto que se compila ----
    PRJ = os.path.join(JAIL, 'Pub')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Pub', 'dir': PRJ})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    r = srv.call('delphi_create', {'kind': 'unit', 'name': 'UClases', 'project': os.path.join(PRJ, 'Pub.dpr'),
                                   'content': CLASES.replace('\n', '\r\n')})
    assert not mc.fallo(r), r
    UCL = os.path.join(PRJ, 'UClases.pas')
    r = srv.call('delphi_edit', {'path': UCL, 'insert': 'metodo', 'inclass': 'TPlana', 'visibility': 'published',
                                 'code': 'procedure Publicado;\nbegin\n  FX := 2;\nend;'})
    src = mc.lee(UCL)
    check('P3 una clase normal sin published: se crea su seccion (EDIT-143) y no va a la implicita (era public)',
          mc.es(r, 'SN_EDIT_SECCION_CREADA_FMT') and not mc.es(r, 'SN_EDIT_SECCION_IMPLICITA')
          and '  public\r\n    procedure Hola;\r\n  published\r\n    procedure Publicado;\r\n  end;' in src,
          (r[:500], src[:500]))
    r = srv.call('delphi_edit', {'path': UCL, 'insert': 'metodo', 'inclass': 'TComp', 'visibility': 'published',
                                 'code': 'procedure Otro;\nbegin\nend;'})
    src = mc.lee(UCL)
    check('P4 una de componente sin form: tambien se crea',
          mc.es(r, 'SN_EDIT_SECCION_CREADA_FMT') and not mc.es(r, 'SN_EDIT_SECCION_IMPLICITA')
          and '  TComp = class(TComponent)\r\n  private\r\n  public\r\n  published\r\n    procedure Otro;\r\n  end;' in src,
          (r[:500], src[:600]))
    r = srv.call('delphi_build', {'project': os.path.join(PRJ, 'Pub.dproj'), 'platform': 'Win64'})
    check('P5 el proyecto compila', mc.como_json(r).get('success') is True, r[:600])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('published en una clase sin su linea: el form decide (C2 de la 1.34)')
