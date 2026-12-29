# -*- coding: utf-8 -*-
"""EL juez del texto de una ruta de delphi_config, por sus tres llamadores (B21 de la 1.29).

TextoDeRutaVetado junta lo que eran tres copias del par "largo + caracteres" en
Mcp.Tools.Config, cada una con su tope escrito a mano: el search path (400, admite
&), el fichero desplegado (400, sin &) y su carpeta remota (200, sin & ni ':').
Es un cambio de forma: esta bateria es la GUARDA de cada camino que ya existia
(regla 7), y pasa igual contra el build anterior. Ninguna bateria media los topes.

  S1 add-searchpath de 401 caracteres: CFG-016, nada escrito
  S2 ...de 400: no es CFG-016 (pasa al juez siguiente)
  S3 ...una carpeta R&D que existe: se anade (el & se admite en un search path)
  D1 add-deployfile de 401 caracteres: CFG-016, nada escrito
  D2 ...de 400: no es CFG-016
  D3 ...un fichero R&D.txt que existe: CFG-016 (lo que viaja al destino no lleva &)
  R1 remotedir de 201 caracteres: su negativa, nada escrito
  R2 ...de 200: se anade
  R3 ...con ':': su negativa

K8 del cierre de la 1.31 (medido en produccion): add-unit y add-project llegaban al resolutor (RutaEnLaCarpeta)
sin este juez; add-searchpath de ..\\x;y daba CFG-016 y add-unit de ..\\x;y\\U8.pas entraba y escribia
<DCCReference Include="..\\x;y\\U8.pas"/>, que msbuild lee como DOS items. Lo que ENTRA pasa el juez (RutaQueEntra);
lo que se QUITA, no: tiene que poder quitar una entrada tal como esta listada.
  K1 add-unit ..\\x;y\\U8.pas (que existe): CFG-016, .dpr y .dproj intactos (ROJO contra 1.31.0: entraba)
  K2 (guarda) add-unit R&D\\URd.pas sigue entrando, con &amp; en el .dproj
  K3 (guarda) remove-unit de una entrada con ; ya listada la quita del .dpr y del .dproj
  K4 add-project a un .groupproj con x;y\\Tr.dproj (que existe): CFG-016, el grupo intacto (ROJO contra 1.31.0)

Uso:  python tests/python/test_texto_de_ruta_129.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import shutil
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('test_texto_de_ruta_129')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))


def igual(p, antes):
    return open(p, 'rb').read() == antes


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='test-texto-de-ruta', t=120)
try:
    PDIR = os.path.join(JAIL, 'proy')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Tr', 'dir': PDIR})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:300]
    DPROJ = os.path.join(PDIR, 'Tr.dproj')
    os.makedirs(os.path.join(PDIR, 'R&D'))
    DEP = os.path.join(PDIR, 'datos.txt')
    with open(DEP, 'wb') as f:
        f.write(b'x\r\n')
    with open(os.path.join(PDIR, 'R&D.txt'), 'wb') as f:
        f.write(b'x\r\n')

    def config(**kw):
        a = {'project': DPROJ}
        a.update(kw)
        return srv.call('delphi_config', a)

    a = open(DPROJ, 'rb').read()
    r = config(command='add-searchpath', path='a\\' * 200 + 'b')
    check('S1 add-searchpath de 401 caracteres: CFG-016, nada escrito',
          mc.abre(r, 'SR_CONFIG_PATH_CHARS') and igual(DPROJ, a), r[:300])
    r = config(command='add-searchpath', path='a\\' * 200)
    check('S2 ...de 400: no es CFG-016 (pasa al juez siguiente)',
          mc.rechazado(r) and not mc.es(r, 'SR_CONFIG_PATH_CHARS') and igual(DPROJ, a), r[:300])
    r = config(command='add-searchpath', path='R&D')
    check('S3 ...una carpeta R&D que existe: se anade',
          mc.abre(r, 'SN_CONFIG_PATH_ADDED_FMT') and 'R&amp;D' in open(DPROJ, 'rb').read().decode('utf-8-sig'),
          r[:300])

    a = open(DPROJ, 'rb').read()
    r = config(command='add-deployfile', platform='Win64', path='a\\' * 200 + 'b')
    check('D1 add-deployfile de 401 caracteres: CFG-016, nada escrito',
          mc.abre(r, 'SR_CONFIG_PATH_CHARS') and igual(DPROJ, a), r[:300])
    r = config(command='add-deployfile', platform='Win64', path='a\\' * 200)
    check('D2 ...de 400: no es CFG-016',
          mc.rechazado(r) and not mc.es(r, 'SR_CONFIG_PATH_CHARS') and igual(DPROJ, a), r[:300])
    r = config(command='add-deployfile', platform='Win64', path='R&D.txt')
    check('D3 ...un fichero R&D.txt que existe: CFG-016 (lo que viaja al destino no lleva &)',
          mc.abre(r, 'SR_CONFIG_PATH_CHARS') and igual(DPROJ, a), r[:300])

    r = config(command='add-deployfile', platform='Win64', path=DEP, remotedir='r\\' * 100 + 'x')
    check('R1 remotedir de 201 caracteres: su negativa, nada escrito',
          mc.rechazado(r) and mc.es(r, 'SR_CONFIG_REMOTEDIR_CHARS') and igual(DPROJ, a), r[:300])
    r = config(command='add-deployfile', platform='Win64', path=DEP, remotedir='a:b')
    check('R3 ...con \':\': su negativa',
          mc.rechazado(r) and mc.es(r, 'SR_CONFIG_REMOTEDIR_CHARS') and igual(DPROJ, a), r[:300])
    r = config(command='add-deployfile', platform='Win64', path=DEP, remotedir='r\\' * 100)
    check('R2 ...de 200: se anade',
          not mc.fallo(r) and not mc.es(r, 'SR_CONFIG_REMOTEDIR_CHARS') and not igual(DPROJ, a), r[:300])

    # ---- K8: lo que ENTRA (add-unit, add-project) pasa este juez; lo que se QUITA, no ----
    DPR = os.path.join(PDIR, 'Tr.dpr')
    XY = os.path.join(JAIL, 'x;y')
    os.makedirs(XY)
    with open(os.path.join(XY, 'U8.pas'), 'w', encoding='utf-8', newline='') as f:
        f.write('unit U8;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n')
    with open(os.path.join(PDIR, 'R&D', 'URd.pas'), 'w', encoding='utf-8', newline='') as f:
        f.write('unit URd;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n')
    # un proyecto que existe en x;y, para add-project
    shutil.copy(DPROJ, XY)
    shutil.copy(DPR, XY)

    a, a_dpr = open(DPROJ, 'rb').read(), open(DPR, 'rb').read()
    r = config(command='add-unit', path='..\\x;y\\U8.pas')
    check('K1 add-unit ..\\x;y\\U8.pas: CFG-016, .dpr y .dproj intactos (1.31.0: entraba, y msbuild lee su '
          'DCCReference como dos items)',
          mc.abre(r, 'SR_CONFIG_PATH_CHARS') and igual(DPROJ, a) and igual(DPR, a_dpr), r[:300])

    r = config(command='add-unit', path='R&D\\URd.pas')
    check('K2 (guarda) add-unit R&D\\URd.pas sigue entrando: el & se admite y el .dproj lo escapa (&amp;)',
          mc.abre(r, 'SN_UNIT_ADDED_FMT') and 'R&amp;D\\URd.pas' in mc.lee(DPROJ) and
          "URd in 'R&D\\URd.pas'" in mc.lee(DPR), r[:300])

    # una entrada con ; ya listada (escrita a mano, como la dejaba add-unit hasta la 1.31.0; contra la 1.31.0 ya
    # la dejo K1, y no se lista dos veces: K3 mide el remove por SU motivo)
    src = mc.lee(DPR)
    if "U8 in '..\\x;y\\U8.pas'" not in src:
        src = re.sub(r'(\buses\s*\r?\n)', lambda m: m.group(1) + "  U8 in '..\\x;y\\U8.pas',\r\n", src, count=1)
        with open(DPR, 'w', encoding='utf-8-sig', newline='') as f:
            f.write(src)
    xml = mc.lee(DPROJ)
    if 'Include="..\\x;y\\U8.pas"' not in xml:
        xml = xml.replace('<ItemGroup>', '<ItemGroup>\r\n        <DCCReference Include="..\\x;y\\U8.pas"/>', 1)
        with open(DPROJ, 'w', encoding='utf-8-sig', newline='') as f:
            f.write(xml)
    check('fixture: el .dpr y el .dproj listan U8 por ..\\x;y\\U8.pas, una vez',
          mc.lee(DPR).count("U8 in '..\\x;y\\U8.pas'") == 1 and
          mc.lee(DPROJ).count('Include="..\\x;y\\U8.pas"') == 1, mc.lee(DPR)[:300])
    r = config(command='remove-unit', path='..\\x;y\\U8.pas')
    check('K3 (guarda) remove-unit de una entrada con ; ya listada la quita del .dpr y del .dproj (lo que se '
          'quita no pasa el juez del texto)',
          mc.abre(r, 'SN_UNIT_REMOVED_FMT') and "U8 in '" not in mc.lee(DPR) and 'x;y' not in mc.lee(DPROJ),
          r[:300])

    GRUPO = os.path.join(JAIL, 'Todo.groupproj')
    mc.escribe_grupo_vacio(GRUPO)
    g = open(GRUPO, 'rb').read()
    r = srv.call('delphi_config', {'project': GRUPO, 'command': 'add-project', 'path': 'x;y\\Tr.dproj'})
    check('K4 add-project con x;y\\Tr.dproj: CFG-016, el grupo intacto (1.31.0: entraba)',
          mc.abre(r, 'SR_CONFIG_PATH_CHARS') and igual(GRUPO, g), r[:300])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('el juez del texto de una ruta de delphi_config, B21 de la 1.29')
