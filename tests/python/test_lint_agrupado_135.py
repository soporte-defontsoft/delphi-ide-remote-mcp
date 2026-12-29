# -*- coding: utf-8 -*-
"""1.35, el lint de un form con el MISMO aviso en muchas lineas (plan de la 1.35, visto en vivo en el cierre de la
1.34: ~28 avisos iguales - una propiedad que la clase no publica en esta maquina, en cada componente de esa clase -
en CADA respuesta de un set, ~12 KB). El mismo aviso en varias lineas es UNA entrada con cuantas y cuales
(SF_DSGN_LINEAS_AVISO_FMT); uno solo sigue con su linea citada (SF_DSGN_LINEA_AVISO_FMT).

  G1 lint: los tres ExecuteKey, una entrada "3 lines (a, b, c)", y ninguna linea suelta de ExecuteKey
  G2 lint: el Captoin, distinto, con su linea como siempre
  G3 un set en ese form: el lint de su respuesta, agrupado igual
  G4 el control: un form con UN ExecuteKey, su linea como siempre (sin "lines")
  G5 el titular (DSGN-038) cuenta ENTRADAS: la agrupada y la suelta son 2
  G6 el MISMO form, lint 8 veces a la vez por HTTP: las 8 respuestas iguales a la de en serie

Uso:  python tests/python/test_lint_agrupado_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('lint_agrupado_135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None, con_render=True)


def escribe(nombre, texto):
    p = os.path.join(JAIL, nombre)
    open(p, 'w', encoding='ascii', newline='\r\n').write(texto)
    return p


def boton(n, extra):
    return ("  object Button%d: TButton\n    Left = 8\n    Top = %d\n    Width = 75\n    Height = 25\n"
            "    Caption = 'B%d'\n%s    TabOrder = %d\n  end\n" % (n, 8 + 30 * n, n, extra, n))


def par(unidad, botones):
    campos = ''.join('    Button%d: TButton;\n' % n for n, _ in botones)
    escribe(unidad + '.pas', 'unit %s;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;'
            '\n\ntype\n  TForm%s = class(TForm)\n%s  end;\n\nvar\n  Form%s: TForm%s;\n\nimplementation\n\n'
            '{$R *.dfm}\n\nend.\n' % (unidad, unidad, campos, unidad, unidad))
    dfm = ("object Form%s: TForm%s\n  Left = 0\n  Top = 0\n  Caption = 'Form%s'\n  ClientHeight = 200\n"
           "  ClientWidth = 300\n%send\n" % (unidad, unidad, unidad, ''.join(boton(n, e) for n, e in botones)))
    return escribe(unidad + '.dfm', dfm)


def lineas_con(ruta, texto):
    """Las lineas (1-based) del fichero que llevan el texto."""
    return [i + 1 for i, l in enumerate(mc.lee(ruta).split('\r\n')) if texto in l]


def sueltas_con(r, texto):
    """Las entradas del lint con una sola linea citada ('  line N: ...') que llevan el texto. De un set, las de su
    campo lint: su respuesta es un JSON de una linea, y de el no salia ninguna (revisor de baterias de la 1.38)."""
    if r.lstrip().startswith('{'):
        r = '\n'.join(str(l) for l in mc.como_json(r)['lint'])
    return [l for l in r.replace('\r\n', '\n').split('\n') if l.lstrip().startswith('line ') and texto in l]


TECLA = '    ExecuteKey = 13\n'
MUCHOS = par('Muchos', [(1, TECLA), (2, TECLA), (3, TECLA), (4, "    Captoin = 'x'\n")])
UNO = par('Uno', [(1, TECLA)])

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='lint-agrupado-135', t=300)
try:
    for fw, rt in mc.espera_tablas(srv.call):
        assert mc.tabla_lista(rt), (fw, rt[:300])
    teclas = lineas_con(MUCHOS, 'ExecuteKey')
    # la entrada agrupada, por su formato del catalogo (SF_DSGN_LINEAS_AVISO_FMT): a mano, una redaccion nueva
    # dejaba vacia la negativa de G4 (revisor de la 1.35)
    # (desde la cuenta: la sangria del principio no la lleva el JSON de la respuesta de un set)
    grupo = '3' + mc.trozo_de_formato('SF_DSGN_LINEAS_AVISO_FMT', 1, ', '.join(str(n) for n in teclas))
    r = srv.call('delphi_designer', {'command': 'lint', 'path': MUCHOS})
    entrada = next((l for l in r.replace('\r\n', '\n').split('\n') if grupo in l), '')
    check('G1 lint: los tres ExecuteKey en UNA entrada con sus lineas (la de ExecuteKey), ninguna suelta',
          len(teclas) == 3 and r.count(grupo) == 1 and 'ExecuteKey' in entrada and not sueltas_con(r, 'ExecuteKey'),
          (teclas, r[:900]))
    captoin = lineas_con(MUCHOS, 'Captoin')
    check('G2 lint: el aviso distinto (Captoin), con su linea como siempre',
          len(captoin) == 1 and len(sueltas_con(r, 'Captoin')) == 1 and ('line %d:' % captoin[0]) in r, r[:900])
    # el titular (DSGN-038) cuenta ENTRADAS: la agrupada y la suelta son 2, no 4 (revisores de la 1.35: cambio
    # de lo que cuenta, dicho y medido aqui)
    cab = re.search(mc.patron_de_formato('SN_DESIGNER_LINT_BAD_FMT', r'(.+?)'), r)
    check('G5 el titular del lint cuenta las ENTRADAS (2: la agrupada y la suelta)',
          cab is not None and cab.group(1).strip() == '2', (cab.group(0)[:120] if cab else None, r[:300]))
    r = srv.call('delphi_designer', {'command': 'set', 'path': MUCHOS, 'component': 'Button4', 'prop': 'Tag',
                                     'value': '7'})
    check('G3 un set en ese form: el lint de su respuesta, agrupado igual',
          not mc.fallo(r) and 'Tag = 7' in mc.lee(MUCHOS) and r.count(grupo) == 1 and not sueltas_con(r, 'ExecuteKey'),
          r[:900])
    uno = lineas_con(UNO, 'ExecuteKey')
    r = srv.call('delphi_designer', {'command': 'lint', 'path': UNO})
    check('G4 el control: UN ExecuteKey, su linea citada como siempre (sin "lines")',
          len(uno) == 1 and ('line %d:' % uno[0]) in r and mc.trozo_de_formato('SF_DSGN_LINEAS_AVISO_FMT', 1) not in r,
          r[:600])
    # G6 el MISMO form, lint 8 veces A LA VEZ por HTTP: lo de cada pasada (las regex compiladas, la agrupacion,
    # la memoria de la llamada) es suyo, y las 8 respuestas son la de en serie (revisor de baterias de la 1.35)
    srv.cierra()
    TOKEN = 'lint-agrupado'
    with open(os.path.join(BASE, 'srv', 'settings.ini'), 'w') as f:
        f.write('[Workspace.Lint]\nToken=%s\nRoots=%s\n' % (TOKEN, JAIL))
    PORT = mc.puerto_libre()
    proc = mc.lanza_http(EXE, PORT, mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
    try:
        cli = mc.Http(PORT, TOKEN, t=300)
        cli.session('la-serie')
        serie = cli.call('delphi_designer', {'command': 'lint', 'path': MUCHOS}, 300)
        paralelas = mc.en_paralelo(PORT, TOKEN, 'delphi_designer', [{'command': 'lint', 'path': MUCHOS}] * 8,
                                   hilos=8, t=300, nombre='lint-agrupado')
        distintas = [p[:300] for p in paralelas if p != serie]
        check('G6 el mismo form, lint 8 veces a la vez: las 8 respuestas iguales a la de en serie, agrupada',
              serie.count(grupo) == 1 and len(paralelas) == 8 and not distintas, (serie[:300], distintas[:2]))
    finally:
        proc.kill()
        proc.wait()
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('lint agrupado de la 1.35')
