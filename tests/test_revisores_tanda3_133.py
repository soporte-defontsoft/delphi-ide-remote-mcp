# -*- coding: utf-8 -*-
"""1.33 - lo que los revisores del paisaje encontraron, tercera tanda (cierre-1-33-0 del vault):

  P5 el marco (FrameworkType) y el tipo de aplicacion (AppType) de un .dproj los lee el juez de msbuild para
     el build por defecto (EffectiveProperty): se tomaba el PRIMERO del texto, tambien el de un grupo que no se
     aplica. ROJA contra el build sin el: el summary de delphi_config decia FMX de un proyecto VCL
  P8 (FALSADA, control) el revisor suponia el maestro de una vista en binario, leido como un .pas. Medido el
     10-dic-2026 contra el build de antes: un .fmx no tiene formato binario (to-binary lo niega, DSGN-013) y
     el lector es el mismo detector. Queda el control: la vista se juzga contra la clase del maestro y con
     sus componentes (un campo del maestro no es un campo sin objeto). Verde con los dos builds
  P7 las cinco plantillas de la unit de un designer nuevo, ya por UN compositor (UnidadDeDesignerNuevo): salen
     byte a byte como las escribia cada una a mano. Verde con los dos builds: es el control de que unirlas no
     cambio nada

Usage:  python tests/test_revisores_tanda3_133.py [path-to-DelphiLspMcp.exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('revisores_t3_133')
EXE = mc.copia_exe(BASE, con_render=True)
S = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE}), nombre='revisores_t3_133', t=600)


def lee(ruta):
    return open(ruta, 'rb').read().decode('utf-8-sig')


def escribe(ruta, texto):
    open(ruta, 'wb').write(b'\xef\xbb\xbf' + texto.encode('utf-8'))


# ---------------------------------------------------------------- P5
D5 = os.path.join(BASE, 'p5')
r = S.call('delphi_create', {'kind': 'project-vcl', 'name': 'Marco', 'dir': D5})
check('preparacion P5: el proyecto VCL', not mc.fallo(r), r[:200])
DPROJ = os.path.join(D5, 'Marco.dproj')
x = open(DPROJ, 'rb').read().decode('utf-8-sig')
# un grupo que NO se aplica (una configuracion que no existe) con otro marco, delante del de verdad
i = x.find('<PropertyGroup')
check('preparacion P5: el .dproj tiene su primer PropertyGroup y dice VCL',
      i > 0 and '<FrameworkType>VCL</FrameworkType>' in x, x[:300])
x = (x[:i] + "<PropertyGroup Condition=\"'$(Config)'=='NoExisteNunca'\">\r\n"
     "        <FrameworkType>FMX</FrameworkType>\r\n        <AppType>Console</AppType>\r\n"
     "    </PropertyGroup>\r\n    " + x[i:])
open(DPROJ, 'wb').write(b'\xef\xbb\xbf' + x.encode('utf-8'))
j = mc.como_json(S.call('delphi_config', {'project': DPROJ})) or {}
check('P5 el summary dice el marco que fija msbuild (VCL), no el primero del texto (FMX)',
      j.get('frameworkType') == 'VCL', str(j)[:300])
check('P5 ...y el tipo de aplicacion, igual (Application, no el Console del grupo que no se aplica)',
      j.get('appType') == 'Application', str(j)[:300])

# ---------------------------------------------------------------- P8
D8 = os.path.join(BASE, 'p8')
r = S.call('delphi_create', {'kind': 'project-fmx', 'name': 'Vis', 'dir': D8})
check('preparacion P8: el FMX', not mc.fallo(r), r[:200])
PAS, MAESTRO, VISTA = (os.path.join(D8, n) for n in ('UMain.pas', 'UMain.fmx', 'UMain.Windows.fmx'))
r = S.call('delphi_designer', {'command': 'insert', 'path': MAESTRO, 'classname': 'TButton', 'component': 'Boton1'})
check('preparacion P8: un boton en el maestro, con su campo en TFormMain',
      not mc.fallo(r) and 'Boton1: TButton;' in lee(PAS), r[:200])
t = lee(PAS)
escribe(PAS, t.replace('{$R *.fmx}', '{$R *.fmx}\r\n{$R *.Windows.fmx MSWINDOWS}', 1))
escribe(VISTA, 'inherited FormMain_Windows: TFormMain_Windows\r\n  DesignerMasterStyle = 0\r\nend\r\n')
r = S.call('delphi_designer', {'command': 'to-binary', 'path': MAESTRO})
check('P8 el maestro de una vista no puede estar en binario: un .fmx es siempre texto (DSGN-013)',
      mc.rechazado(r) and mc.abre(r, 'SR_DESIGNER_FMX_ALWAYS_TEXT') and open(MAESTRO, 'rb').read(4) != b'TPF0',
      r[:200])
j = mc.como_json(S.call('delphi_designer', {'command': 'check-binding', 'path': VISTA})) or {}
check('P8 check-binding de la vista: la clase del maestro (TFormMain)',
      j.get('class') == 'TFormMain', str(j)[:300])
check('P8 ...y el campo del boton del maestro no sale como un campo sin objeto; limpia',
      'Boton1' not in str(j.get('fieldsWithoutObject', '')) and j.get('clean') is True, str(j)[:400])

# ---------------------------------------------------------------- P7
D7 = os.path.join(BASE, 'p7')
USES_VCL = ('  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,\r\n'
            '  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs')
USES_FMX_FORM = ('  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,\r\n'
                 '  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs')
USES_FMX_FRAME = ('  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,\r\n'
                  '  FMX.Types, FMX.Graphics, FMX.Controls, FMX.Forms, FMX.Dialogs, FMX.StdCtrls')


def esperada(unidad, nombre, uses, base, con_var, directivas, ext):
    """La plantilla como la escribia cada funcion a mano hasta la 1.32 (Lsp.Scaffold)."""
    return ('unit %s;\r\n\r\ninterface\r\n\r\nuses\r\n%s;\r\n\r\ntype\r\n  T%s = class(%s)\r\n'
            '  private\r\n  public\r\n  end;\r\n\r\n' % (unidad, uses, nombre, base) +
            ('var\r\n  %s: T%s;\r\n\r\n' % (nombre, nombre) if con_var else '') +
            'implementation\r\n\r\n' + (directivas + '\r\n\r\n' if directivas else '') +
            '{$R *%s}\r\n\r\nend.\r\n' % ext)


def nombres(texto):
    u = re.match(r'unit (\w+);', texto)
    c = re.search(r'^  T(\w+) = class\(', texto, re.M)
    return (u.group(1) if u else ''), (c.group(1) if c else '')


for marco in ('vcl', 'fmx'):
    r = S.call('delphi_create', {'kind': 'project-%s' % marco, 'name': 'P7%s' % marco, 'dir': os.path.join(D7, marco)})
    check('preparacion P7: el proyecto %s' % marco, not mc.fallo(r), r[:200])
CASOS = (('vcl', 'form-vcl', 'UFormaV', USES_VCL, 'TForm', True, '', '.dfm'),
         ('fmx', 'form-fmx', 'UFormaF', USES_FMX_FORM, 'TForm', True, '', '.fmx'),
         ('vcl', 'frame-vcl', 'UMarcoV', USES_VCL, 'TFrame', False, '', '.dfm'),
         ('fmx', 'frame-fmx', 'UMarcoF', USES_FMX_FRAME, 'TFrame', False, '', '.fmx'),
         ('vcl', 'datamodule', 'UDatosV', '  System.SysUtils, System.Classes', 'TDataModule', True,
          "{%CLASSGROUP 'Vcl.Controls.TControl'}", '.dfm'),
         ('fmx', 'datamodule', 'UDatosF', '  System.SysUtils, System.Classes', 'TDataModule', True,
          "{%CLASSGROUP 'FMX.Controls.TControl'}", '.dfm'))
for marco, kind, unidad, uses, base, con_var, directivas, ext in CASOS:
    proyecto = os.path.join(D7, marco, 'P7%s.dproj' % marco)
    r = S.call('delphi_create', {'kind': kind, 'name': unidad, 'project': proyecto})
    ruta = os.path.join(D7, marco, unidad + '.pas')
    texto = open(ruta, 'rb').read() if os.path.isfile(ruta) else b''
    u, n = nombres(texto.decode('utf-8-sig', 'replace'))
    bom = b'\xef\xbb\xbf' if texto.startswith(b'\xef\xbb\xbf') else b''
    quiere = bom + esperada(u, n, uses, base, con_var, directivas, ext).encode('utf-8')
    check('P7 %s %s: la unit sale byte a byte como la plantilla de antes' % (kind, marco),
          not mc.fallo(r) and u == unidad and n != '' and texto == quiere,
          (r[:200], texto[:400], quiere[:400]))

S.cierra()
mc.borra(BASE)
mc.fin('revisores tanda 3 de la 1.33 (P5, P7; P8 falsada)')
