# -*- coding: utf-8 -*-
"""F03 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: con [Server] MaxEngines=1,
delphi_diagnostics de una unidad de una SUBCARPETA del proyecto daba SIEMPRE LSP-033 ("el motor ya no esta"), en
frio y en caliente. Esa unidad pide dos lints a la vez (el sintetico, que publica avisos y pistas, y el de los
ajustes reales, que da los errores; E2250 caso A de la 1.30): al registrarse el segundo motor, el tope retiraba al
primero - que entre su envio y su espera no tenia nada en vuelo - y la espera lo encontraba parado. LSP-033 manda
repetir, y repetir fallaba igual. Ahora el lint reserva su motor (TLspClient.Reserva) hasta acabar.

  M1 MaxEngines=1, unidad de Domain\\Models, en frio: W1036 y H2077, sin LSP-033 (ROJO contra la 1.35.0)
  M2 ...otra vez (en caliente): lo mismo
  M3 control: una unidad junto al proyecto (un solo lint): W1036 y H2077

Uso:  python tests/python/test_motores_tope_136.py [exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('motores_tope_136')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)


def unidad(nombre):
    # un W1036 (Sobra sin valor) y un H2077 (Result2 que nadie lee), como test_diagnostics_debajo_1191
    return ('unit %s;\n\ninterface\n\nfunction Prueba: Integer;\n\nimplementation\n\n'
            'function Prueba: Integer;\nvar\n  Result2: Integer;\n  Sobra: Integer;\nbegin\n'
            '  Result2 := 7;\n  Result := Sobra;\nend;\n\nend.\n' % nombre)


def diagnostics(srv, pas):
    """Un lint lento contesta "en curso": la misma llamada lo recoge."""
    for _ in range(6):
        r = srv.call('delphi_diagnostics', {'path': pas}, t=240)
        if '"in-progress"' not in r and 'in progress' not in r:
            break
    return r


def bien(r):
    return 'W1036' in r and 'H2077' in r and not mc.es(r, 'SR_LSP_ENGINE_STOPPED')


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_MAX_ENGINES': '1'}),
               nombre='motores-tope', t=300)
try:
    d = os.path.join(JAIL, 'P')
    srv.call('delphi_create', {'kind': 'project-console', 'name': 'P', 'dir': d}, t=120)
    dpr = os.path.join(d, 'P.dpr')
    for nombre, sub in (('UAbajo', 'Domain\\Models'), ('UJunto', '')):
        a = {'kind': 'unit', 'name': nombre, 'project': dpr, 'content': unidad(nombre)}
        if sub:
            a['dir'] = sub
        srv.call('delphi_create', a, t=120)
    abajo = os.path.join(d, 'Domain', 'Models', 'UAbajo.pas')
    r = diagnostics(srv, abajo)
    check('M1 MaxEngines=1, unidad de una subcarpeta, en frio: sus avisos, sin LSP-033 (ROJO contra la 1.35.0)',
          bien(r), r[:400])
    r = diagnostics(srv, abajo)
    check('M2 ...y en caliente: lo mismo', bien(r), r[:400])
    r = diagnostics(srv, os.path.join(d, 'UJunto.pas'))
    check('M3 control: junto al proyecto (un solo lint), W1036 y H2077', bien(r), r[:400])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('el tope de motores no retira el motor que la misma llamada esta esperando (F03 de la auditoria externa '
       'de la 1.35)')
