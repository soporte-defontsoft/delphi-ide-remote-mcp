# -*- coding: utf-8 -*-
"""Round 49: el MODO FRAGMENTO de las tools de edicion.

El ancla de linea completa es la regla de la casa: existe para que nadie edite
de memoria. Pero un parrafo de README es UNA linea de 600 caracteres, y cambiar
"68" por "69" obligaba a pegarla entera byte a byte. El fragmento no relaja la
regla: "atline" es obligatorio y el trozo tiene que salir UNA vez en esa linea;
un unico resolvedor (Lsp.Patch.FragmentoALinea) lo convierte en un ancla de
linea completa y el motor de siempre vuelve a casarla antes de escribir.

Se miden las CUATRO puertas por las que entra una edicion - delphi_textedit,
delphi_edit, las tandas ("edits") y el stage de delphi_changeset - porque el
fallo repetido de este repo es arreglar una gemela y dejar la otra.
"""
import json
import os
import re
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('round49')


EXEDIR = os.path.join(BASE, 'srv')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
for d in (EXEDIR, JAIL, FUERA):
    os.makedirs(d)
EXE = mc.copia_exe(EXEDIR)

TOK = 'r49'
PORT = mc.puerto_libre()
open(os.path.join(EXEDIR, 'settings.ini'), 'w').write('\n'.join([
    '[Server]', 'BindIP=127.0.0.1', '',
    '[Workspace.R49]', 'Token=%s' % TOK, 'Roots=%s' % JAIL, '']))
# espera a que ESCUCHE (antes un sleep fijo de 3 s)
proc = mc.lanza_http(EXE, PORT, mc.entorno())
# sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
cli = mc.Http(PORT, TOK, respaldo_json=True)
cli.session('r49')
call = cli.call


LARGA = ('La suite tiene 68 baterias y 1570 checks; de las 68, ninguna falla. '
         + 'Relleno ' * 60 + 'camión y señal.')
MD = os.path.join(JAIL, 'LEEME.md')
PAS = os.path.join(JAIL, 'Legado.pas')
AJENO = os.path.join(FUERA, 'Secreto.md')


def planta():
    # utf-8 sin BOM, CRLF, con una linea sangrada: el resto de la linea y del
    # fichero tiene que quedar byte a byte.
    open(MD, 'wb').write(('# Prueba\r\n\r\n%s\r\n\r\n  - sangrada: version '
                          '1.0.14-beta aqui\r\n' % LARGA).encode('utf-8'))
    # CP1252 de verdad: aqui es donde una edicion descuidada destruye acentos.
    open(PAS, 'wb').write((
        'unit Legado;\r\n\r\ninterface\r\n\r\nconst\r\n'
        "  AVISO = 'Atención: el camión lleva 68 cajas';\r\n\r\n"
        'implementation\r\n\r\nend.\r\n').encode('cp1252'))
    open(AJENO, 'wb').write(b'clave=SECRETO-DE-OTRO\r\n')


