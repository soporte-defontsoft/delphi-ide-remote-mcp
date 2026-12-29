# -*- coding: utf-8 -*-
"""E2E battery: los LUGARES por su alias 8.3, y lo que se pisa o se borra
ENTERO (sexta revision, 28-sep-2026).

A1  la raiz de OTRO workspace anidada en la mia, por su alias corto: no se
    borra (se borraba y se purgaba para siempre); y al reves, declarada en
    8.3 y nombrada larga
A2  una carpeta que CONTIENE un ReadOnlyPaths, por su alias: no se borra
A3  el vault dentro de la raiz, por su alias: ni se edita ni se borra
A4  borrar una unit por su alias 8.3: como un operador, el .dpr queda igual, y
    la nota (FILE-046) nombra su proyecto por la ruta larga igual que si se
    hubiera nombrado larga (antes de V19 la sacaba; el .dpr seguia listandola
    por el alias: F1026 en el build)
A34 un proyecto de un ReadOnlyPaths DENTRO de la raiz que lista una unit mia:
    borrarla o moverla lo nombra en la nota (FILE-046, MOVE-023) y no lo toca;
    el paseo de la nota baja tambien por lo que solo se lee
B1  changeset delete tras dos ediciones del dia: la papelera guarda lo
    ULTIMO (la copia diaria era la de la manana)
B2  upload sobre un fichero editado hoy: la copia sellada es la de antes
    de la subida
A6  vault_read cuenta las lineas como delphi_read (sin la fantasma)
A7  un clone que falla no borra una carpeta vacia que ya estaba; uno
    rechazado no deja la suya
A8  una ruta en 8.3 con punto final o ::$DATA: la negativa de la anomalia,
    y nada creado (alargarla le quitaba el punto y creaba "$DATA")
A9  el vault de OTRO workspace, anidado en esta raiz: ni se edita ni se
    borra con este token (solo se miraba el vault del activo)
A11 las tools vault_* por el alias 8.3: el fichero de gobierno y la
    carpeta excluida siguen siendolo
A12 copy=true y delphi_package de una carpeta con el vault de OTRO
    workspace: el vault no va (los otros recorredores ya lo saltaban)
A13 una raiz declarada por su ruta de red (UNC) NO se carga, aunque el recurso
    exista y responda: su token da 403 SYS-034, cerrado (desde la 1.9.0 un sitio se declara con
    su letra; antes se leia por su forma larga y por la corta, y \\\\srvhost\\
    volvia a su host); y el UNC de una carpeta de MI raiz sigue fuera
(A5 y A10, la purga del arranque y las __delphi-temp de una referencia, de
    un vault y de un ReadOnlyPaths, salieron con esa purga en la 1.23: V31;
    test_purga_temporales mide que el arranque no toca las de una raiz)

Si el volumen no da nombres 8.3, los A se dicen NOTA y no se miden.

Usage:  python tests/python/test_alias83.py [path-to-DelphiLspMcp.exe]
"""
import base64
import ctypes
import glob
import json
import os
import time
import zipfile
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('alias83')
EXEDIR = os.path.join(BASE, 'srv')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(EXEDIR)


corta = mc.corta


# ---- los lugares, con nombres LARGOS que tienen alias 8.3
OTRA = os.path.join(JAIL, 'otherworkspaceroot')           # raiz de otro ws, declarada LARGA
OTRA2 = os.path.join(JAIL, 'anotherworkspaceroot')        # raiz de otro ws, declarada CORTA
CONT = os.path.join(JAIL, 'subfolderlong')
VENDOR = os.path.join(CONT, 'vendor')                     # ReadOnlyPaths
VAULT = os.path.join(JAIL, 'knowledgevault')              # el vault, dentro de la raiz
REFC = os.path.join(JAIL, 'containerlong')
REF = os.path.join(REFC, 'reference')                     # ReadOnlyRoots, declarada CORTA
for d in (OTRA, OTRA2, VENDOR, VAULT, REF):
    os.makedirs(d)
    open(os.path.join(d, 'dato.txt'), 'w').write('no me borres\n')
