# -*- coding: utf-8 -*-
"""1.29.4 (B, medido el 26-nov): los E2250 sin raiz de delphi_diagnostics.

Una unidad USADA que no compila en su interface deja en la que la usa E2250 (no overloaded version of ForceQueue,
Run...) SIN raiz: el compilador la deja en la otra unidad. Hermes vio 1.145 asi mientras editaba varias unidades a la
vez. Desde la 1.29.4 la respuesta lo dice (errorsNote, LSP-055) cuando TODOS sus errores son E2250. La regla "solo
E2250" es nuestra y declarada; el juez de verdad es delphi_build, que la nota nombra.
(La otra causa medida, A - el lint fabricado de una unidad de subcarpeta resuelve una copia vieja suelta -, NO entro:
lintar con los ajustes del proyecto solo la arreglaba con un build hecho, y dejaba de ver una unidad usada rota.)

  E1 la de la raiz que usa la unidad: sana, 0 errores y sin errorsNote (control)
  E2 con la interface de la unidad usada rota (por delphi_edit, como un agente: un write a pelo no se lo dice al
     motor): solo E2250, y errorsNote (ROJO contra la 1.29.3: sin nota)
  E3 control: con la raiz en el propio fichero (E2003 + E2250), sin errorsNote

Uso:  python tests/python/test_e2250_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import time
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('e2250-1294')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='e2250-1294', t=400)
P = os.path.join(JAIL, 'proy')
DPROJ = os.path.join(P, 'Hilos.dproj')

PROV = ('unit UProvSub;\n\ninterface\n\nfunction Nuevo: Integer;\n\nimplementation\n\n'
        'function Nuevo: Integer;\nbegin\n  Result := 2;\nend;\n\nend.\n')
USA = ('unit URaizUsaSub;\n\ninterface\n\nprocedure Trabaja;\n\nimplementation\n\nuses\n'
       '  System.SysUtils, System.Classes, System.Threading, UProvSub;\n\nvar\n  GContador: Integer;\n\n'
       'procedure Trabaja;\nbegin\n  TThread.ForceQueue(nil,\n    procedure\n    begin\n      GContador := Nuevo%s;\n'
       '    end);\n  TTask.Run(\n    procedure\n    begin\n      GContador := Nuevo * 2;\n    end);\nend;\n\nend.\n')


def escribe(ruta, texto):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    open(ruta, 'w', encoding='utf-8', newline='\r\n').write(texto)


def lint(ruta):
    """delphi_diagnostics hasta que deje de estar en curso (un motor frio tarda)."""
    j = {}
    for _ in range(8):
        j = mc.como_json(s.call('delphi_diagnostics', {'path': ruta}, t=120)) or {}
        if j.get('status') != 'in-progress':
            return j
        time.sleep(5)
    return j


def codigos(j):
    return [d.get('code') for d in j.get('diagnostics', []) if d.get('severity') == 1]


try:
    r = s.call('delphi_create', {'kind': 'project-console', 'dir': P, 'name': 'Hilos'})
    check('fixture: el proyecto nace', not mc.fallo(r) and os.path.isfile(DPROJ), r[:200])
    PROV_SUB = os.path.join(P, 'Sub2', 'UProvSub.pas')
    RAIZ = os.path.join(P, 'URaizUsaSub.pas')
    escribe(PROV_SUB, PROV)
    escribe(RAIZ, USA % '')
    for u in (PROV_SUB, RAIZ):
        r = s.call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'path': u})
        check('fixture: add-unit %s' % os.path.basename(u), not mc.fallo(r), r[:200])

    j = lint(RAIZ)
    check('E1 control: la unidad sana, 0 errores y sin errorsNote', j.get('errors') == 0 and 'errorsNote' not in j, j)

    r = s.call('delphi_edit', {'path': PROV_SUB, 'old': 'function Nuevo: Integer;', 'atline': 5,
                               'new': 'function Nuevo: Integer;\nfunction SondaRota: TTipoQueNoExiste;'})
    check('fixture: la interface de UProvSub, rota por delphi_edit', not mc.fallo(r), r[:200])
    j = lint(RAIZ)
    cods = codigos(j)
    check('E2 con la interface de la unidad usada rota: solo E2250, y errorsNote lo dice (ROJO contra la 1.29.3)',
          cods and set(cods) == {'E2250'} and mc.abre(j.get('errorsNote', ''), 'SN_DIAG_SOLO_E2250'), j)
    r = s.call('delphi_edit', {'path': PROV_SUB, 'old': 'function SondaRota: TTipoQueNoExiste;', 'delete': True})
    check('fixture: la interface de UProvSub, otra vez sana', not mc.fallo(r), r[:200])

    escribe(RAIZ, USA % ' + NoExisteEnNingunSitio')
    j = lint(RAIZ)
    check('E3 control: con la raiz en el propio fichero (E2003 + E2250), sin errorsNote',
          'E2003' in codigos(j) and 'errorsNote' not in j, j)
finally:
    s.cierra()
mc.borra(BASE)
mc.fin('los E2250 sin raiz de delphi_diagnostics 1.29.4 (B)')