try:
    planta()
    antes = open(MD, 'rb').read()

    # ------------------------------------------------------------ rechazos
    r = call('delphi_textedit', {'path': MD, 'fragment': '68', 'new': '69',
                                 'atline': 3})
    check('F1 un trozo que sale DOS veces en la linea se rechaza, no se adivina',
          mc.rechazado(r) and mc.es(r, 'SR_FRAG_SEVERAL_FMT'), r[:200])
    r = call('delphi_textedit', {'path': MD, 'fragment': '1570', 'new': '1575'})
    check('F2 sin atline se rechaza: un fragmento nunca se busca por el fichero',
          mc.rechazado(r) and mc.es(r, 'SR_FRAG_NEEDS_ATLINE') and 'atline' in r,
          r[:200])
    r = call('delphi_textedit', {'path': MD, 'fragment': 'CAMIÓN',
                                 'new': 'tren', 'atline': 3})
    check('F3 distingue mayusculas, y el rechazo ensena la linea real',
          mc.rechazado(r) and mc.es(r, 'SR_FRAG_NOTFOUND_FMT') and '3|' in r,
          r[:200])
    r = call('delphi_textedit', {'path': MD, 'fragment': '1570', 'new': '1575',
                                 'atline': 3, 'old': '# Prueba'})
    check('F4 fragment + old: dos formas de decir donde, se rechaza',
          mc.rechazado(r) and mc.es(r, 'SR_FRAG_MIXED_FMT') and '"old"' in r,
          r[:200])
    # (un salto en "new" SI vale desde la 1.30: parte la linea - test_fragmento_salto_130)
    r = call('delphi_textedit', {'path': MD, 'fragment': '1570 checks;\nde',
                                 'new': 'a', 'atline': 3})
    check('F5 un salto de linea en "fragment" se rechaza en este modo',
          mc.rechazado(r) and mc.es(r, 'SR_FRAG_MULTILINE'), r[:200])
    r = call('delphi_textedit', {'path': MD, 'fragment': '1570', 'new': '1575',
                                 'atline': 99})
    check('F6 atline mas alla del final se rechaza',
          mc.rechazado(r) and mc.es(r, 'SR_FRAG_BEYOND_FMT') and '99' in r,
          r[:200])
    check('F7 ...y tras seis rechazos el fichero sigue byte a byte',
          open(MD, 'rb').read() == antes)
    r = call('delphi_textedit', {'path': AJENO, 'fragment': 'SECRETO',
                                 'new': 'x', 'atline': 1})
    # la negativa de la JAULA (un timeout o cualquier error tampoco ensenaban la
    # linea; revisor de baterias, 18-oct-2026)
    check('F8 fuera de la jaula: ni se escribe ni el rechazo ensena la linea',
          mc.es(r, 'SR_JAIL_FMT') and 'SECRETO-DE-OTRO' not in r and
          open(AJENO, 'rb').read() == b'clave=SECRETO-DE-OTRO\r\n', r[:200])

    # ------------------------------------------------------ delphi_textedit
    r = call('delphi_textedit', {'path': MD, 'fragment': '1570', 'new': '1575',
                                 'atline': 3})
    esperado = antes.replace(b'1570', b'1575')
    check('T1 delphi_textedit cambia SOLO el trozo: el resto, byte a byte',
          mc.abre(r, 'SK_TEXT_OK_LINEA_FMT') and open(MD, 'rb').read() == esperado,
          r[:200])
    r = call('delphi_textedit', {'path': MD, 'fragment': '1.0.14',
                                 'new': '1.0.15', 'atline': 5})
    esperado = esperado.replace(b'1.0.14', b'1.0.15')
    check('T2 ...y en una linea sangrada la sangria no se toca',
          open(MD, 'rb').read() == esperado, r[:200])
    r = call('delphi_textedit', {'path': MD, 'fragment': ' y señal',
                                 'new': '', 'atline': 3})
    esperado = esperado.replace(' y señal'.encode('utf-8'), b'')
    check('T3 new vacio quita el trozo (acentos utf-8 intactos alrededor)',
          open(MD, 'rb').read() == esperado, r[:200])

    # ---------------------------------------------------------------- tanda
    planta()
    r = call('delphi_textedit', {'path': MD, 'edits': json.dumps([
        {'fragment': '68 baterias', 'new': '69 baterias', 'atline': 3},
        {'fragment': 'de las 68', 'new': 'de las 69', 'atline': 3},
        {'fragment': '1.0.14', 'new': '1.0.15', 'atline': 5}])})
    esperado = antes.replace(b'68', b'69').replace(b'1.0.14', b'1.0.15')
    check('B1 tanda: dos trozos de la MISMA linea en orden, y otro mas abajo',
          mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and open(MD, 'rb').read() == esperado,
          r[:240])
    planta()
    r = call('delphi_textedit', {'path': MD, 'edits': json.dumps([
        {'fragment': '1570', 'new': '1575', 'atline': 3},
        {'fragment': 'no-esta', 'new': 'x', 'atline': 3}])})
    check('B2 tanda: si una falla, todo o nada - el fichero vuelve byte a byte',
          mc.es(r, 'SR_PATCH_EDITS_ROLLED_FMT') and open(MD, 'rb').read() == antes,
          r[:240])
    r = call('delphi_textedit', {'path': MD, 'edits': json.dumps([
        {'fragment': '1570', 'new': '1575', 'atline': 3, 'delete': True}])})
    check('B3 tanda: fragment + delete se rechaza',
          mc.es(r, 'SR_PATCH_EDITS_ROLLED_FMT') and '"delete"' in r and
          open(MD, 'rb').read() == antes, r[:240])

    # ---------------------------------------------------------- delphi_edit
    pas0 = open(PAS, 'rb').read()
    r = call('delphi_edit', {'path': PAS, 'fragment': '68', 'new': '69',
                             'atline': 6})
    check('E1 delphi_edit: el trozo cambia y el CP1252 sigue siendo CP1252',
          mc.abre(r, 'SK_EDIT_ESCRITO_EN_FMT') and
          open(PAS, 'rb').read() == pas0.replace(b'68', b'69'), r[:240])
    r = call('delphi_edit', {'path': PAS, 'fragment': 'camión',
                             'new': 'camión grande', 'atline': 6})
    mc.check_1252('E2 ...tambien cuando el trozo LLEVA el acento (un byte, no dos)',
          open(PAS, 'rb').read() == pas0.replace(b'68', b'69').replace(
              'camión'.encode('cp1252'),
              'camión grande'.encode('cp1252')), r[:240])
    # (revisor de baterias, 18-oct-2026) la TANDA de la gemela: B1/B2 solo se
    # median en delphi_textedit, y la de delphi_edit (un .pas en CP1252) no
    pas1 = open(PAS, 'rb').read()
    r = call('delphi_edit', {'path': PAS, 'edits': json.dumps([
        {'fragment': '69', 'new': '70', 'atline': 6},
        {'fragment': 'camión grande', 'new': 'camión', 'atline': 6}])})
    mc.check_1252('E2b tanda de delphi_edit: dos trozos de la MISMA linea en orden, el CP1252 intacto',
          mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and open(PAS, 'rb').read() == pas1.replace(b'69', b'70').replace(
              'camión grande'.encode('cp1252'), 'camión'.encode('cp1252')), r[:240])
    pas2 = open(PAS, 'rb').read()
    r = call('delphi_edit', {'path': PAS, 'edits': json.dumps([
        {'fragment': '70', 'new': '71', 'atline': 6},
        {'fragment': 'no-esta', 'new': 'x', 'atline': 6}])})
    # (E2c parte de lo que dejo E2b: en otra ANSI fallaria ya el primer trozo)
    mc.check_1252('E2c ...y si una falla, todo o nada: el .pas vuelve byte a byte',
          mc.es(r, 'SR_PATCH_EDITS_ROLLED_FMT') and open(PAS, 'rb').read() == pas2, r[:240])
    open(PAS, 'wb').write(pas1)   # lo de abajo parte de E2
    r = call('delphi_edit', {'path': PAS, 'fragment': '69', 'new': '70',
                             'atline': 6, 'insert': 'rutina-global'})
    # desde la quinta revision lo dice la regla de los modos (EDIT-111), la
    # misma para toda pareja de modos que no combinan
    check('E3 fragment + insert se rechaza',
          mc.rechazado(r) and mc.es(r, 'SR_EDIT_MODOS_NO_COMBINAN_FMT'), r[:200])
    r = call('delphi_edit', {'path': MD, 'fragment': '1570', 'new': '1',
                             'atline': 3})
    check('E4 cada gemela sigue vigilando su extension (un .md no es de delphi_edit)',
          mc.rechazado(r) and mc.es(r, 'SR_EDIT_EXTENSION_SOPORTADA_ESTA_TOOL_FMT')
          and 'delphi_textedit' in r, r[:200])
    # ...tambien en una TANDA cuya entrada es un BLOQUE: la rama de bloque no
    # pasaba por la puerta de delphi_edit, escribia un .md y un form que el
    # parser del IDE no lee sin decir nada (medido el 10-oct-2026)
    nota = os.path.join(JAIL, 'NOTA.md')
    open(nota, 'wb').write(b'uno\r\ndos\r\ntres\r\n')
    r = call('delphi_edit', {'path': nota, 'edits': json.dumps([
        {'old': 'uno\r\ndos', 'new': 'uno\r\nDOS'}])})
    check('E5 tanda de delphi_edit con una entrada de bloque: un .md se niega igual (EDIT-032)',
          mc.rechazado(r) and mc.es(r, 'SR_EDIT_EXTENSION_SOPORTADA_ESTA_TOOL_FMT') and
          open(nota, 'rb').read() == b'uno\r\ndos\r\ntres\r\n', r[:200])
    fmx = os.path.join(JAIL, 'UTanda.fmx')
    open(fmx, 'wb').write(b"object Form1: TForm1\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'F'\r\nend\r\n")
    r = call('delphi_edit', {'path': fmx, 'edits': json.dumps([
        {'old': "  Top = 0\r\n  Caption = 'F'", 'new': "  Top = 0\r\n  // y\r\n  Caption = 'F'"}])})
    # (B3 de la 1.28: lo que lo deja ilegible ya no se escribe - DSGN-124 y la tanda vuelve)
    check('E6 ...y un form escrito por un bloque lo juzga el parser del IDE, como una linea: DSGN-124 y vuelve',
          mc.abre(r, 'SR_DSGN_PARSER_NO_ESCRIBE_FMT') and
          open(fmx, 'rb').read() == b"object Form1: TForm1\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'F'\r\nend\r\n",
          r[:300])

    # ------------------------------------------------------------ changeset
    planta()
    cs = call('delphi_changeset', {'command': 'begin'})
    # el id por su FORMA (hhnnss-secuencia-secreto), no por su sitio en la
    # frase: split()[1] cogia la segunda palabra y la frase cambio
    cid = mc.id_changeset(cs)
    s1 = call('delphi_changeset', {'command': 'stage', 'id': cid,
                                   'kind': 'edit', 'path': PAS,
                                   'fragment': '68', 'new': '69', 'atline': 6})
    s2 = call('delphi_changeset', {'command': 'stage', 'id': cid,
                                   'kind': 'edit', 'path': MD,
                                   'fragment': '1570', 'new': '1575',
                                   'atline': 3})
    s3 = call('delphi_changeset', {'command': 'stage', 'id': cid,
                                   'kind': 'edit', 'path': MD,
                                   'fragment': '68', 'new': '69', 'atline': 3})
    check('C1 changeset: el fragmento se resuelve al apuntar (stage)',
          mc.abre(s1, 'SN_CHANGESET_STAGED_FMT')
          and mc.abre(s2, 'SN_CHANGESET_STAGED_FMT'), s1[:120] + s2[:120])
    check('C2 ...y el ambiguo se rechaza AHI, no en el commit',
          mc.rechazado(s3) and mc.es(s3, 'SR_FRAG_SEVERAL_FMT'), s3[:200])
    pv = call('delphi_changeset', {'command': 'preview', 'id': cid})
    cm = call('delphi_changeset', {'command': 'commit', 'id': cid})
    check('C3 preview limpio y commit: los dos ficheros, solo su trozo',
          '"unresolved":0' in pv.replace(' ', '') and
          mc.es(cm, 'SN_CHANGESET_COMMITTED_FMT') and
          open(PAS, 'rb').read() == pas0.replace(b'68', b'69') and
          open(MD, 'rb').read() == antes.replace(b'1570', b'1575'),
          pv[:160] + ' | ' + cm[:160])

    # La regla de siempre no se ha movido: un trozo en "old" NO es un ancla.
    r = call('delphi_textedit', {'path': MD, 'old': '1575', 'new': '1'})
    check('Z1 el ancla de linea completa sigue intacta: un trozo en "old" se rechaza',
          mc.rechazado(r) and mc.es(r, 'SR_ANCLA_DENTRO_FMT'), r[:200])
finally:
    try:
        proc.kill()
    except Exception:
        pass
    time.sleep(0.5)
    mc.borra(BASE)

mc.fin('test_round49')