open(os.path.join(VAULT, 'AGENTS-VAULT.md'), 'w').write('# reglas\n')
# A9: el vault de OTRO workspace y un ReadOnlyPaths suyo, anidados aqui
CONOTRO = os.path.join(JAIL, 'conotro')                   # A12: la carpeta que lo contiene
VAULT_OTRO = os.path.join(CONOTRO, 'vaultdeotro')
os.makedirs(VAULT_OTRO)
open(os.path.join(CONOTRO, 'propio.txt'), 'w').write('propio\n')
open(os.path.join(VAULT_OTRO, 'AGENTS-VAULT.md'), 'w').write('# de otro\n')
RO_OTRO = os.path.join(OTRA, 'soloconsulta')
os.makedirs(RO_OTRO)
os.makedirs(os.path.join(VAULT, '.obsidian'))  # A11: la carpeta excluida


def unc(p):
    """La misma carpeta por el recurso administrativo local (\\\\localhost\\C$\\...)."""
    return '\\\\localhost\\%s$%s' % (p[0], p[2:])


# A13: una raiz escrita por su ruta de red (por su alias 8.3 si lo tiene)
UNCDIR = os.path.join(BASE, 'uncrootfolder')
os.makedirs(UNCDIR)
open(os.path.join(UNCDIR, 'f.txt'), 'w').write('por unc\n')
HAYUNC = os.path.isdir(unc(UNCDIR))
UNC_DECL = unc(corta(UNCDIR) or UNCDIR)

HAY83 = all(corta(p) and os.path.basename(corta(p)).lower() != os.path.basename(p).lower()
            for p in (OTRA, OTRA2, CONT, VAULT, REF))

TOK, TOK2, TOK3 = 'a83', 'otro', 'unc'
PORT = mc.puerto_libre()
open(os.path.join(EXEDIR, 'settings.ini'), 'w').write('\n'.join([
    '[Server]', 'BindIP=127.0.0.1', '',
    '[Workspace.A83]',
    'Token=%s' % TOK,
    'Roots=%s' % JAIL,
    'ReadOnlyPaths=%s' % VENDOR,
    'ReadOnlyRoots=%s' % (corta(REF) or REF),
    'VaultPath=%s' % VAULT,
    'VaultReadOnly=0',   # A11: las tools vault_* escriben
    'GitRemotes=127.0.0.1',
    '',
    '[Workspace.Otro]',
    'Token=%s' % TOK2,
    'Roots=%s;%s' % (OTRA, corta(OTRA2) or OTRA2),
    'ReadOnlyPaths=%s' % RO_OTRO,
    'VaultPath=%s' % VAULT_OTRO,
    '',
    '[Workspace.Unc]',
    'Token=%s' % TOK3,
    'Roots=%s' % UNC_DECL,
    '',
]))

proc = mc.lanza_http(EXE, PORT, mc.entorno())
cli = mc.Http(PORT, TOK, t=180, respaldo_json=True)
cli.session('alias83')


def llama(tool, args):
    r = cli.call_msg(tool, args, 300)
    res = (r or {}).get('result', {})
    return res, res.get('structuredContent', {}), mc.texto(r, True)


def niega(nombre, tool, args, constante, sigue):
    res, sc, t = llama(tool, args)
    check(nombre, res.get('isError') is True and mc.abre(t, constante) and os.path.exists(sigue),
          '%s | %s' % (t[:220], os.path.exists(sigue)))


