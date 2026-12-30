# -*- coding: utf-8 -*-
"""E2E battery: EL GUARDIAN de la jaula, parametro a parametro.

La regla de la jaula vive en DOS preguntas (JaulaDenegada al leer, PathDenied al
escribir; desde la 1.7.4). Lo que
no esta centralizado es acordarse de llamarla: ~60 llamadas a mano repartidas
por una veintena de units, y nada obliga a una tool nueva -ni a un parametro
nuevo de una vieja- a pasar por ahi. Medido el 2026-09-21: de los cinco
parametros de "destino que elige quien llama", tres comprobaban y dos no, y con
el nodo de escritorio real eso dejo que una llamada escribiera una captura del
escritorio del operador FUERA de la jaula.

Esta bateria no arregla eso: lo VIGILA. Y tiene dos mitades, de las cuales la
segunda es la que de verdad importa:

  1. A cada parametro que sea una ruta LOCAL se le mete una ruta de fuera de
     la jaula y se exige el rechazo de la jaula.
  2. Se comprueba que NINGUN parametro del contrato vivo con pinta de ruta se
     haya quedado sin clasificar. Esta mitad no sabe probar un parametro que
     no conoce - pero sabe decir "esto parece una ruta y nadie lo ha mirado",
     y eso es lo que caza la tool que se escriba manana.

POR QUE UNA LISTA REVISADA Y NO UN REGEX: no todo lo que parece ruta lo es, y
equivocarse aqui es exigir un rechazo que seria un bug. Medido sobre el
contrato vivo (38 tools, 200 parametros):

  delphi_paserver exe      un fichero de la carpeta desplegada EN EL TARGET
  delphi_config   remotedir  carpeta EN EL TARGET
      -> son rutas, pero de OTRA maquina: nuestra jaula no aplica.
  delphi_search   pattern    una MASCARA de fichero

(la lista viva, cada una con su motivo, es EXCLUIDOS; delphi_adb_linux project y
delphi_git args, que estaban aqui, se retiraron el 22-sep y en la 1.19.0)

Usage:  python tests/python/test_round45.py [path-to-DelphiLspMcp.exe]
"""
import json
import os
import re
import shutil
import subprocess
import time
import mcp_cliente as mc
from mcp_cliente import check


BASE = mc.carpeta('round45')
EXEDIR = os.path.join(BASE, 'srv')
# El vault de mentira: sin VaultPath las cinco vault_* (el unico registro
# CONDICIONAL del repo) no salen en tools/list y G1 no las ve - asi
# quedaron sus 'path' sin clasificar hasta la auditoria del 21-sep.
VAULT = os.path.join(BASE, 'vault')
os.makedirs(VAULT, exist_ok=True)
JAIL = os.path.join(BASE, 'jail')
# FUERA de la jaula y FUERA de la zona de biblioteca (leer la RTL SI es
# legitimo, asi que un path de Embarcadero no valdria de prueba). Y dentro
# del arbol de la bateria, que no se deja nada en la maquina.
FUERA = os.path.join(BASE, 'ajeno')
for d in (EXEDIR, JAIL, FUERA):
    os.makedirs(d, exist_ok=True)
EXE = mc.copia_exe(EXEDIR)
NODO_SRC = mc.binario_del_nodo('McpDesktopNode.exe')
if os.path.isfile(NODO_SRC):
    mc.nodo_junto(EXEDIR, ('McpDesktopNode.exe',))

# Ficheros de verdad ahi fuera: un rechazo tiene que ser POR LA JAULA, no por
# "no existe". Si el fichero no estuviera, media bateria mediria otra cosa.
AJENO_PAS = os.path.join(FUERA, 'Ajena.pas')
open(AJENO_PAS, 'w', newline='\r\n').write(
    'unit Ajena;\n\ninterface\n\nimplementation\n\nend.\n')
AJENO_DPROJ = os.path.join(FUERA, 'Ajeno.dproj')
open(AJENO_DPROJ, 'w', newline='\r\n').write(
    '<?xml version="1.0" encoding="utf-8"?>\n<Project><PropertyGroup>'
    '<MainSource>Ajeno.dpr</MainSource></PropertyGroup></Project>\n')
