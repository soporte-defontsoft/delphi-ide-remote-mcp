# -*- coding: utf-8 -*-
"""W22 de la 1.35 (R13 de vigilar): un estilo que FMX no devuelve por su nombre (otro objeto con el mismo
StyleName, un interno o un rol, va despues y gana: SC_SHADOWED del check del conversor) solo lo veia el lint
(shadowedByInnerName, D9 de la 1.29.3). set, insert, delete, clone y delphi_textedit podian crear uno y contestaban
ok. Ahora lo dicen (STYLE-082) desde la pasada del conversor que ya hacian, del fichero como queda.

  E1 insert de una parte 'lupa' dentro de editbuscar, que va despues del estilo lupa: lo dice (ROJO contra
     b3855afd: ok y nada)
  E2 control: una parte con otro nombre: nada
  E3 delphi_textedit que renombra una parte interna a 'lupa': lo dice (ROJO: nada)
  E4 clone de a como 'nuevo' (clone la pone justo detras de a), y b, que va despues, tiene una parte 'nuevo': la
     copia nace tapada y lo dice (ROJO: nada)
  E5 (ronda 7) renombrar un style (set StyleName) al nombre de una parte de un style posterior: lo dice (ROJO: solo
     STYLE-022)

Uso:  python tests/python/test_estilo_tapado_escritor_135.py [exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('estilo_tapado_escritor_135')
JAIL = os.path.join(BASE, 'jail')
# con_conversor: sin DelphiStyleConvert al lado no hay a quien preguntar (los controles pasarian sin medir)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_conversor=True)


def capa(nombre, dentro=''):
    return ("  object TLayout\r\n    StyleName = '%s'\r\n    Size.Width = 20.000000000000000000\r\n"
            "    Size.Height = 20.000000000000000000\r\n    Size.PlatformDefault = False\r\n%s  end\r\n" % (nombre, dentro))


def interno(nombre):
    return ("    object TRectangle\r\n      StyleName = '%s'\r\n      Size.Width = 10.000000000000000000\r\n"
            "      Size.Height = 10.000000000000000000\r\n      Size.PlatformDefault = False\r\n    end\r\n" % nombre)


def estilo(nombre, bloques):
    d = os.path.join(JAIL, nombre)
    os.makedirs(d)
    p = os.path.join(d, 'Prueba.style')
    with open(p, 'w', encoding='utf-8', newline='') as f:
        f.write('object TStyleContainer\r\n' + ''.join(bloques) + 'end\r\n')
    return p


INSERTA = estilo('Inserta', [capa('lupa'), capa('editbuscar', interno('iconobuscar'))])
CONTROL = estilo('Control', [capa('lupa'), capa('editbuscar', interno('iconobuscar'))])
EDITA = estilo('Edita', [capa('lupa'), capa('editbuscar', interno('iconobuscar'))])
CLONA = estilo('Clona', [capa('a'), capa('b', interno('nuevo'))])
RENOMBRA = estilo('Renombra', [capa('uno'), capa('dos', interno('fondo'))])

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='tapado', t=300)
try:
    r = srv.call('delphi_styles', {'command': 'lint', 'path': os.path.dirname(CONTROL)}, t=300)
    check('(preparacion) el fichero de partida esta limpio: nada tapado', mc.como_json(r).get('clean') is True
          and 'shadowedByInnerName' not in r, r[:300])

    r = srv.call('delphi_styles', {'command': 'insert', 'path': INSERTA, 'style': 'editbuscar',
                                   'classname': 'TRectangle', 'name': 'lupa'}, t=300)
    check('E1 insert de una parte lupa en editbuscar, detras del estilo lupa: lo dice (STYLE-082) (ROJO contra '
          'b3855afd: ok y nada)', not mc.fallo(r) and mc.es(r, 'SN_STYLES_PISADOS_AL_ESCRIBIR_FMT') and 'lupa' in r,
          r[:500])

    r = srv.call('delphi_styles', {'command': 'insert', 'path': CONTROL, 'style': 'editbuscar',
                                   'classname': 'TRectangle', 'name': 'otraparte'}, t=300)
    check('E2 control: una parte con otro nombre: nada', not mc.fallo(r)
          and not mc.es(r, 'SN_STYLES_PISADOS_AL_ESCRIBIR_FMT'), r[:400])

    r = srv.call('delphi_textedit', {'path': EDITA, 'old': "      StyleName = 'iconobuscar'",
                                     'new': "      StyleName = 'lupa'"}, t=300)
    check('E3 delphi_textedit que renombra la parte a lupa: lo dice (ROJO: nada)',
          not mc.fallo(r) and mc.es(r, 'SN_STYLES_PISADOS_AL_ESCRIBIR_FMT'), r[:500])

    r = srv.call('delphi_styles', {'command': 'clone', 'path': CLONA, 'style': 'a', 'name': 'nuevo'}, t=300)
    texto = open(CLONA, encoding='utf-8').read()
    check('E4 (preparacion) la copia nuevo esta delante de b (clone la pone detras de su original)',
          0 < texto.find("StyleName = 'nuevo'") < texto.find("StyleName = 'b'"), texto[:600])
    check('E4 clone de a como nuevo, con una parte nuevo en b detras: la copia nace tapada y lo dice (ROJO: nada)',
          not mc.fallo(r) and mc.es(r, 'SN_STYLES_PISADOS_AL_ESCRIBIR_FMT') and 'nuevo' in r, r[:500])

    r = srv.call('delphi_styles', {'command': 'set', 'path': RENOMBRA, 'style': 'uno', 'prop': 'StyleName',
                                   'value': "'fondo'"}, t=300)
    check('E5 (ronda 7) renombrar el style uno a fondo, con una parte fondo en dos detras: lo dice (ROJO: solo '
          'STYLE-022; lint si lo veia)', not mc.fallo(r) and mc.es(r, 'SN_STYLES_PISADOS_AL_ESCRIBIR_FMT')
          and 'fondo' in r, r[:500])
finally:
    srv.mata()
mc.borra(BASE)
mc.fin('lo que un escritor de .style deja tapado (W22 de la 1.35)')