try:
    if not HAY83:
        print('NOTA: A1-A3 y A11 sin medir: este volumen no da nombres 8.3')
    else:
        # A1 la raiz de otro workspace: declarada larga y nombrada corta...
        niega('A1 la raiz de OTRO workspace por su alias 8.3 no se borra',
              'delphi_delete', {'path': corta(OTRA)}, 'SR_MUDANZA_PROTEGIDA_FMT', OTRA)
        niega('A1 ...ni se mueve', 'delphi_move',
              {'path': corta(OTRA), 'dest': os.path.join(JAIL, 'movida')},
              'SR_MUDANZA_PROTEGIDA_FMT', OTRA)
        # ...y declarada corta y nombrada larga (el comparador de dentro)
        niega('A1 ...y declarada en 8.3, por su nombre largo, tampoco',
              'delphi_delete', {'path': OTRA2}, 'SR_MUDANZA_PROTEGIDA_FMT', OTRA2)
        # A2 lo que CONTIENE un ReadOnlyPaths
        niega('A2 una carpeta que contiene un ReadOnlyPaths, por su alias, no se borra',
              'delphi_delete', {'path': corta(CONT)}, 'SR_MUDANZA_PROTEGIDA_FMT', VENDOR)
        # A12 (A6 de la 1.37) lo mismo con la carpeta de encima sin permiso de listar: el nombre largo de
        # la entrada no salia y la raiz de otro workspace no se reconocia (ROJO contra la 1.36.2)
        C_OTRA, C_CONT = corta(OTRA), corta(CONT)
        with mc.ilegible(os.path.dirname(OTRA)):
            niega('A12 la raiz de otro workspace en 8.3 bajo una carpeta que no se deja listar: no se mueve',
                  'delphi_move', {'path': C_OTRA, 'dest': os.path.join(JAIL, 'movida')},
                  'SR_MUDANZA_PROTEGIDA_FMT', OTRA)
            niega('A12 ...ni se borra', 'delphi_delete', {'path': C_OTRA}, 'SR_MUDANZA_PROTEGIDA_FMT', OTRA)
        with mc.ilegible(os.path.dirname(CONT)):
            niega('A12 ...ni lo que contiene un ReadOnlyPaths', 'delphi_delete', {'path': C_CONT},
                  'SR_MUDANZA_PROTEGIDA_FMT', VENDOR)
        # A3 el vault
        AV = os.path.join(corta(VAULT), 'AGENTS-VAULT.md')
        res, sc, t = llama('delphi_textedit', {'path': AV, 'old': '# reglas', 'new': '# otras'})
        check('A3 el vault por su alias no se edita con las tools de codigo',
              res.get('isError') is True and mc.abre(t, 'SR_VAULT_NOT_CODE') and
              open(os.path.join(VAULT, 'AGENTS-VAULT.md')).read() == '# reglas\n', t[:220])
        niega('A3 ...ni se borra', 'delphi_delete', {'path': corta(VAULT)}, 'SR_VAULT_NOT_CODE',
              os.path.join(VAULT, 'AGENTS-VAULT.md'))
        # A11 las tools vault_* por el alias 8.3: comparaban el TEXTO
        AVC = os.path.basename(corta(os.path.join(VAULT, 'AGENTS-VAULT.md')))
        res, sc, t = llama('vault_append', {'path': AVC, 'content': 'intruso'})
        check('A11 vault_append por el alias del fichero de gobierno (%s): VAULT governance' % AVC,
              res.get('isError') is True and mc.abre(t, 'SR_VAULT_GOVERNANCE') and
              open(os.path.join(VAULT, 'AGENTS-VAULT.md')).read() == '# reglas\n', t[:200])
        OBC = os.path.basename(corta(os.path.join(VAULT, '.obsidian')))
        if OBC and OBC.lower() != '.obsidian':
            res, sc, t = llama('vault_create', {'path': OBC + '/x.md', 'content': '# x'})
            check('A11 vault_create en .obsidian por su alias (%s): carpeta excluida' % OBC,
                  res.get('isError') is True and
                  mc.abre(t, 'SR_VAULT_ESTA_CARPETA_EXCLUIDA_BACKUPS_FMT') and
                  not os.path.exists(os.path.join(VAULT, '.obsidian', 'x.md')), t[:200])
        else:
            print('NOTA: A11 .obsidian sin medir: no tiene alias 8.3 (%r)' % OBC)

    # A4 una unit por su alias 8.3: su proyecto sale en la nota, no se toca
    PROY = os.path.join(JAIL, 'proy')
    res, sc, t = llama('delphi_create', {'kind': 'project-console', 'name': 'App', 'dir': PROY})
    DPR = os.path.join(PROY, 'App.dpr')
    res, sc, t = llama('delphi_create', {'kind': 'unit', 'name': 'UProveedorModelo',
                                          'project': os.path.join(PROY, 'App.dproj')})
    UNIT = os.path.join(PROY, 'UProveedorModelo.pas')
    check('A4 fixture: la unit se crea y el .dpr la lista',
          os.path.exists(UNIT) and 'UProveedorModelo' in open(DPR).read(), t[:200])
    # lo que la nota dice del proyecto: su .dpr por la ruta larga y la unit que lista (el
    # proyecto se cuenta una vez, por su .dpr: remove-unit arregla tambien el .dproj)
    NOTA_DPR = ('%s (1 %s)' % (mc.virtual(mc.larga(DPR)), mc.catalogo()['SF_CRUZA_UNITS'])).lower()
    UC = corta(UNIT)
    if os.path.exists(UNIT) and UC and os.path.basename(UC).lower() != 'uproveedormodelo.pas':
        antes = open(DPR, 'rb').read()
        res, sc, t = llama('delphi_delete', {'path': UC})
        check('A4 borrar una unit por su alias 8.3: borrada, el .dpr igual y la nota nombra el .dpr por su ruta larga',
              not res.get('isError') and not os.path.exists(UNIT) and
              open(DPR, 'rb').read() == antes and mc.tiene(t, mc.id_de('SN_REFERENCIAS_A_LO_BORRADO_FMT')) and
              NOTA_DPR in t.lower(), t[-900:])
    else:
        print('NOTA: A4 sin medir: la unit no tiene alias 8.3 (%r)' % UC)
    # A4 control: otra unit del mismo proyecto, borrada por su nombre LARGO
    res, sc, t = llama('delphi_create', {'kind': 'unit', 'name': 'UProveedorLargo',
                                          'project': os.path.join(PROY, 'App.dproj')})
    UNIT2 = os.path.join(PROY, 'UProveedorLargo.pas')
    antes = open(DPR, 'rb').read()
    res, sc, t = llama('delphi_delete', {'path': UNIT2})
    check('A4 control: por su nombre largo, lo mismo',
          not res.get('isError') and not os.path.exists(UNIT2) and
          open(DPR, 'rb').read() == antes and mc.tiene(t, mc.id_de('SN_REFERENCIAS_A_LO_BORRADO_FMT')) and
          NOTA_DPR in t.lower(), t[-900:])

    # A34 un .dpr del ReadOnlyPaths (VENDOR, dentro de la raiz) lista una unit mia por relativa:
    # la nota baja tambien por lo que solo se lee. El .dpr lo planta la bateria (la tool no
    # escribe ahi) y queda byte a byte
    VDPR = os.path.join(VENDOR, 'Vendor.dpr')
    for n in ('UParaVendor', 'UParaVendor2'):
        open(os.path.join(PROY, n + '.pas'), 'w').write('unit %s;\ninterface\nimplementation\nend.\n' % n)
    open(VDPR, 'w').write("program Vendor;\nuses\n  UParaVendor in '..\\..\\proy\\UParaVendor.pas',\n"
                          "  UParaVendor2 in '..\\..\\proy\\UParaVendor2.pas';\nbegin\nend.\n")
    antes = open(VDPR, 'rb').read()
    NOTA_VDPR = ('%s (1 %s)' % (mc.virtual(mc.larga(VDPR)), mc.catalogo()['SF_CRUZA_UNITS'])).lower()
    res, sc, t = llama('delphi_delete', {'path': os.path.join(PROY, 'UParaVendor.pas')})
    check('A34 borrar una unit que lista un proyecto de un ReadOnlyPaths: la nota lo nombra y queda igual',
          not res.get('isError') and not os.path.exists(os.path.join(PROY, 'UParaVendor.pas')) and
          mc.tiene(t, mc.id_de('SN_REFERENCIAS_A_LO_BORRADO_FMT')) and NOTA_VDPR in t.lower() and
          open(VDPR, 'rb').read() == antes, t[-900:])
    res, sc, t = llama('delphi_move', {'path': os.path.join(PROY, 'UParaVendor2.pas'),
                                        'dest': os.path.join(JAIL, 'UParaVendor2.pas')})
    check('A34 ...y moverla: MOVE-023 lo nombra y queda igual',
          not res.get('isError') and os.path.exists(os.path.join(JAIL, 'UParaVendor2.pas')) and
          mc.tiene(t, mc.id_de('SN_REFERENCIAS_CRUZAN_FMT')) and NOTA_VDPR in t.lower() and
          open(VDPR, 'rb').read() == antes, t[-900:])

    # A8 alargar una ruta NUNCA cambia a que fichero se refiere: la forma
    # canonica quita el punto final y deshace ::$DATA. En .txt, para que no
    # la pare la negativa de los .pas (TEXT-001) por otro motivo. Solo con
    # un ~ en la ruta se alarga: sin alias, NOTA (no se mediria nada)
    if '~' in corta(CONT):
        for sufijo, motivo in (('Evade.txt.', 'SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT'),
                               ('Evade3.txt::$DATA', 'SR_GUARD_RUTA_CONTIENE_FUERA_UNIDAD_FMT')):
            niega('A8 %s por el alias 8.3: la negativa de la anomalia' % sufijo, 'delphi_textedit',
                  {'path': os.path.join(corta(CONT), sufijo), 'create': True, 'content': 'x'},
                  motivo, CONT)
        check('A8 ...y nada creado en la carpeta',
              not [f for f in os.listdir(CONT) if f.startswith(('Evade', '$DATA'))],
              os.listdir(CONT))
    else:
        print('NOTA: A8 sin medir: la carpeta no tiene alias 8.3 (%r)' % corta(CONT))

    # A9 el vault de OTRO workspace, anidado en esta raiz: tampoco es de las
    # tools de codigo (solo se miraba el del activo)
    AVO = os.path.join(VAULT_OTRO, 'AGENTS-VAULT.md')
    res, sc, t = llama('delphi_textedit', {'path': AVO, 'old': '# de otro', 'new': '# mio'})
    check('A9 el vault de otro workspace no se edita con este token',
          res.get('isError') is True and mc.abre(t, 'SR_VAULT_NOT_CODE') and
          open(AVO).read() == '# de otro\n', t[:200])
    niega('A9 ...ni se borra', 'delphi_delete', {'path': VAULT_OTRO}, 'SR_VAULT_NOT_CODE', AVO)
    VOC = corta(VAULT_OTRO)
    if VOC and os.path.basename(VOC).lower() != 'vaultdeotro':
        res, sc, t = llama('delphi_textedit', {'path': os.path.join(VOC, 'AGENTS-VAULT.md'),
                                               'old': '# de otro', 'new': '# mio'})
        check('A9 ...ni por su alias 8.3 (%s)' % os.path.basename(VOC),
              res.get('isError') is True and mc.abre(t, 'SR_VAULT_NOT_CODE') and
              open(AVO).read() == '# de otro\n', t[:200])
        niega('A9 ...ni se borra por su alias', 'delphi_delete', {'path': VOC}, 'SR_VAULT_NOT_CODE', AVO)
    else:
        print('NOTA: A9 por alias sin medir: el vault de otro no tiene alias 8.3 (%r)' % VOC)

    # A12 copiar o empaquetar la carpeta que contiene el vault de OTRO
    # workspace: lo propio va, el vault no (octava revision)
    COPIA = os.path.join(JAIL, 'copiaotro')
    res, sc, t = llama('delphi_move', {'path': CONOTRO, 'dest': COPIA, 'copy': True})
    check('A12 copy=true de una carpeta con el vault de otro: lo propio si, el vault no',
          not res.get('isError') and os.path.exists(os.path.join(COPIA, 'propio.txt')) and
          not os.path.exists(os.path.join(COPIA, 'vaultdeotro')), t[:250])
    ZA = os.path.join(JAIL, 'conotro.zip')
    res, sc, t = llama('delphi_package', {'dir': CONOTRO, 'outfile': ZA})
    nombres = zipfile.ZipFile(ZA).namelist() if os.path.exists(ZA) else []
    check('A12 ...y delphi_package tampoco lo mete en el zip',
          not res.get('isError') and any(n.endswith('propio.txt') for n in nombres) and
          not any('vaultdeotro' in n for n in nombres), '%s | %s' % (t[:160], nombres))

    # A13 una raiz declarada por su ruta de red NO se carga (1.9.0: un sitio se
    # declara con su letra), aunque el recurso exista y responda: su workspace
    # queda cerrado. Y el UNC de una carpeta de MI raiz sigue fuera.
    st, _, _ = mc.Http(PORT, TOK3).post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
        "protocolVersion": "2025-06-18", "capabilities": {},
        "clientInfo": {"name": "alias83-unc", "version": "1"}}})
    if HAYUNC:
        # (con el recurso contestando: que no se carga no es porque no este)
        # (403 SYS-034 desde J9 de la 1.18.2: el token es el bueno y su workspace esta cerrado; era 401)
        check('A13 una raiz declarada por su ruta de red (%s) no se carga: su token da 403 (SYS-034, cerrado)' % UNC_DECL,
              st == 403, st)
        r = cli.call_msg('delphi_read', {'path': unc(CONOTRO) + '\\propio.txt'}, 120)
        check('A13 ...y el UNC de una carpeta de mi raiz sigue fuera (GUARD-002)',
              mc.abre(mc.texto(r, True), 'SR_JAIL_FMT'), mc.texto(r, True)[:200])
    else:
        print('NOTA: A13 (el UNC de una carpeta de la raiz) sin medir: %s no responde' % unc(CONOTRO))

    # A6 vault_read: la nota de 3 lineas es de 3 (salia de 4, con un 4| vacio)
    open(os.path.join(VAULT, 'nota.md'), 'w', newline='\n').write('# t\nuno\ndos\n')
    res, sc, t = llama('vault_read', {'path': 'nota.md'})
    check('A6 vault_read: 3 lineas, sin la fantasma del salto final',
          '3|dos' in t and '\n4|' not in t, t[:300])

    # A7 el clone: una carpeta vacia que YA estaba no se borra al fallar (la
    # raiz vacia de otro workspace se borraba), y uno rechazado no deja la suya
    PRE = os.path.join(JAIL, 'ya_estaba_vacia')
    os.makedirs(PRE)
    res, sc, t = llama('delphi_git', {'repo': PRE, 'command': 'clone',
                                      'message': 'http://127.0.0.1:1/x.git'})
    # (revisor de baterias, 18-oct-2026) que LLEGO a git y fallo alli: asi corre la
    # limpieza de un clone fallido; cualquier isError tambien valia
    check('A7 un clone que falla no borra la carpeta vacia que ya estaba',
          res.get('isError') is True and mc.llego_a_git(t) and os.path.isdir(PRE), t[:200])
    NUEVA = os.path.join(JAIL, 'no_se_crea')
    res, sc, t = llama('delphi_git', {'repo': NUEVA, 'command': 'clone',
                                      'message': 'ftp://127.0.0.1/x.git'})
    check('A7 ...y uno rechazado por su URL no deja su carpeta',
          res.get('isError') is True and mc.abre(t, 'SR_GIT_CLONE_URLS_ACCEPTED') and not os.path.exists(NUEVA),
          t[:200])

    # B1 changeset delete tras dos ediciones del dia
    T = os.path.join(JAIL, 't.txt')
    open(T, 'w', newline='\n').write('v1 manana\n')
    llama('delphi_textedit', {'path': T, 'old': 'v1 manana', 'new': 'v2'})
    llama('delphi_textedit', {'path': T, 'old': 'v2', 'new': 'v3 TRABAJO DE TODO EL DIA'})
    res, sc, t = llama('delphi_changeset', {'command': 'begin'})
    cid = mc.id_changeset(t)
    llama('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'delete', 'path': T})
    llama('delphi_changeset', {'command': 'preview', 'id': cid})
    res, sc, t = llama('delphi_changeset', {'command': 'commit', 'id': cid})
    copias = [open(f).read() for f in mc.copias(JAIL, 't.txt', 'CAJON_BORRADOS')]
    check('B1 changeset delete tras dos ediciones: la papelera guarda lo ULTIMO',
          not os.path.exists(T) and any('v3 TRABAJO' in c for c in copias),
          '%s | %s' % (t[:200], copias))

    # B2 upload sobre un fichero editado hoy
    U = os.path.join(JAIL, 'u.txt')
    open(U, 'w', newline='\n').write('a\n')
    llama('delphi_textedit', {'path': U, 'old': 'a', 'new': 'b'})
    llama('delphi_textedit', {'path': U, 'old': 'b', 'new': 'c de la tarde'})
    res, sc, t = llama('delphi_upload', {'path': U, 'chunkbase64': base64.b64encode(b'nuevo\n').decode()})
    copias = [open(f).read() for f in mc.copias(JAIL, 'u.txt', 'CAJON_SUSTITUIDOS')]
    check('B2 upload sobre un fichero editado hoy: la copia sellada es la de antes de subir',
          open(U).read() == 'nuevo\n' and any('c de la tarde' in c for c in copias),
          '%s | %s' % (t[:200], copias))
finally:
    try:
        proc.kill()
    except Exception:
        pass
    time.sleep(0.5)
    mc.borra(BASE)

mc.fin('test_alias83')
