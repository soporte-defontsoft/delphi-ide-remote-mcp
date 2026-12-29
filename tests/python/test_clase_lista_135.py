"""1.35 (W15b, informe de campo de fable, 18-dic-2026): set prop=ClassName de un campo que comparte su declaracion
en una lista de VARIAS lineas, como las escribe a mano un proyecto real (71 nombres en una sola lista, `lblA,` / ... /
`lblZ : TLabel;`).

Medido aqui antes de arreglarlo (test-mcp-server\\mide135dir\\Clase): una lista de una linea se separa bien, y si
cambian todos sus nombres tambien; pero el ULTIMO nombre de una lista de varias lineas, cuando queda otro en ella,
daba DSGN-264 (CambiaElCampo quitaba el nombre de SU linea solo con una coma en esa misma linea, y la del ultimo
esta al final de la de antes), y una tanda nombraba solo el primero que no podia; y al sacar un nombre de enmedio
su linea se quedaba vacia con la sangria.

  C1 el ultimo de una lista de varias lineas, quedando otros: sale a una declaracion suya, la lista acaba en el de
     antes con su tipo, y compila (ROJO: DSGN-264)
  C2 uno de enmedio, solo en su linea: sale, y su linea no se queda vacia con la sangria (ROJO: una linea de
     blancos)
  C3 una tanda con DOS campos que no se pueden reescribir (el tipo en su propia linea): la negativa nombra los
     DOS y no escribe nada (ROJO: solo el primero)
  C4 (guarda) uno de una lista de una linea, como antes; y todo el proyecto compila al final
  B1 (ronda 7, revisor del paisaje A) delete del ULTIMO de una lista de varias lineas: la lista acaba en el de antes
     (ROJO: DSGN-099)
  B2 delete del PRIMERO de una lista de varias lineas: sin linea de blancos, y compila (ROJO: la deja)
"""
import atexit
import glob
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('clase_lista_135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
atexit.register(mc.borra, BASE)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='clase-lista-135', t=300)

