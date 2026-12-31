# -*- coding: utf-8 -*-
"""E2E battery for 1.33 - a string that IS a code name is told apart from prose that names it. Until 1.41 it blocked the
rename (RENAME-020); since then it does not, and RENAME-051 puts it before the agent, with its line.

Field report (an agent on a real FMX project, 9-dic-2026): renaming a routine was refused (RENAME-020)
by the text of an exception that named the routine ('<Routine>: %s ...'), and the agent renamed 4 files by hand.
Measured in that project (103 files): 24 such messages blocked the rename of 19 routines. The blocker is for what
code looks up BY NAME at run time (FindComponent, MethodAddress, RTTI, FindType); now a string blocks when it IS a
code name - one or several, dotted, separated by , ; or |, with an optional () - and one segment is the symbol
(Lsp.Pascal.CadenaQueNombra); prose only warns (RENAME-007). The blocker names unit:line of each string: it said
how many, not where.

  P1 prose in another unit ('Saluda: %s no ...'): applicable=true, RENAME-007 warns, no RENAME-051
  P2 the name alone ('Saluda'): RENAME-051 naming UOtra.pas:4, where the string is, and RENAME-007 does not count it
  P3 qualified ('UComun.Saluda'), P4 a list ('Saluda;Despide'), P5 an expression ('Owner.Saluda()'): RENAME-051 too
  P6 delphi_references: nameStringsCount / nameStrings with its line; stringMentionsCount still counts them all,
     prose included (what it said before)
  P7 apply with prose only: the code is renamed and the message keeps the old name, as a comment does
  P8 the name alone on the line that CLOSES a { comment of two lines with an apostrophe inside: RENAME-051 too,
     naming UOtra.pas:5 - lexed alone, that line opened a false string at the apostrophe and the real one came out
     as code (D2 of the 1.33 reviewers; RED against the build of 10-dec 14:12)

Usage:  python tests/python/test_rename_prosa_133.py [path-to-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('rename_prosa_133')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='rename-prosa', t=300)
call = srv.call


def escribe(ruta, texto):
    open(ruta, 'w', newline='\r\n', encoding='utf-8').write(texto)


def otra_con(cadena):
    # la cadena va en la linea 4 (1-based) de UOtra
    escribe(otra, "unit UOtra;\ninterface\nconst\n  NOMBRE = '%s';\nimplementation\nend.\n" % cadena)


def renombra(modo='preview'):
    return mc.como_json(call('delphi_rename_symbol', {'path': comun, 'line': 2, 'character': 12,
                                                      'newname': 'Saludar', 'mode': modo}, 300))


try:
    d = os.path.join(JAIL, 'p')
    call('delphi_create', {'kind': 'project-console', 'name': 'P', 'dir': d})
    dproj = os.path.join(d, 'P.dproj')
    comun = os.path.join(d, 'UComun.pas')
    uso = os.path.join(d, 'UsoZ.pas')
    otra = os.path.join(d, 'UOtra.pas')
    escribe(comun, 'unit UComun;\ninterface\nprocedure Saluda;\nprocedure Despide;\nimplementation\n'
                   'procedure Saluda;\nbegin\nend;\nprocedure Despide;\nbegin\nend;\nend.\n')
    escribe(uso, 'unit UsoZ;\ninterface\nprocedure Llama;\nimplementation\nuses UComun;\n'
                 'procedure Llama;\nbegin\n  Saluda;\n  Despide;\nend;\nend.\n')
    otra_con('Saluda: %s no tiene ventana propia')
    for u in (uso, comun, otra):
        call('delphi_config', {'command': 'add-unit', 'project': dproj, 'path': u})
    call('delphi_hover', {'path': uso, 'line': 7, 'character': 4}, 300)

    j = renombra()
    check('P1 prosa en otra unidad: applicable=true, el aviso RENAME-007 y ningun RENAME-051',
          j.get('applicable') is True and mc.tiene(' '.join(j.get('warnings') or []), 'RENAME-007') and
          not mc.es(' '.join(j.get('warnings') or []), 'SN_RENAME_STRINGS_FMT'), str(j)[:600])
    r = mc.como_json(call('delphi_references', {'path': comun, 'line': 2, 'character': 12}, 300))
    check('P6 references de la prosa: stringMentionsCount=1 (como antes) y sin nameStrings',
          r.get('stringMentionsCount') == 1 and 'nameStringsCount' not in r and 'nameStrings' not in r,
          str(r)[:600])

    otra_con('Saluda')
    j = renombra()
    dicho = ' '.join(j.get('warnings') or [])
    check('P2 el nombre solo: RENAME-051 dice donde (UOtra.pas:4), y RENAME-007 no lo cuenta otra vez',
          j.get('applicable') is True and mc.es(dicho, 'SN_RENAME_STRINGS_FMT') and 'UOtra.pas:4' in dicho and
          not mc.es(dicho, 'SN_RENAME_MENTIONS_FMT'), dicho[:600])
    r = mc.como_json(call('delphi_references', {'path': comun, 'line': 2, 'character': 12}, 300))
    nom = r.get('nameStrings') or [{}]
    check('P6 references: nameStringsCount=1 con su linea, y stringMentionsCount=1',
          r.get('nameStringsCount') == 1 and nom[0].get('line') == 4 and r.get('stringMentionsCount') == 1,
          str(r)[:600])

    for etiqueta, cadena in (('P3 cualificado', 'UComun.Saluda'), ('P4 una lista', 'Saluda;Despide'),
                             ('P5 una expresion', 'Owner.Saluda()')):
        otra_con(cadena)
        j = renombra()
        check('%s (%r): RENAME-051' % (etiqueta, cadena),
              j.get('applicable') is True and mc.es(' '.join(j.get('warnings') or []), 'SN_RENAME_STRINGS_FMT'),
              str(j)[:500])

    escribe(otra, "unit UOtra;\ninterface\nimplementation\n{ ver Saluda\n  it's below } const NOMBRE = 'Saluda';\nend.\n")
    j = renombra()
    dicho = ' '.join(j.get('warnings') or [])
    check('P8 el nombre solo en la linea que cierra un comentario { con apostrofo: RENAME-051 en UOtra.pas:5 '
          '(ROJO contra el build de las 14:12)',
          j.get('applicable') is True and mc.es(dicho, 'SN_RENAME_STRINGS_FMT') and 'UOtra.pas:5' in dicho, str(j)[:600])

    otra_con('Saluda: %s no tiene ventana propia')
    j = renombra('apply')
    cod = open(comun, encoding='utf-8').read()
    txt = open(otra, encoding='utf-8').read()
    check('P7 apply con solo prosa: el codigo cambia y el mensaje se queda con el nombre viejo',
          j.get('applied') is True and 'procedure Saludar;' in cod and 'Saluda: %s' in txt, str(j)[:500])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('a string that IS a code name, not prose 1.33')
