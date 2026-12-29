"""E2E battery for 1.33 - a tool that takes a PROJECT names the projects it finds where the agent pointed.

Measured in the description bench (9-dic-2026, qwen4-35b-a3b-nvfp4): given "<root>\\Facturas", the model passed the
FOLDER as delphi_config's project 22 times and got LSP-016 "use delphi_list"; it then spent 2 to 3 of its turns
finding Facturas.dproj. And 11 times it passed "<root>\\Facturas.dproj", which does not exist, with the project in
"<root>\\Facturas\\". Lsp.Guard.CarpetaEnVezDeFichero / NoEsFichero take now the extensions the tool asks for: the
LSP-016 of a folder names those files in it, and the "does not exist" of <dir>\\X.ext names them in <dir>\\X.
delphi_config asks for PROJECT_EXTS (.dproj, .groupproj), delphi_build and delphi_paserver for .dproj (the last
one is measured in test_remoterun, where its profile lives).

  C1 config view of the project's FOLDER: LSP-016 INVALID_PARAM names its .dproj and its .groupproj (srvX:)
  C2 build of the FOLDER: LSP-016 names the .dproj, not the .groupproj (build does not take one)
  C3 config view of <root>\\Facturas.dproj (missing): CFG-094 NOT_FOUND + "in the folder of that name" + the .dproj
  C4 build of <root>\\Facturas.dproj (missing): its NOT_FOUND + the same note
  C5 control: config of a folder with no project says LSP-016 as before (delphi_list), naming nothing
  C6 control: delphi_read of the project's folder keeps its LSP-016 (it does not take a project)
  C7 control: a missing .dproj with no folder of that name says NOT_FOUND alone, as before
  C8 delphi_styles view of a FOLDER with styles: STYLE-002 names its .style files and sends the folder to build
     for what an app embeds (same bench: "build the embedded version" of a folder, view on it, STYLE-002, never
     build; with "lint and build take the folder" the model chose lint)
  C9 control: view of a folder with no styles keeps its STYLE-002
  C12 add-unit and delphi_create kind=unit with the FOLDER as project: LSP-016 names its .dproj too - the naming
      reached only build, config and remote-run (D12 of the 1.33 reviewers; RED against the build of 10-dec 14:12)
  C11 that note names only what lint and build take: not the .bin.style build writes next to a style, nor a binary
      .style (D3 of the 1.33 reviewers; RED against the build of 10-dec 14:12)
  C10 delphi_help tasks says how a project is renamed: save-as, then delete the old (same bench: 0 of 5; the
     model read that table and found nothing)

Usage:  python tests/python/test_carpeta_proyecto_133.py [path-to-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('carpeta_proyecto_133')
EXE = mc.copia_exe(BASE)
RAIZ = os.path.join(BASE, 'raiz')
FACT = os.path.join(RAIZ, 'Facturas')
VACIA = os.path.join(RAIZ, 'Vacia')
for d in (FACT, VACIA):
    os.makedirs(d)
for nombre, txt in (('Facturas.dproj', '<Project/>'), ('Facturas.dpr', 'program Facturas;\nbegin\nend.\n'),
                    ('Grupo.groupproj', '<Project/>'), ('notas.txt', 'x')):
    with open(os.path.join(FACT, nombre), 'w', encoding='utf-8') as f:
        f.write(txt)
with open(os.path.join(VACIA, 'leeme.txt'), 'w', encoding='utf-8') as f:
    f.write('x')
ESTILOS = os.path.join(RAIZ, 'Styles')
os.makedirs(ESTILOS)
for nombre in ('Claro.style', 'Oscuro.style', 'leeme.txt'):
    with open(os.path.join(ESTILOS, nombre), 'w', encoding='utf-8') as f:
        f.write('object TStyleBook\nend\n' if nombre.endswith('.style') else 'x')
# lo que lint y build NO toman: el .bin.style que build deja al lado y uno binario (firma FMX_STYLE)
open(os.path.join(ESTILOS, 'Claro.bin.style'), 'wb').write(b'FMX_STYLE 2.5\x00\x01\x02')
open(os.path.join(ESTILOS, 'Binario.style'), 'wb').write(b'FMX_STYLE 2.5\x00\x01\x02')

# lo que distingue el LSP-016 que nombra del de siempre (mismo codigo): su texto del catalogo
# los dos FRAGMENTOS (sin etiqueta: el mensaje es el LSP-016 o el NOT_FOUND de siempre, test_catalogo C3)
EN_ELLA = mc.trozo_de_formato('SF_LSP_IS_FOLDER_EN_ELLA_FMT', 0).strip()       # 'In it:'
EN_SU_CARPETA = mc.trozo_de_formato('SF_NO_EXISTE_EN_SU_CARPETA_FMT', 0).strip()  # 'In the folder of that name:'
real = RAIZ[:2]  # la letra de verdad: no puede salir

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ}), nombre='carpeta-proyecto', t=180)
try:
    r = srv.call('delphi_config', {'command': 'view', 'project': FACT})
    check('C1 config de la CARPETA del proyecto: LSP-016 INVALID_PARAM que nombra su .dproj y su .groupproj',
          mc.abre(r, 'SR_LSP_IS_FOLDER_FMT') and mc.resultado(r) == 'INVALID_PARAM' and EN_ELLA in r and
          'Facturas.dproj' in r and 'Grupo.groupproj' in r and 'notas.txt' not in r and 'Facturas.dpr,' not in r,
          r[:400])
    check('C1 ...con las rutas como las ve el agente (srvX:), nunca la letra real',
          'srv' in r and (real + '\\') not in r, r[:400])

    unidad = os.path.join(RAIZ, 'UNueva133.pas')
    with open(unidad, 'w', encoding='utf-8') as f:
        f.write('unit UNueva133;\ninterface\nimplementation\nend.\n')
    for etiqueta, tool, args in (('add-unit', 'delphi_config', {'command': 'add-unit', 'project': FACT, 'path': unidad}),
                                 ('create unit', 'delphi_create', {'kind': 'unit', 'name': 'UOtra133', 'project': FACT})):
        r = srv.call(tool, args)
        check('C12 %s con la CARPETA como proyecto: LSP-016 nombra su .dproj (ROJO contra el build de las 14:12)'
              % etiqueta, mc.abre(r, 'SR_LSP_IS_FOLDER_FMT') and EN_ELLA in r and 'Facturas.dproj' in r, r[:400])

    r = srv.call('delphi_build', {'project': FACT, 'platform': 'Win64'})
    check('C2 build de la CARPETA: LSP-016 nombra el .dproj y no el .groupproj (build no lo toma)',
          mc.abre(r, 'SR_LSP_IS_FOLDER_FMT') and mc.resultado(r) == 'INVALID_PARAM' and EN_ELLA in r and
          'Facturas.dproj' in r and 'Grupo.groupproj' not in r, r[:400])

    r = srv.call('delphi_config', {'command': 'view', 'project': os.path.join(RAIZ, 'Facturas.dproj')})
    check('C3 config de <raiz>\\Facturas.dproj, que no existe: CFG-094 NOT_FOUND + "en la carpeta de ese nombre"',
          mc.abre(r, 'SR_CFG_NO_EXISTE_PROYECTO_FMT') and mc.resultado(r) == 'NOT_FOUND' and EN_SU_CARPETA in r and
          'Facturas\\Facturas.dproj' in r, r[:400])

    r = srv.call('delphi_build', {'project': os.path.join(RAIZ, 'Facturas.dproj'), 'platform': 'Win64'})
    check('C4 build de <raiz>\\Facturas.dproj, que no existe: su NOT_FOUND + la misma nota',
          mc.abre(r, 'SR_BUILD_DPROJ_NO_EXISTE_FMT') and mc.resultado(r) == 'NOT_FOUND' and EN_SU_CARPETA in r and
          'Facturas\\Facturas.dproj' in r, r[:400])

    r = srv.call('delphi_config', {'command': 'view', 'project': VACIA})
    check('C5 control: config de una carpeta SIN proyecto dice el LSP-016 de siempre (delphi_list), sin nombrar',
          mc.abre(r, 'SR_LSP_IS_FOLDER_FMT') and 'delphi_list' in r and EN_ELLA not in r and 'leeme' not in r,
          r[:400])

    r = srv.call('delphi_read', {'path': FACT})
    check('C6 control: delphi_read de la carpeta del proyecto: el LSP-016 de siempre (no pide un proyecto)',
          mc.abre(r, 'SR_LSP_IS_FOLDER_FMT') and 'delphi_list' in r and EN_ELLA not in r and
          'Facturas.dproj' not in r, r[:400])
    # A5 del revisor del paisaje de la 1.35: delphi_read componia a mano "es carpeta o no existe" fuera de
    # NoEsFichero (unificado). MEDIDO: la teoria de que un fichero con BARRA FINAL decia "no existe" no se
    # alcanza por la tool - la puerta de la entrada ya lo niega con la barra final (verde tambien contra
    # 78a0b9d2): esto es una GUARDA de que lo siga diciendo, no una roja
    r = srv.call('delphi_read', {'path': os.path.join(FACT, 'Facturas.dproj') + '\\'})
    check('C6b (guarda) delphi_read de un fichero con barra final: la negativa de la barra final, no "no existe"',
          mc.es(r, 'SR_GUARD_BARRA_FINAL_FMT') and not mc.es(r, 'SR_LSP_NO_FILE_FMT'), r[:400])

    r = srv.call('delphi_config', {'command': 'view', 'project': os.path.join(RAIZ, 'NoHay.dproj')})
    check('C7 control: un .dproj que no esta y sin carpeta de ese nombre: NOT_FOUND a secas, como antes',
          mc.abre(r, 'SR_CFG_NO_EXISTE_PROYECTO_FMT') and EN_SU_CARPETA not in r
          and mc.trozo_de_formato('SF_GRUPO_COMO_NACE', 0).strip()[:40] not in r, r[:400])
    # (1.38) un GRUPO que no esta, al anadirle un proyecto: CFG-094 lo trataba como un proyecto mal escrito, y los dos
    # tests de cliente tardaron seis llamadas en tener un grupo. Dice como nace uno (ROJO en la r14)
    r = srv.call('delphi_config', {'command': 'add-project', 'project': os.path.join(RAIZ, 'NoHay.groupproj'),
                                   'path': os.path.join(FACT, 'Facturas.dproj')})
    check('C7b add-project sobre un .groupproj que no esta: CFG-094 NOT_FOUND, y como nace un grupo',
          mc.abre(r, 'SR_CFG_NO_EXISTE_PROYECTO_FMT') and mc.resultado(r) == 'NOT_FOUND'
          and mc.trozo_de_formato('SF_GRUPO_COMO_NACE', 0).strip() in r and not os.path.exists(os.path.join(RAIZ, 'NoHay.groupproj')), r[:600])

    r = srv.call('delphi_styles', {'command': 'view', 'path': ESTILOS})
    check('C8 styles view de una CARPETA con estilos: STYLE-002 los nombra y manda la carpeta a build (lo que se incrusta)',
          mc.abre(r, 'SR_STYLES_NEED_FILE') and mc.resultado(r) == 'INVALID_PARAM' and
          'Claro.style' in r and 'Oscuro.style' in r and 'leeme' not in r and 'goes to build' in r and
          '.bin.style' in r, r[:400])
    check('C11 la nota nombra solo lo que toman lint y build: ni Claro.bin.style ni Binario.style (ROJO contra el '
          'build de las 14:12)', 'Claro.bin.style' not in r and 'Binario.style' not in r, r[:400])
    r = srv.call('delphi_styles', {'command': 'view', 'path': VACIA})
    check('C9 control: styles view de una carpeta SIN estilos: el STYLE-002 de siempre',
          mc.abre(r, 'SR_STYLES_NEED_FILE') and 'goes to build' not in r, r[:400])

    r = srv.call('delphi_help', {'command': 'tasks'})
    check('C10 delphi_help tasks dice como se renombra un proyecto: save-as y borrar los viejos',
          'rename a project' in r and 'save-as' in r and 'delphi_delete the old' in r, r[:200])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('a tool that takes a project names the projects where the agent pointed 1.33')