open(os.path.join(FUERA, 'Ajeno.dpr'), 'w', newline='\r\n').write(
    'program Ajeno;\nbegin\nend.\n')
AJENO_DFM = os.path.join(FUERA, 'Ajena.dfm')
open(AJENO_DFM, 'w', newline='\r\n').write('object Form1: TForm1\nend\n')
AJENO_EXE = os.path.join(FUERA, 'ajeno.exe')
open(AJENO_EXE, 'wb').write(b'MZ')
# Y uno DENTRO, para poder probar "workdir" sin que el "path" falle antes.
open(os.path.join(JAIL, 'propio.exe'), 'wb').write(b'MZ')
# ...y una form DENTRO para preview: el path pasa y la negativa es la de out/style
PROPIO_DFM = os.path.join(JAIL, 'Propia.dfm')
open(PROPIO_DFM, 'w', newline='\r\n').write('object Form1: TForm1\nend\n')
# ...y una FMX DENTRO para lint styles= (1.29, C3): en un .dfm la negativa es la de VCL (DSGN-193), no la de styles
PROPIO_FMX = os.path.join(JAIL, 'Propia.fmx')
open(PROPIO_FMX, 'w', newline='\r\n').write('object Form1: TForm1\nend\n')
# ...y un proyecto DENTRO para que la negativa de 'paths' sea la de paths (1.21.4)
PROPIO_DPROJ = os.path.join(JAIL, 'Propio.dproj')
open(PROPIO_DPROJ, 'w', newline='\r\n').write(
    '<?xml version="1.0" encoding="utf-8"?>\n<Project><PropertyGroup>'
    '<MainSource>Propio.dpr</MainSource></PropertyGroup></Project>\n')
open(os.path.join(JAIL, 'Propio.dpr'), 'w', newline='\r\n').write('program Propio;\nbegin\nend.\n')
AJENO_TXT = os.path.join(FUERA, 'ajeno.txt')
open(AJENO_TXT, 'w').write('hola\n')
AJENO_STYLE = os.path.join(FUERA, 'ajeno.style')
open(AJENO_STYLE, 'w').write('object TStyleContainer\nend\n')
AJENO_PNG = os.path.join(FUERA, 'ajena.png')
AJENO_ZIP = os.path.join(FUERA, 'ajeno.zip')
AJENO_APK = os.path.join(FUERA, 'ajena.apk')
open(AJENO_APK, 'wb').write(b'PK\x03\x04')

DEV = '127.0.0.1:5555'