NUEVA = 'TSearchBox'  # Vcl.WinXCtrls: TSearchBox = class(TEdit), de su linea


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def campos(pas):
    """Las lineas ENTERAS de la clase del form, de la de detras de 'class(TForm)' a la de antes de 'private' (el
    ultimo trozo hasta 'private' es la sangria de su linea, no una linea en blanco)."""
    t = mc.lee(pas)
    i = t.find('class(TForm)')
    j = t.find('private', i)
    return t[i:j].split('\r\n')[1:-1]


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Lista', 'dir': JAIL})
    F = (glob.glob(os.path.join(JAIL, '*.dfm')) or [''])[0]
    P = F[:-4] + '.pas'
    DPROJ = os.path.join(JAIL, 'Lista.dproj')
    nombres = ['edA', 'edB', 'edC', 'edD', 'edE', 'edP', 'edQ', 'edR', 'edS']
    r = d(command='insert', path=F, items=[{'classname': 'TEdit', 'component': n,
                                            'props': 'Top=%d' % (10 + 25 * i)} for i, n in enumerate(nombres)])
    sueltos = ''.join('    %s: TEdit;\r\n' % n for n in nombres)
    listas = ('    edA,\r\n    edB,\r\n    edC : TEdit;\r\n'
              '    edD, edE: TEdit;\r\n'
              '    edP,\r\n    edQ\r\n      : TEdit;\r\n'
              '    edR,\r\n    edS\r\n      : TEdit;\r\n')
    texto = mc.lee(P)
    ok_fixture = not mc.fallo(r) and sueltos in texto
    if ok_fixture:
        open(P, 'w', encoding='utf-8-sig', newline='').write(texto.replace(sueltos, listas))
    ok, err = mc.build_ok(lambda tool, args, t=600: s.call(tool, args, t=t), DPROJ)
    check('fixture: nueve TEdit, sus campos en listas de varias lineas, y compila', ok_fixture and ok, (r[:200], err))

    # C1
    r = d(command='set', path=F, component='edC', prop='ClassName', value=NUEVA)
    c = campos(P)
    check('C1 el ultimo de una lista de varias lineas, quedando otros: sale a una suya y la lista acaba en el de antes '
          '(ROJO: DSGN-264)',
          not mc.fallo(r) and any(re.match(r'\s*edC: ' + NUEVA + ';', x) for x in c)
          and any(re.match(r'\s*edB\s*:\s*TEdit;', x) for x in c) and not any('edC' in x and 'TEdit' in x for x in c),
          (r[:400], c))

    # C2
    r = d(command='set', path=F, component='edA', prop='ClassName', value=NUEVA)
    c = campos(P)
    check('C2 uno de enmedio, solo en su linea: sale, y no deja una linea de blancos (ROJO: la deja)',
          not mc.fallo(r) and any(re.match(r'\s*edA: ' + NUEVA + ';', x) for x in c)
          and not any(x.strip() == '' and x != '' for x in c), (r[:300], c))

    # C3
    antes = mc.lee(P) + mc.lee(F)
    r = d(command='set', path=F, items=[{'component': 'edQ', 'prop': 'ClassName', 'value': NUEVA},
                                        {'component': 'edS', 'prop': 'ClassName', 'value': NUEVA}])
    check('C3 una tanda con dos campos que no se pueden reescribir: la negativa nombra los dos y no escribe nada '
          '(ROJO: solo el primero)',
          mc.fallo(r) and 'edQ' in r and 'edS' in r and mc.lee(P) + mc.lee(F) == antes, r[:500])

    # C4
    s.call('delphi_workspace', {})
    r = d(command='set', path=F, component='edE', prop='ClassName', value=NUEVA)
    c = campos(P)
    ok, err = mc.build_ok(lambda tool, args, t=600: s.call(tool, args, t=t), DPROJ)
    check('C4 (guarda) uno de una lista de una linea, como antes; y el proyecto compila',
          not mc.fallo(r) and any(re.match(r'\s*edD: TEdit;', x) for x in c)
          and any(re.match(r'\s*edE: ' + NUEVA + ';', x) for x in c) and ok, (r[:300], c, err))

    # B1/B2 (ronda 7): el BORRADO de un componente cuyo campo esta en una lista de varias lineas, por EL de su
    # cambio de clase (SacaNombreDeSuDeclaracion); el arreglo de W15b solo habia llegado al cambio de clase
    otros = ['edU', 'edV', 'edW', 'edX']
    r = d(command='insert', path=F, items=[{'classname': 'TEdit', 'component': n,
                                            'props': 'Top=%d' % (260 + 25 * i)} for i, n in enumerate(otros)])
    sueltos2 = ''.join('    %s: TEdit;\r\n' % n for n in otros)
    listas2 = '    edU,\r\n    edV : TEdit;\r\n    edW,\r\n    edX : TEdit;\r\n'
    texto = mc.lee(P)
    ok_b = not mc.fallo(r) and sueltos2 in texto
    if ok_b:
        open(P, 'w', encoding='utf-8-sig', newline='').write(texto.replace(sueltos2, listas2))
    r = d(command='delete', path=F, component='edV')
    c = campos(P)
    check('B1 delete del ULTIMO de una lista de varias lineas: la lista acaba en el de antes con su tipo, sin linea '
          'de blancos (ROJO: DSGN-099)',
          ok_b and not mc.fallo(r) and any(re.match(r'\s*edU\s*:\s*TEdit;', x) for x in c)
          and not any('edV' in x for x in c) and not any(x.strip() == '' and x != '' for x in c), (r[:300], c))
    r = d(command='delete', path=F, component='edW')
    c = campos(P)
    ok, err = mc.build_ok(lambda tool, args, t=600: s.call(tool, args, t=t), DPROJ)
    check('B2 delete del PRIMERO de una lista de varias lineas: sale, sin dejar una linea de blancos con su sangria, '
          'y el proyecto compila (ROJO: la deja)',
          ok_b and not mc.fallo(r) and any(re.match(r'\s*edX\s*:\s*TEdit;', x) for x in c)
          and not any('edW' in x for x in c) and not any(x.strip() == '' and x != '' for x in c) and ok,
          (r[:300], c, err))
finally:
    s.cierra()

mc.fin('1.35: el cambio de clase de un campo de una lista de varias lineas (W15b)')
