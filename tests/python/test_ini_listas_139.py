# -*- coding: utf-8 -*-
"""Las listas largas del settings.ini (David, 27-dic-2026: "se me esta empezando a hacer dificil leer los proyectos que
tengo puestos ... uno debajo del otro con un salto de Enter"). Una lista - Roots, ReadOnlyPaths, DbAllowedProjects... -
sigue en la linea de debajo tras un ';'. El ';' es el que separa, como siempre, y el Enter solo ordena (David: "sin el no.
Vamos a respetar el punto y coma"): en una linea puede haber una entrada o varias.
TIniFile lee en un hueco de 2.048 caracteres: una linea mas larga se cortaba CALLADA, y la ultima carpeta quedaba a
medias o, si el corte caia tras una carpeta, mas ANCHA de lo escrito.

  L1 una linea de mas de 2.047: todas las raices (ROJO con la 1.38: faltaban las ultimas)
  L2 ...y ninguna que no este escrita: la cortada tras una carpeta daba la de encima (ROJO con la 1.38)
  E1 una debajo de otra, con su ';': todas, con espacios, con '=' dentro y con tabuladores (ROJO: solo la primera)
  E2 ...DOS en la misma linea (David: "en una linea algun operador puede poner dos proyectos y tambien es valido"), y con
     Roots= vacio y las carpetas debajo (ROJO)
  E5 la forma en que lo escribio David: sin sangria, dos en una linea y la ultima sin ';', con ReadOnlyPaths detras (ROJO)
  E3 una con ';' o con '#' delante es un comentario: no entra; y una linea en blanco no corta la lista
  P1 la clave de detras de la lista se lee: ReadOnlyPaths, en varias lineas, protege la segunda igual que la primera (ROJO: con Roots= vacio, el workspace cerrado)
  C1 la lista ENTERA entre comillas, simples o dobles, como la lee Windows: una candidata de la 1.39 no las quitaba, y
     ReadOnlyPaths='docs' no protegia nada (segundo lector)
  N1 una linea suelta tras una clave que no es una lista: el arranque lo dice, sin ensenar lo que pone, y no entra
  F1 falta un ';' en Roots: lo de debajo NO se lee, como hasta hoy, y el arranque lo dice (ROJO: callaba)
  F2 falta en ReadOnlyPaths: es una proteccion que no se carga, y el workspace se CIERRA (ROJO: entraba y se escribia)
  N2 una lista bien escrita no dice nada

Uso:  python tests/python/test_ini_listas_139.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import subprocess
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('ini_listas_139')
J = os.path.join(BASE, 'jail')
SRC = sys.argv[1] if len(sys.argv) > 1 else None


def pon(*trozos):
    d = os.path.join(J, *trozos)
    os.makedirs(d, exist_ok=True)
    return d


MUCHAS = [pon('Proyecto con un nombre largo numero %03d' % i) for i in range(40)]
ANCHA = pon('Ancha')
SOLO = pon('Ancha', 'SoloEsta')
UNO, DOS, IGUAL, TAB, FUERA = pon('Uno'), pon('Dos con espacios'), pon('con=igual'), pon('Tab'), pon('Comentada')


def cortada_tras_la_carpeta():
    """MUCHAS raices en una linea, rellena para que el caracter 2.047 caiga justo detras de ANCHA."""
    linea = ''
    for r in MUCHAS:
        if len(linea) + len(r) + 1 > 1700 - len(ANCHA):
            break
        linea += r + ';'
    falta = 2047 - len(linea) - len(ANCHA) - 1
    relleno = J + '\\' + 'z' * (falta - len(J) - 1)
    linea += relleno + ';' + SOLO
    assert linea[:2047].endswith(';' + ANCHA) and linea[2047] == '\\', (len(linea), linea[2030:2060])
    return linea


INI = '\r\n'.join([
    '[Server]', 'BindIP=127.0.0.1', '',
    '[Workspace.Larga]', 'Token=t-larga', 'Roots=' + ';'.join(MUCHAS), '',
    '[Workspace.Corte]', 'Token=t-corte', 'Roots=' + cortada_tras_la_carpeta(), '',
    '[Workspace.Enter]', 'Token=t-enter', 'Roots=' + UNO + ';', '      ' + DOS + ';', '      ; ' + FUERA + ';', '  # ' + FUERA + ';', '', '\t' + TAB + ' ; ', '      ' + IGUAL,
    'AllowTests=0', '',
    '[Workspace.Puntos]', 'Token=t-puntos', 'Roots=', '  %s;%s;' % (UNO, DOS), '  %s;' % IGUAL, '  %s' % TAB,
    'ReadOnlyPaths=%s;' % os.path.join(UNO, 'docs'), '   ' + os.path.join(DOS, 'docs'), 'LibraryZone=0', '',
    '[Workspace.Pegada]', 'Token=t-pegada', 'Roots=%s;' % UNO, '%s;%s;' % (DOS, IGUAL), '%s' % TAB, 'ReadOnlyPaths=docs;otra', '',
    '[Workspace.Comillas]', 'Token=t-comillas', 'Roots="%s;%s"' % (UNO, DOS), "ReadOnlyPaths='docs;otra'", '',
    '[Workspace.Suelta]', 'Token=t-suelta', '   ' + FUERA, 'Roots=' + UNO, '',
    '[Workspace.Falta]', 'Token=t-falta', 'Roots=' + UNO, '      ' + DOS + ';', '      ' + TAB, '',
    '[Workspace.FaltaProteccion]', 'Token=t-faltap', 'Roots=%s;%s' % (UNO, DOS),
    'ReadOnlyPaths=' + os.path.join(UNO, 'docs'), '   ' + os.path.join(DOS, 'docs'), ''])
for d in (UNO, DOS):
    pon(os.path.basename(d), 'docs')


def lanza(nombre, ini):
    d = os.path.join(BASE, nombre)
    exe = mc.copia_exe(d, src=SRC)
    with open(os.path.join(d, 'settings.ini'), 'w', encoding='utf-8', newline='') as f:
        f.write(ini)
    puerto = mc.puerto_libre()
    log = os.path.join(BASE, nombre + '.log')
    with open(log, 'w') as h:
        p = mc.lanza_http(exe, puerto, mc.entorno(), stdout=h, stderr=subprocess.STDOUT)
    return d, puerto, p, log


def sesion(puerto, tok):
    cli = mc.Http(puerto, tok)
    st, h, body = cli.post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
        "protocolVersion": mc.PROTOCOLO, "capabilities": {}, "clientInfo": {"name": "inilistas", "version": "1"}}})
    sid = h.get('Mcp-Session-Id')
    if st != 200:
        return lambda tool, args: body  # un workspace cerrado (la r2, con Roots= vacio y las carpetas debajo)
    cli.rpc({"jsonrpc": "2.0", "method": "notifications/initialized"}, sid=sid)
    return lambda tool, args: cli.call(tool, args, sid=sid)


def raices(llama):
    j = mc.como_json(llama('delphi_workspace', {})) or {}
    return sorted(mc.real(r).rstrip('\\').lower() for r in j.get('roots', []))


def mismas(tiene, espera):
    """Las mismas carpetas, por el disco: la ruta corta de %TEMP% y la larga son la misma."""
    igual = lambda a, b: os.path.exists(a) and os.path.exists(b) and os.path.samefile(a, b)
    return len(tiene) == len(espera) and all(any(igual(t, e) for t in tiene) for e in espera)


d, PUERTO, proc, LOG = lanza('srv', INI)
try:
    r = raices(sesion(PUERTO, 't-larga'))
    check('L1 una linea de %d caracteres: las %d raices (ROJO con la 1.38)' % (len(';'.join(MUCHAS)), len(MUCHAS)),
          mismas(r, MUCHAS), (len(r), r[-2:]))
    r = raices(sesion(PUERTO, 't-corte'))
    check('L2 ...y ninguna mas ancha que lo escrito (ROJO con la 1.38: la carpeta de encima)',
          any(os.path.exists(x) and os.path.samefile(x, SOLO) for x in r)
          and not any(os.path.exists(x) and os.path.samefile(x, ANCHA) for x in r), r[-2:])
    enter = sesion(PUERTO, 't-enter')
    r = raices(enter)
    check('E1 una debajo de otra, con su punto y coma: todas (ROJO: solo la primera)',
          mismas(r, [UNO, DOS, TAB, IGUAL]), r)
    check('E3 la del ; delante no entra, y la linea en blanco no corta', not any('comentada' in x for x in r) and any(x.endswith('tab') for x in r), r)
    puntos = sesion(PUERTO, 't-puntos')
    r = raices(puntos)
    check('E2 dos en una linea, y con Roots= vacio y las carpetas debajo (ROJO)', mismas(r, [UNO, DOS, IGUAL, TAB]), r)
    r = raices(sesion(PUERTO, 't-pegada'))
    check('E5 sin sangria, dos en una linea y la ultima sin punto y coma (ROJO)', mismas(r, [UNO, DOS, IGUAL, TAB]), r)
    escrito = {}
    for n, c in (('uno', os.path.join(UNO, 'docs')), ('dos', os.path.join(DOS, 'docs')), ('fuera', TAB)):
        puntos('delphi_textedit', {'path': os.path.join(c, 'x.txt'), 'create': True, 'content': 'x'})
        escrito[n] = os.path.exists(os.path.join(c, 'x.txt'))
    check('P1 ReadOnlyPaths en varias lineas protege las dos (ROJO: workspace cerrado)',
          escrito == {'uno': False, 'dos': False, 'fuera': True}, escrito)
    comillas = sesion(PUERTO, 't-comillas')
    r = raices(comillas)
    comillas('delphi_textedit', {'path': os.path.join(UNO, 'docs', 'c.txt'), 'create': True, 'content': 'x'})
    comillas('delphi_textedit', {'path': os.path.join(UNO, 'c.txt'), 'create': True, 'content': 'x'})
    check('C1 la lista entera entre comillas: las raices, y docs protegida', mismas(r, [UNO, DOS])
          and not os.path.exists(os.path.join(UNO, 'docs', 'c.txt')) and os.path.exists(os.path.join(UNO, 'c.txt')), r)
    r = raices(sesion(PUERTO, 't-suelta'))
    check('N1 una linea suelta tras Token= no entra en las raices', mismas(r, [UNO]), r)
    r = raices(sesion(PUERTO, 't-falta'))
    check('F1 sin el punto y coma, lo de debajo no se lee', mismas(r, [UNO]), r)
    st, _, body = mc.Http(PUERTO, 't-faltap').post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
        "protocolVersion": mc.PROTOCOLO, "capabilities": {}, "clientInfo": {"name": "inilistas", "version": "1"}}})
    check('F2 una proteccion a la que le falta el punto y coma: el workspace, cerrado (ROJO: entraba)',
          st == 403 and mc.es(body, 'SR_SYS_WORKSPACE_CERRADO_FMT'), (st, body[:200]))
finally:
    proc.kill()
    proc.wait()
arranque = open(LOG, encoding='utf-8', errors='replace').read()
SUELTA = re.compile(mc.patron_de_formato('SL_GUARD_LINEA_SUELTA_FMT'))


def suelta(ws, clave):
    return any(ws in m.group(1) + ']' and clave == m.group(2) for m in SUELTA.finditer(arranque))


check('N1 ...y el arranque lo dice, sin ensenar lo que pone (ROJO: callaba)',
      suelta('Workspace.Suelta', 'Token') and 'Comentada' not in arranque, arranque[-900:])
check('F1 F2 ...y dice en que clave falta (ROJO: callaba)',
      suelta('Workspace.Falta]', 'Roots') and suelta('Workspace.FaltaProteccion', 'ReadOnlyPaths'), arranque[-900:])
check('N2 las listas bien escritas no dicen nada (y las otras si)', SUELTA.search(arranque) and not any(w in l for l in arranque.splitlines() if 'WARNING' in l
      for w in ('Workspace.Enter', 'Workspace.Puntos', 'Workspace.Pegada')), arranque[-900:])
mc.fin('listas del settings.ini (1.39)')