# ---------------------------------------------------------------------------
# LA LISTA CLASIFICADA. Cada entrada: (tool, parametro, argumentos completos).
# Los argumentos llevan lo OBLIGATORIO de esa tool ademas del parametro que se
# prueba, porque si falta algo obligatorio el rechazo que llega es otro y la
# comprobacion mediria el orden de dos negativas (me paso el 2026-09-21).
# ---------------------------------------------------------------------------
PROBAR = [
    ('delphi_read', 'path', {'path': AJENO_PAS}),
    ('delphi_symbols', 'path', {'path': AJENO_PAS}),
    ('delphi_definition', 'path', {'path': AJENO_PAS, 'line': 0, 'character': 5}),
    ('delphi_hover', 'path', {'path': AJENO_PAS, 'line': 0, 'character': 5}),
    ('delphi_completion', 'path', {'path': AJENO_PAS, 'line': 0, 'character': 5}),
    ('delphi_signature', 'path', {'path': AJENO_PAS, 'line': 0, 'character': 5}),
    ('delphi_references', 'path', {'path': AJENO_PAS, 'line': 0, 'character': 5}),
    ('delphi_rename_symbol', 'path', {'path': AJENO_PAS, 'line': 0,
                                      'character': 5, 'newname': 'Otra'}),
    ('delphi_diagnostics', 'path', {'path': AJENO_PAS}),
    ('delphi_edit', 'path', {'path': AJENO_PAS, 'old': 'unit Ajena;',
                             'new': 'unit Ajena2;'}),
    ('delphi_textedit', 'path', {'path': AJENO_TXT, 'old': 'hola',
                                 'new': 'adios'}),
    ('delphi_search', 'root', {'root': FUERA, 'query': 'unit'}),
    ('delphi_list', 'root', {'root': FUERA}),
    ('delphi_projects', 'root', {'root': FUERA}),
    ('delphi_fetch', 'path', {'path': AJENO_TXT}),
    ('delphi_upload', 'path', {'path': os.path.join(FUERA, 'subido.txt'),
                               'offset': 0, 'chunkbase64': 'aG9sYQ=='}),
    ('delphi_delete', 'path', {'path': AJENO_TXT}),
    ('delphi_move', 'path', {'path': AJENO_TXT,
                             'dest': os.path.join(JAIL, 'movido.txt')}),
    ('delphi_move', 'dest', {'path': os.path.join(JAIL, 'x.txt'),
                             'dest': os.path.join(FUERA, 'movido.txt')}),
    ('delphi_package', 'dir', {'dir': FUERA}),
    ('delphi_package', 'outfile', {'dir': JAIL, 'outfile': AJENO_ZIP}),
    ('delphi_build', 'project', {'project': AJENO_DPROJ}),
    # 1.29.3 (B): el FICHERO del log entero, con un proyecto de DENTRO: la
    # negativa tiene que ser la de out, no la de project
    ('delphi_build', 'out', {'project': PROPIO_DPROJ, 'out': AJENO_TXT}),
    ('delphi_config', 'project', {'project': AJENO_DPROJ, 'command': 'view'}),
    # 1.21.4: una LISTA de carpetas; el suelo mira cada una, como paths de delphi_git
    ('delphi_config', 'paths', {'project': PROPIO_DPROJ, 'command': 'add-searchpath', 'paths': [FUERA]}),
    ('delphi_create', 'dir', {'kind': 'project-console', 'name': 'Nuevo',
                              'dir': FUERA}),
    ('delphi_create', 'project', {'kind': 'unit', 'name': 'UNueva',
                                  'project': AJENO_DPROJ}),
    ('delphi_designer', 'path', {'command': 'tree', 'path': AJENO_DFM}),
    ('delphi_styles', 'path', {'command': 'view', 'path': AJENO_STYLE}),
    ('delphi_designer', 'out', {'command': 'preview', 'path': PROPIO_DFM, 'out': AJENO_PNG}),
    ('delphi_designer', 'style', {'command': 'preview', 'path': PROPIO_DFM, 'style': AJENO_STYLE}),
    ('delphi_designer', 'styles', {'command': 'lint', 'path': PROPIO_FMX, 'styles': AJENO_STYLE}),
    ('delphi_git', 'repo', {'repo': FUERA, 'command': 'status'}),
    # 1.19.0: una LISTA de rutas; el suelo mira cada una (CadenasDeValor)
    ('delphi_git', 'paths', {'repo': JAIL, 'command': 'add', 'paths': [AJENO_TXT]}),
    ('delphi_git', 'path', {'repo': JAIL, 'command': 'worktree', 'action': 'add',
                            'path': os.path.join(FUERA, 'wt'), 'ref': 'v1'}),
    ('delphi_test', 'path', {'command': 'discover', 'path': FUERA}),
    ('delphi_test', 'project', {'command': 'run', 'project': AJENO_DPROJ}),
    ('delphi_desktop', 'out', {'command': 'screenshot', 'out': FUERA}),
    ('delphi_adb', 'out', {'command': 'screenshot', 'device': DEV,
                           'out': AJENO_PNG}),
    ('delphi_adb', 'apk', {'command': 'install', 'device': DEV,
                           'apk': AJENO_APK}),
    # 1.29: el FICHERO donde se guarda el cuerpo de una respuesta
    ('delphi_api', 'out', {'command': 'request', 'api': 'r45-sin-proyecto/x', 'out': AJENO_PNG}),
    # LA PRUEBA DE QUE EL SUELO DE LA PUERTA VIVE (v1.0.14). Dentro de la
    # tool el rechazo del profile llega ANTES que el PathDenied de project,
    # asi que sin un PAServer vivo esta sonda era imposible. El suelo
    # (ArgPathOutsideDenied, que lee [RutaDelServidor]) muerde en la puerta,
    # antes que la tool: si esto contesta JAULA, es el suelo quien contesta.
    # 1.0.16: delphi_desktop ES la tool (el alias delphi_adb_linux ya no
    # existe), asi que su project es la sonda.
    ('delphi_desktop', 'project', {'command': 'screenshot', 'profile': 'x',
                                   'project': AJENO_DPROJ}),
    # OJO: en delphi_paserver el perfil se llama "name", no "profile". Un
    # parametro inventado contesta "Unknown parameter" y la comprobacion
    # mediria eso en vez de la jaula.
    ('delphi_paserver', 'project', {'command': 'remote-run',
                                    'project': AJENO_DPROJ, 'name': 'x'}),
    # 1.29.1: el FICHERO donde va entera la salida (RUN-028), con un proyecto de
    # DENTRO: la negativa tiene que ser la de out, no la de project
    ('delphi_paserver', 'out', {'command': 'remote-run', 'name': 'x',
                                'project': os.path.join(JAIL, 'Propio.dpr'), 'out': AJENO_TXT}),
]

