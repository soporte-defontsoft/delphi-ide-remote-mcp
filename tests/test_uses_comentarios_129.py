# -*- coding: utf-8 -*-
"""1.29 (AU1): adduses en una clausula con COMENTARIOS la rehacia una unit por linea: cinco units de una
linea pasaban a cinco lineas por una que se anadia (medido el 7-nov-2026 en Lsp.Conexiones). La compacta se
editaba en su sitio solo sin comentarios. Ahora, si solo se anade al final, la clausula se queda como esta: la
ultima entrada cambia su ';' por ',' (con su comentario, que es suyo) y las nuevas van en lineas nuevas.

  U1 la linea compacta y los comentarios intactos; la nueva detras, con la sangria de la clausula
  U2 sin comentario detras del ';': la ultima pasa a ',' y la nueva va en su linea
  U3 control: removeuses en una clausula con comentarios sigue quitando (el camino de siempre)

1.30.0 (informe de Fable, VM 28-nov-2026): una compacta SIN comentarios dentro y con un // detras del ';'
(el de la ultima entrada) no la editaba en su sitio nadie: UsesCompacta se retira por ese comentario (11.3)
y UsesAnadidasAlFinal pedia comentarios DENTRO. ReplaceUses la rehacia una por linea: 22 lineas de diff.
  U4 adduses: la ultima pasa a ',' con su comentario y la nueva va en su linea; lo demas intacto
  U5 removeuses de una que NO es la del comentario: se quita en su sitio, la linea del // intacta
  U6 control: la misma compacta SIN el // sigue anadiendo en su ultima linea (el diff de una linea)

...y el test dirigido de Hermes (29-nov-2026): tras ese adduses el // queda DENTRO de la clausula, y un
removeuses volvia a rehacerla una por linea (UsesQuitadasEnSuSitio):
  U7 quitar una de otra linea: en su sitio, la linea del // intacta
  U8 quitar la ULTIMA de la linea del //: el // es suyo (11.3) y se va con ella
  U9 quitar la ultima de la clausula: el camino de siempre, y el ';' nunca dentro de un comentario
  U10 quitar dos de la misma linea en una llamada: en su sitio

Uso:  python tests/test_uses_comentarios_129.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('uses_comentarios_129')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
CABEZA = 'unit %s;\r\n\r\ninterface\r\n\r\n'
PIE = '\r\nimplementation\r\n\r\nend.\r\n'
CLAUSULA1 = ('uses\r\n  System.SysUtils, System.Classes, System.Types,\r\n  Lsp.Uno, // el uno\r\n'
             '  Lsp.Dos; // el dos\r\n')
CLAUSULA2 = 'uses\r\n  System.SysUtils, System.Classes, // las dos\r\n  Lsp.Dos;\r\n'


def unidad(nombre, clausula):
    ruta = os.path.join(JAIL, nombre + '.pas')
    open(ruta, 'w', encoding='utf-8', newline='').write(CABEZA % nombre + clausula + PIE)
    return ruta


U1 = unidad('Una', CLAUSULA1)
U2 = unidad('Dos', CLAUSULA2)
U3 = unidad('Tres', CLAUSULA1)
CLAUSULA4 = ('uses\r\n  System.SysUtils, System.Classes, System.Types,\r\n  FMX.Types, FMX.Menus;   '
             '// el del selector\r\n')
U4 = unidad('Cuatro', CLAUSULA4)
U5 = unidad('Cinco', CLAUSULA4)
U6 = unidad('Seis', CLAUSULA4.replace('   // el del selector', ''))
CLAUSULA7 = ('uses\r\n  System.SysUtils, System.Classes, System.Types,\r\n  FMX.Types, FMX.Menus,   '
             '// el del selector\r\n  DFSButton;\r\n')
U7 = unidad('Siete', CLAUSULA7)
U8 = unidad('Ocho', CLAUSULA7)
U9 = unidad('Nueve', CLAUSULA7)
U10 = unidad('Diez', CLAUSULA7)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='au1', t=60)
try:
    r = srv.call('delphi_edit', {'path': U1, 'adduses': 'System.Math', 'section': 'interface'})
    hay = open(U1, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Una' + CLAUSULA1.replace('  Lsp.Dos; // el dos\r\n',
                                                 '  Lsp.Dos, // el dos\r\n  System.Math;\r\n') + PIE
    check('U1 la linea compacta y los comentarios intactos, la nueva detras. ROJO contra 958be0fe: una por linea',
          hay == esperado, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U2, 'adduses': 'System.Math', 'section': 'interface'})
    hay = open(U2, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Dos' + CLAUSULA2.replace('  Lsp.Dos;\r\n', '  Lsp.Dos,\r\n  System.Math;\r\n') + PIE
    check('U2 sin comentario detras del ";": la ultima pasa a "," y la nueva en su linea', hay == esperado, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U3, 'removeuses': 'System.Classes', 'section': 'interface'})
    hay = open(U3, encoding='utf-8', newline='').read()
    check('U3 control: removeuses en una clausula con comentarios sigue quitando',
          not mc.fallo(r) and 'System.Classes' not in hay and 'Lsp.Dos; // el dos' in hay, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U4, 'adduses': 'DFSButton', 'section': 'interface'})
    hay = open(U4, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Cuatro' + CLAUSULA4.replace('FMX.Menus;   // el del selector\r\n',
                                                     'FMX.Menus,   // el del selector\r\n  DFSButton;\r\n') + PIE
    check('U4 adduses en una compacta con // tras el ";": la clausula intacta y la nueva en su linea. '
          'ROJO contra la 1.29.3: una por linea', hay == esperado, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U5, 'removeuses': 'System.Classes', 'section': 'interface'})
    hay = open(U5, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Cinco' + CLAUSULA4.replace('System.SysUtils, System.Classes, ', 'System.SysUtils, ') + PIE
    check('U5 removeuses de otra que la del //: se quita en su sitio, la linea del // intacta. '
          'ROJO contra la 1.29.3: una por linea', hay == esperado, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U6, 'adduses': 'DFSButton', 'section': 'interface'})
    hay = open(U6, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Seis' + CLAUSULA4.replace('FMX.Menus;   // el del selector\r\n',
                                                   'FMX.Menus, DFSButton;\r\n') + PIE
    check('U6 control: la compacta sin // anade en su ultima linea, como antes', hay == esperado, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U7, 'removeuses': 'System.Classes', 'section': 'interface'})
    hay = open(U7, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Siete' + CLAUSULA7.replace('System.SysUtils, System.Classes, ', 'System.SysUtils, ') + PIE
    check('U7 removeuses con el // dentro de la clausula: en su sitio, la linea del // intacta. '
          'ROJO contra el exe de las 11:42: una por linea', hay == esperado, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U8, 'removeuses': 'FMX.Menus', 'section': 'interface'})
    hay = open(U8, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Ocho' + CLAUSULA7.replace('FMX.Types, FMX.Menus,   // el del selector', 'FMX.Types,') + PIE
    check('U8 quitar la ultima de la linea del //: el // se va con ella (11.3), lo demas en su sitio',
          hay == esperado, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U9, 'removeuses': 'DFSButton', 'section': 'interface'})
    hay = open(U9, encoding='utf-8', newline='').read()
    import re
    clausula9 = hay[hay.index('uses'):hay.index('implementation')]
    check('U9 quitar la ultima de la clausula: se quita, y el ";" no queda dentro del //',
          not mc.fallo(r) and 'DFSButton' not in hay and re.sub(r'//[^\r\n]*', '', clausula9).rstrip().endswith(';')
          and not re.search(r'//[^\r\n]*;', clausula9) and hay.count('FMX.Menus') == 1, (r[:160], hay))
    r = srv.call('delphi_edit', {'path': U10, 'removeuses': 'System.SysUtils;System.Types', 'section': 'interface'})
    hay = open(U10, encoding='utf-8', newline='').read()
    esperado = CABEZA % 'Diez' + CLAUSULA7.replace('System.SysUtils, System.Classes, System.Types,', 'System.Classes,') + PIE
    check('U10 quitar dos de la misma linea en una llamada: en su sitio', hay == esperado, (r[:160], hay))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('adduses en una clausula con comentarios (1.29)')
