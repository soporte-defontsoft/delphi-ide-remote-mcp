"""1.38 (R6): dos preguntas a la vez al MISMO motor, y ninguna vuelve vacia.

DelphiLSP no admite dos preguntas de documento a la vez: de dos simultaneas casi la mitad volvian con null y alguna con
-32603, en ficheros distintos y en el mismo; de una en una, todas bien (medido el 23-dic-2026 en un proyecto de 314
unidades: 0 de 40 frente a 17 de 40). Dos delphi_references juntas -como las lanza un agente que pide dos cosas en el
mismo mensaje- dejaban "unverified" llamadas que el motor resuelve, y contestaban LSP-003 en una posicion buena (dos
informes de campo). Ahora van por turno (Lsp.Client.PideAlMotor). Por HTTP: por stdio llegan de una en una.

  V1 (guarda) dos agentes, 12 definition cada uno a la vez en dos unidades grandes: ninguna null
  V2 (guarda) ...y en la misma unidad (en la 1.37, roja unas veces si y otras no: 1 de 3; en el proyecto real, 17 de 40)
  V3 dos references a la vez: las dos enteras, sin nada sin verificar (ROJO en la 1.37, 3 de 3)

Uso:  python tests/python/test_dos_a_la_vez_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('dos_a_la_vez_138')
JAIL = os.path.join(BASE, 'jail')
D = os.path.join(JAIL, 'P')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
PUERTO = mc.puerto_libre()
TOKEN = 'test-token-dos-a-la-vez'
with open(os.path.join(os.path.dirname(EXE), 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Dos]\nToken=%s\nRoots=%s\n' % (PUERTO, TOKEN, JAIL))
proc = mc.lanza_http(EXE, None, mc.entorno(), espera_en=PUERTO)

# unas unidades que el motor tarda en leer (decimas por pregunta, como las del campo): con las pequenas contesta en
# milesimas y las dos preguntas no llegan a coincidir (medido: 2.500 rutinas sin la VCL no lo reproducian)
RUTINAS = 6000


def unidad(n, usa=''):
    cuerpo = ['unit %s;' % n, 'interface',
              'uses Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, Vcl.Controls, Vcl.Forms,',
              '  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.Grids, Data.DB;'] + ['function %s_%d(A: Integer): Integer;' % (n, i) for i in range(RUTINAS)]
    cuerpo += ['implementation'] + ([usa] if usa else [])
    for i in range(RUTINAS):
        cuerpo += ['function %s_%d(A: Integer): Integer;' % (n, i), 'begin',
                   '  Result := A + %s_%d(%d);' % (n, max(0, i - 1), i), 'end;']
    return cuerpo + ['end.']


def cliente():
    c = mc.Http(PUERTO, TOKEN, t=300)
    c.session('dos')
    return c


def pide(c, u, k):
    # la CABECERA de la rutina k en el implementation: ahi hover es null por como es el motor, y delphi_definition no
    # tiene con que saber que solo hay que repetir (en una llamada si: reintenta, y la 1.37 pasaba)
    linea = len(TEXTOS[u]) - 1 - TEXTOS[u][::-1].index('function %s_%d(A: Integer): Integer;' % (u, k))
    r = c.call('delphi_definition', {'path': os.path.join(D, u + '.pas'), 'line': linea,
                                     'character': TEXTOS[u][linea].index(u) + 1}, t=300)
    return (mc.como_json(r) or {}).get('line0') is not None, r


def a_la_vez(que):
    """que[n] = las llamadas del agente n; las respuestas de los dos, juntas."""
    res = [[], []]

    def hilo(n):
        res[n] += [f() for f in que[n]]
    hs = [threading.Thread(target=hilo, args=(n,)) for n in (0, 1)]
    for h in hs:
        h.start()
    for h in hs:
        h.join(280)
    return res[0] + res[1]


try:
    c = [cliente(), cliente()]
    TEXTOS = {'UUno': unidad('UUno'), 'UDos': unidad('UDos')}
    c[0].call('delphi_create', {'kind': 'project-vcl', 'name': 'PDos', 'dir': D}, t=120)
    for u, t in TEXTOS.items():
        mc.escribe_bytes(os.path.join(D, u + '.pas'), '\r\n'.join(t).encode() + b'\r\n')
    c[0].call('delphi_config', {'command': 'add-unit', 'project': os.path.join(D, 'PDos.dproj'),
                                'paths': ['UUno.pas', 'UDos.pas']}, t=60)
    # calientes: que lo que se mida sea la coincidencia, no el arranque
    for u in TEXTOS:
        for _ in range(20):
            if pide(c[0], u, 50)[0]:
                break
    t0 = time.time()
    solas = [pide(c[0], u, k) for k in range(60, 66) for u in TEXTOS]
    check('fixture: de una en una, todas se resuelven', all(x for x, _ in solas), [r[:80] for x, r in solas if not x][:3])
    print('  (una pregunta: %.2f s)' % ((time.time() - t0) / len(solas)))

    rs = a_la_vez([[lambda k=k, n=n, u=u: pide(c[n], u, k) for k in range(100, 112)]
                   for n, u in enumerate(('UUno', 'UDos'))])
    check('V1 24 definition de dos agentes a la vez, cada uno en su unidad: ninguna vuelve vacia',
          len(rs) == 24 and all(x for x, _ in rs), (sum(not x for x, _ in rs), [r[:90] for x, r in rs if not x][:3]))
    rs = a_la_vez([[lambda k=k, n=n: pide(c[n], 'UUno', k) for k in range(200 + 50 * n, 212 + 50 * n)] for n in (0, 1)])
    check('V2 ...y los dos en la misma',
          len(rs) == 24 and all(x for x, _ in rs), (sum(not x for x, _ in rs), [r[:90] for x, r in rs if not x][:3]))

    def refs(n, u):
        linea = TEXTOS[u].index('function %s_%d(A: Integer): Integer;' % (u, 77))
        return mc.como_json(c[n].call('delphi_references', {'path': os.path.join(D, u + '.pas'), 'line': linea,
                                                            'character': 12}, t=300)) or {}
    rs = a_la_vez([[lambda: refs(0, 'UUno')], [lambda: refs(1, 'UDos')]])
    n = [(sum(len(f['hits']) for d in r.get('confirmed') or [] for f in d['files']), r.get('unverified')) for r in rs]
    check('V3 dos references a la vez: las dos, con sus tres sitios y nada sin verificar (ROJO en la 1.37)', n == [(3, []), (3, [])], n)
finally:
    proc.kill()

mc.borra(BASE)
mc.fin('1.38: dos preguntas a la vez al mismo motor')
