"""1.38 (revisor del motor): un agente edita una unidad y otros preguntan por lo que declara, a la vez.

El motor se pone al dia con el disco al EMPEZAR cada llamada. Si otro agente escribe la unidad entre ese momento y
la respuesta, la linea que da el motor es de otro texto: delphi_definition citaba una linea corrida ('begin',
'Result := ...') y delphi_references daba los usos por "otro simbolo" (0 confirmados). Medido el 24-dic-2026 con un
agente editando la unidad cada segundo, 40 s: 19 de 769 definiciones falsas y 10 de 155 references mal; la 1.37,
igual. Ahora cada una repite UNA vez cuando lo que contesto es de otro texto que el del disco (no es un cerrojo: lo
que se escriba durante la repeticion sale como salga), y quedaron 0 de 755 y 1 de 125.

Con otros dos clientes preguntando, una references tarda un segundo, el otro agente escribe TAMBIEN durante la
repeticion y sale mal: un 7 % el 26-dic (la regresion 27, 4 de 26, sin decir nada). Ahora esa lo dice (LSP-069): 22 de
22 en 316 preguntas. Con el sello del fichero tomado despues de creer al motor se escapaban 3 de unas 480 sin decirlo.
Un rename en eso no escribe a medias: 25 de 25 negados por la huella del fichero, con los tres sitios como estaban.

Estadistica, como test_dos_a_la_vez_138: no hay forma de hacer coincidir la escritura con la pregunta sin una
costura de pruebas en el binario. Los topes son holgados: lo que miden es que no vuelve lo de antes (un 2,5 % de
definiciones y un 6,5 % de references).

  E1 definiciones a una linea que no nombra lo preguntado: como mucho 2 (ROJO sin el arreglo: unas 12 de 500)
  E2 references sin sus tres sitios confirmados, o con alguno dado por otro simbolo, SIN decirlo (LSP-069): como
     mucho 1 (ROJO sin la repeticion: 12 y 17 de 44; sin el aviso, una de cada dos veces)
  E3 (guarda) el editor edito de verdad, y todo se contesto

Uso:  python tests/python/test_edita_y_pregunta_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('edita_y_pregunta_138')
JAIL = os.path.join(BASE, 'jail')
D = os.path.join(JAIL, 'P')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
PUERTO = mc.puerto_libre()
TOKEN = 'test-token-edita-y-pregunta'
with open(os.path.join(os.path.dirname(EXE), 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Edita]\nToken=%s\nRoots=%s\n' % (PUERTO, TOKEN, JAIL))
proc = mc.lanza_http(EXE, None, mc.entorno(), espera_en=PUERTO)
N = 30          # las funciones de la unidad que se edita
SEGUNDOS = 30   # lo que dura la coincidencia
PAUSA = 1.0     # entre dos ediciones: la medida es con una por segundo


def cliente(nombre):
    c = mc.Http(PUERTO, TOKEN, t=120)
    c.session(nombre)
    return c


def u_editada():
    a = ['unit UEd;', '', 'interface', '', '// marca', '']
    a += ['function Fun%d(A: Integer): Integer;' % i for i in range(N)]
    a += ['', 'implementation', '']
    for i in range(N):
        a += ['function Fun%d(A: Integer): Integer;' % i, 'var', '  Loc%d: Integer;' % i, 'begin',
              '  Loc%d := A + %d;' % (i, i), '  Result := Loc%d;' % i, 'end;', '']
    return a + ['end.', '']


USA = ['unit UUs;', '', 'interface', '', 'procedure Usa;', '', 'implementation', '', 'uses', '  UEd;', '', 'procedure Usa;',
       'begin'] + ['  Writeln(Fun%d(%d));' % (i, i) for i in range(N)] + ['end;', '', 'end.', '']
PRIMERA = USA.index('  Writeln(Fun0(0));')

try:
    c0 = cliente('monta')
    c0.call('delphi_create', {'kind': 'project-console', 'name': 'Pr', 'dir': D}, t=120)
    mc.escribe_bytes(os.path.join(D, 'UEd.pas'), '\r\n'.join(u_editada()).encode())
    mc.escribe_bytes(os.path.join(D, 'UUs.pas'), '\r\n'.join(USA).encode())
    r = c0.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(D, 'Pr.dproj'), 'paths': ['UEd.pas', 'UUs.pas']}, t=60)
    check('fixture: las dos unidades, en el proyecto', not mc.fallo(r), r[:300])
    # caliente: que lo que se mida sea la coincidencia, no el arranque
    for _ in range(20):
        j = mc.como_json(c0.call('delphi_definition', {'path': os.path.join(D, 'UUs.pas'), 'line': PRIMERA, 'character': 12}, t=120)) or {}
        if j.get('name') == 'Fun0':
            break
    check('fixture: de una en una, la definicion de Fun0 es su cabecera en la otra unidad',
          j.get('name') == 'Fun0' and 'function Fun0(' in str(j.get('text')), str(j)[:300])

    fin = time.time() + SEGUNDOS
    ediciones, defs, falsas, refs, malas, dichas, rotas = [0, 0], [0], [], [0], [], [], []

    def editor():
        s = cliente('editor')
        k = 0
        while time.time() < fin:
            k += 1
            time.sleep(PAUSA)
            if k % 2:
                r = s.call('delphi_edit', {'path': os.path.join(D, 'UEd.pas'), 'old': '// marca', 'new': '// marca\n// a\n// b\n// c'})
            else:
                r = s.call('delphi_edit', {'path': os.path.join(D, 'UEd.pas'), 'old': '// marca\n// a\n// b\n// c', 'new': '// marca'})
            ediciones[1 if mc.fallo(r) else 0] += 1

    def pregunta(q):
        s = cliente('pregunta%d' % q)
        i = q
        while time.time() < fin:
            i = (i + 7) % N
            try:
                r = s.call('delphi_definition', {'path': os.path.join(D, 'UUs.pas'), 'line': PRIMERA + i, 'character': 12})
            except Exception as e:
                rotas.append(repr(e)[:200])
                continue
            j = mc.como_json(r) or {}
            defs[0] += 1
            if not j.get('path'):
                rotas.append(r[:200])
            elif str(j.get('name')).lower() != 'fun%d' % i or 'Fun%d(' % i not in str(j.get('text')):
                falsas.append((i, j.get('line'), j.get('name'), j.get('text')))

    def usos(q):
        s = cliente('usos%d' % q)
        i = q
        while time.time() < fin:
            i = (i + 11) % N
            try:
                r = s.call('delphi_references', {'path': os.path.join(D, 'UUs.pas'), 'line': PRIMERA + i, 'character': 12})
            except Exception as e:
                rotas.append(repr(e)[:200])
                continue
            j = mc.como_json(r)
            refs[0] += 1
            if not j:
                rotas.append(r[:200])
                continue
            otros = sum(len(f['hits']) for d in j.get('rejected') or [] for f in d['files'])
            si = sum(len(f['hits']) for d in j.get('confirmed') or [] for f in d['files'])
            # (sus tres sitios: la declaracion, la cabecera del cuerpo y el uso)
            if otros or si != 3:
                (dichas if mc.es(r, 'SN_REFS_SE_MOVIO') else malas).append((i, 'confirmados', si, 'de otro simbolo', otros))

    hilos = [threading.Thread(target=editor), threading.Thread(target=pregunta, args=(1,)),
             threading.Thread(target=pregunta, args=(3,)), threading.Thread(target=usos, args=(5,))]
    for h in hilos:
        h.start()
    for h in hilos:
        h.join(SEGUNDOS + 240)
    print('  (%d ediciones, %d definition con %d falsas, %d references con %d mal sin decirlo y %d que lo dicen)'
          % (ediciones[0], defs[0], len(falsas), refs[0], len(malas), len(dichas)))
    check('E1 definition mientras otro agente edita la unidad: como mucho 2 a una linea que no nombra lo preguntado '
          '(ROJO sin el arreglo: un 2,5 %)', defs[0] > 100 and len(falsas) <= 2, (defs[0], falsas[:6]))
    check('E2 references mientras tanto: como mucho 1 sin sus tres sitios o con alguno dado por otro simbolo que no lo '
          'diga (LSP-069; ROJO sin la repeticion)', refs[0] > 20 and len(malas) <= 1, (refs[0], malas[:6], dichas[:6]))
    check('E3 (guarda) el editor edito de verdad, sin negativas, y todo se contesto',
          ediciones[0] >= 10 and ediciones[1] == 0 and not rotas, (ediciones, rotas[:4]))
finally:
    proc.kill()

mc.borra(BASE)
mc.fin('1.38: un agente edita y otro pregunta')