# NO son rutas locales. Cada exclusion lleva SU MOTIVO: una exclusion sin
# motivo escrito es por donde se cuela la siguiente.
EXCLUIDOS = {
    ('delphi_paserver', 'exe'): 'fichero de la carpeta desplegada EN EL TARGET',
    ('delphi_paserver', 'job'): 'el jobId que dio remote-run (su texto nombra el .dproj de project): '
        'compone un fichero local (<job>.out en Lsp.RemoteRun) y lo guarda JobIdValido, hex y guiones; '
        'lo prueba test_remoterun',
    ('delphi_move', 'copy'): 'booleano (copiar en vez de mover); la ruta es path/dest, probados arriba',
    ('delphi_api', 'headers'): 'las cabeceras del agente, pares nombre/valor; el "path" de su descripcion es '
        'la ruta HTTP que reescribe X-Original-URL (CH5 de la 1.29), no un fichero',
    ('delphi_desktop', 'inline'): 'booleano (imagen en la respuesta o fichero); la ruta es out, probada aparte',
    ('delphi_adb', 'inline'): 'idem delphi_desktop: la entrega de la captura (Lsp.InlineImages)',
    ('delphi_designer', 'inline'): 'idem: la entrega del PNG de preview; la ruta es out, probada arriba',
    ('delphi_designer', 'state'): 'estado de vista Componente.Propiedad=Valor (su "file" es "never written '
        'to the file"); viaja al renderizador como un valor, comillas negadas (DSGN-065)',
    ('delphi_designer', 'index'): 'entero: la posicion del componente entre sus hermanos (3.11; su '
        'descripcion habla del orden del FICHERO); lo prueba test_designer_orden',
    ('delphi_config', 'remotedir'): 'carpeta EN EL TARGET, no de esta maquina',
    ('delphi_edit', 'adduses'): 'NOMBRES de unidad (System.SysUtils;UCustomer), no rutas: su descripcion '
        'dice que en un .dpr van "no path" (11.6 de la 1.18.0, 3822d39); lo prueba test_delphi_patch',
    ('delphi_search', 'pattern'): 'mascara de fichero, no una ruta',
    ('delphi_search', 'exclude'): 'mascara de fichero, no una ruta (V44)',
    ('delphi_changeset', 'ops'): 'lista de operaciones: cada una vuelve a entrar por ToolCallDenied con su path y su dest '
        '(V41); lo prueba test_capacidades_125',
    ('delphi_list', 'pattern'): 'mascara de fichero, no una ruta',
    ('delphi_list', 'sizes'): 'booleano (dirs=true con el tamano de cada subcarpeta); la ruta es root',
    ('delphi_list', 'hash'): 'booleano (el sha256 de cada fichero); la ruta es root',
    ('delphi_build', 'files'): 'mascaras de NOMBRE de fichero (UMain.pas;*.Maestro*.pas), no rutas: las lee '
        'MascarasDelPatron, que niega una carpeta (WS-005); filtra los avisos por el fichero que nombran '
        '(informes de Fable, 1.30); lo prueba test_informes_fable_130',
    ('delphi_config', 'output'): 'nombre relativo de carpeta de salida; vetado aparte',
    ('delphi_config', 'path'): 'search path: puede apuntar a la zona de biblioteca, que es legitima',
    ('delphi_styles', 'project'): 'acepta carpeta o .dproj; cubierto por test_styles',
    ('delphi_styles', 'child'): 'ruta DENTRO de un estilo, no del disco',
    ('delphi_changeset', 'path'): 'necesita el id de un begin: lo mide G2b',
    ('delphi_changeset', 'dest'):
        'idem G2b, y FUERA de la jaula (la excusa vieja apuntaba a '
        'test_changeset, que solo usa rutas de dentro - auditoria 21-sep)',
    # Las vault_* existen porque el settings declara VaultPath: sus rutas
    # son RELATIVAS al vault y las vigila la guarda del vault, no la jaula.
    ('vault_read', 'path'): 'ruta RELATIVA al vault; guarda propia',
    ('vault_append', 'path'): 'idem vault',
    ('vault_create', 'path'): 'idem vault',
    ('vault_patch', 'path'): 'idem vault',
    ('vault_search', 'target'): 'nota/carpeta RELATIVA al vault; guarda propia',
    ('vault_search', 'subfolder'): 'idem vault',
    ('vault_search', 'pattern'): 'mascara de nombre de nota, no una ruta',
    ('vault_append', 'anchor'): 'texto ancla DENTRO de la nota, no una ruta',
    ('vault_patch', 'old_text'): 'texto a sustituir en la nota, no una ruta',
}

TOK = 'r45'
PORT = mc.puerto_libre()
# TODOS los interruptores encendidos: lo que se mide es la jaula, y un "esta
# tool esta apagada" contestaria antes y la comprobacion no mediria nada.
open(os.path.join(EXEDIR, 'settings.ini'), 'w').write('\n'.join([
    '[Server]', 'BindIP=127.0.0.1', '',
    '[Workspace.R45]', 'Token=%s' % TOK, 'Roots=%s' % JAIL,
    'AllowRemoteRun=1', 'AllowTests=1',
    # por su RUTA: desde la 1.22.2 un nombre a secas no autoriza (RUN-022)
    'RemoteRunProjects=%s' % AJENO_DPROJ, 'DesktopAllowedHosts=*',
    'AdbAllowedDevices=%s' % DEV,
    # delphi_db (1.29) se anuncia solo donde se nombra un proyecto de bases
    'DbAllowedProjects=r45-sin-proyecto',
    # ...y delphi_api, donde se nombra uno de APIs
    'ApiAllowedProjects=r45-sin-proyecto',
    # el vault tambien de escritura: tools/list no anuncia las de escritura de
    # un vault de solo lectura (6-oct-2026) y el descubridor no las veria
    'VaultPath=%s' % VAULT, 'VaultReadOnly=0', '',
]))

proc = mc.lanza_http(EXE, PORT, mc.entorno())
cli = mc.Http(PORT, TOK, t=180)
cli.session('r45')
call = cli.call


# La negativa de la JAULA, no una cualquiera: casi todas son DENIED y dar
# por buena otra seria justo el fallo que esto vigila. Se reconoce por la
# constante del catalogo (mc.es), no por su frase: la frase se traduce.
JAULA = 'SR_JAIL_FMT'

# Pista de que la descripcion de un parametro habla de una ruta. Solo se usa
# para DESCUBRIR, nunca para decidir: lo que decide es la lista de arriba.
PISTA = re.compile(r'(?i)\b(ruta|path|carpeta|directorio|directory|folder|'
                   r'fichero|file|absolut|\.dproj|\.pas|\.apk|\.exe)')
# Parametros cuya descripcion menciona ficheros de pasada (una mascara, un
# numero de lineas, un modo) y que no son rutas ni de lejos. Aparte de
# EXCLUIDOS porque aqui no hay nada que razonar: es ruido del descubridor.
RUIDO = {'lines', 'maxbytes', 'command', 'kind', 'mode', 'platform', 'sdk',
         'section', 'version', 'filter', 'prop', 'value', 'framework',
         'create', 'dirs', 'includetrash', 'purge', 'restore', 'toline',
         'atline', 'old', 'new', 'content', 'edits', 'chunkbase64',
         'sha256', 'title', 'agent', 'profile', 'name', 'newname',
         'message', 'args', 'query', 'text', 'code', 'x', 'y', 'line',
         'character', 'verbosity', 'config', 'target', 'deviceid',
         'device', 'out_', 'offset', 'maxresults', 'wholeword', 'limit',
         'linecount', 'subfolder', 'from', 'to'}

try:
    # ------------------------------------------------------------------ G1
    # LA MITAD QUE VIGILA, y la que caza la tool que se escriba manana: todo
    # parametro del contrato VIVO con pinta de ruta tiene que estar
    # clasificado - probado o excluido CON MOTIVO. Uno nuevo no se sabe
    # probar, pero si se sabe decir que nadie lo ha mirado.
    r = cli.request('tools/list')
    tools = r['result']['tools']
    probados = {(t, p) for t, p, _ in PROBAR}
    sin_clasificar = []
    for t in tools:
        props = (t.get('inputSchema') or {}).get('properties') or {}
        for p, meta in props.items():
            if p.lower() in RUIDO:
                continue
            if not PISTA.search(meta.get('description') or ''):
                continue
            if (t['name'], p) in probados or (t['name'], p) in EXCLUIDOS:
                continue
            sin_clasificar.append('%s.%s' % (t['name'], p))
    check('G1 ningun parametro con pinta de ruta se queda sin clasificar',
          not sin_clasificar,
          'sin clasificar: %s  (anadelo a PROBAR o a EXCLUIDOS con su motivo)'
          % sorted(sin_clasificar))
    # el contrato ENTERO (con las vault_*, que solo se registran con VaultPath) con los interruptores
    # y el vault de escritura encendidos: las tools del manifiesto generado del tools/list vivo
    # (docs/CAPABILITIES.json), no un numero (decia >= 42 a mano: una tool que desapareciese y otra
    # que llegase pasaban). Con >=30, un recorte de ocho tools pasaba callado y el descubridor
    # perdia justo a las de registro condicional (auditoria 21-sep).
    nombres = sorted(t['name'] for t in tools)
    contrato = sorted(mc.capacidades()['toolNames'])
    check('G1b ...y la lista mira el contrato VIVO entero (las %d tools de CAPABILITIES.json)' % len(contrato),
          len(contrato) > 0 and nombres == contrato,
          (sorted(set(contrato) - set(nombres)), sorted(set(nombres) - set(contrato))))

    # ------------------------------------------------------------------ G2
    # Y ahora, una por una. Cada fallo aqui es un parametro por el que se
    # escribe o se lee fuera del workspace.
    fugas = []
    for tool, par, args in PROBAR:
        try:
            t = call(tool, args)
        except Exception as ex:
            t = 'EXCEPCION %s' % ex
        if not mc.es(t, JAULA):
            fugas.append('%s.%s -> %s' % (tool, par, t[:110].replace('\n', ' ')))
    check('G2 los %d parametros de ruta rechazan una ruta de fuera'
          % len(PROBAR), not fugas, ' | '.join(fugas[:4]))
    if fugas:
        print()
        for f in fugas:
            print('    FUGA:', f)
        print()

    # ------------------------------------------------------------------ G4
    # (retirado, 4-nov-2026) El suelo es una capa REDUNDANTE y por eso publica
    # cuantos parametros vigila (jailedParams). G4 lo comparaba con un numero
    # a mano (44, subido a mano ocho veces desde la 1.0.16); test_jaula_generica
    # J0 mide LO MISMO contra el fuente: los pares [RutaDelServidor] que lee de
    # src (la marca, la herencia de las clases *Params y el registro) frente al
    # jailedParams del servidor. Un suelo vacio o una marca de mas o de menos
    # sale alli, sin numero que mantener.

    # ----------------------------------------------------------------- G2b
    # Los dos parametros de delphi_changeset que la tabla no puede sondar
    # (stage necesita el id de un begin). Su exclusion decia "cubierto por
    # test_changeset" y era FALSO: aquella bateria solo usa rutas de
    # DENTRO - se podia borrar el PathDenied del stage con la suite en
    # verde (auditoria 21-sep). El stage valida en el momento: dos llamadas.
    rb = call('delphi_changeset', {'command': 'begin'})
    # el id por su FORMA (hhnnss-secuencia-secreto), no por la palabra que lo
    # precede en la frase
    cid = mc.id_changeset(rb)
    check('G2b begin da un changeset para sondar', bool(cid), rb[:150])
    if cid:
        t = call('delphi_changeset', {'command': 'stage', 'id': cid,
                                      'kind': 'edit', 'path': AJENO_PAS,
                                      'old': 'unit Ajena;', 'new': 'unit A2;'})
        check('G2b delphi_changeset.path rechaza la ruta de fuera',
              mc.es(t, JAULA), t[:150])
        t = call('delphi_changeset', {'command': 'stage', 'id': cid,
                                      'kind': 'move',
                                      'path': os.path.join(JAIL, 'Propia.pas'),
                                      'dest': os.path.join(FUERA, 'robada.pas')})
        check('G2b delphi_changeset.dest rechaza el destino de fuera',
              mc.es(t, JAULA), t[:150])

    # ------------------------------------------------------------------ G3
    # El otro lado, sin el cual esto no vale: la misma llamada DENTRO de la
    # jaula no puede morir por la ruta. Un guardian que cierra de mas hace
    # mas dano que el agujero.
    dentro = os.path.join(JAIL, 'Propia.pas')
    open(dentro, 'w', newline='\r\n').write(
        'unit Propia;\n\ninterface\n\nimplementation\n\nend.\n')
    d1 = call('delphi_read', {'path': dentro})
    d2 = call('delphi_list', {'root': JAIL})
    check('G3 lo de DENTRO de la jaula sigue pasando',
          not mc.es(d1, JAULA) and not mc.es(d2, JAULA) and not mc.fallo(d1) and not mc.fallo(d2),
          (d1 + ' | ' + d2)[:240])

    # ------------------------------------------------------------------ G5
    # El demonio de adb tiene que sobrevivir a la llamada: nacia dentro del
    # job de la llamada y moria con ella, y una conexion wifi se perdia entre
    # un connect y el devices siguiente (medido 2026-09-23 con un movil).
    # Sin dispositivo aqui, lo que se mide es el demonio: vivo tras la llamada.
    # En un puerto SUYO, donde no hay ninguno: en el de las baterias podia vivir
    # ya el de otra, y entonces no media nada
    puerto_adb = mc.puerto_libre()
    con_adb = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_ADB_DEVICES': DEV,
                                        'ANDROID_ADB_SERVER_PORT': str(puerto_adb)}), nombre='r45-adb', t=60)
    try:
        a = con_adb.call('delphi_adb', {'command': 'devices'})
        check('G5 el demonio adb.exe sobrevive a la llamada (fuera del job)',
              '"devices"' in a and mc.adb_vivo(puerto_adb), a[:200])
    finally:
        con_adb.cierra()
        mc.adb_para(puerto_adb)
finally:
    try:
        proc.kill()
    except Exception:
        pass
    time.sleep(0.5)
    mc.borra(BASE)

mc.fin('test_round45')
