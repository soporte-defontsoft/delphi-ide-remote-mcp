# -*- coding: utf-8 -*-
"""A24 de la 1.36 (informe de campo de fable, VM 13.2, 19-dic-2026): crear un style de primer nivel desde cero en
delphi_styles. insert metia siempre una PARTE dentro de un style; fable lo rodeo con clone de uno parecido y borrando
sus partes. Ahora insert SIN style crea un style nuevo dentro del TStyleContainer, por el mismo escritor y el mismo
juez de FMX que una parte.

  N1 insert sin style (TLayout, name=miboton, props): STYLE-086, un objeto de primer nivel nuevo dentro del
     contenedor, al final, y view lo lista (ROJO contra la 1.35.0: STYLE-031 "Missing style")
  N2 ...y se le anaden partes con insert style=miboton: STYLE-079
  N3 el nombre de otro style del fichero: STYLE-007 y nada escrito
  N4 child sin style: STYLE-031 y nada escrito
  N5 un fichero que no empieza por TStyleContainer (la forma de dos Samples de C++): STYLE-085 y nada escrito
  N6 una propiedad que la clase no tiene: negada como set (FMX la ignoraria) y nada escrito
  N7 lint del fichero como queda: limpio, y el style nuevo, contado

Uso:  python tests/python/test_estilo_nuevo_136.py [exe]
"""
import os, sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('estilo_nuevo_136')
JAIL = os.path.join(BASE, 'jail')
# con_conversor: el juez de FMX (DelphiStyleConvert) al lado, como en produccion
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None, con_conversor=True)


def capa(nombre):
    return ("  object TLayout\r\n    StyleName = '%s'\r\n    Size.Width = 20.000000000000000000\r\n"
            "    Size.Height = 20.000000000000000000\r\n    Size.PlatformDefault = False\r\n  end\r\n" % nombre)


def fichero(carpeta, texto):
    d = os.path.join(JAIL, carpeta)
    os.makedirs(d)
    p = os.path.join(d, 'Prueba.style')
    with open(p, 'w', encoding='utf-8', newline='') as f:
        f.write(texto)
    return p


def bytes_de(p):
    return open(p, 'rb').read()


NUEVO = fichero('Nuevo', 'object TStyleContainer\r\n' + capa('uno') + capa('dos') + 'end\r\n')
SIN_CONTENEDOR = fichero('SinContenedor', "object _1: TLayout\r\n  StyleName = 'suelto'\r\nend\r\n")

srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='estilonuevo', t=300)
try:
    r = srv.call('delphi_styles', {'command': 'insert', 'path': NUEVO, 'classname': 'TLayout', 'name': 'miboton',
                                   'props': 'Size.Width=120;Size.Height=40'}, t=300)
    texto = open(NUEVO, encoding='utf-8', newline='').read()  # sin newline='' Python cambia CRLF por LF
    check('N1 insert sin style: un style NUEVO de primer nivel (ROJO contra la 1.35.0: STYLE-031)',
          mc.abre(r, 'SN_STYLES_ESTILO_INSERTADO_FMT') and "\r\n  object TLayout\r\n    StyleName = 'miboton'" in texto
          and texto.find("StyleName = 'dos'") < texto.find("StyleName = 'miboton'")
          and texto.rstrip().endswith('end'), (r[:400], texto[-400:]))
    r = srv.call('delphi_styles', {'command': 'view', 'path': NUEVO}, t=120)
    check('N1b ...y view lo lista entre los styles', '"miboton"' in r and (mc.como_json(r) or {}).get('count') == 3, r[:400])

    r = srv.call('delphi_styles', {'command': 'insert', 'path': NUEVO, 'style': 'miboton', 'classname': 'TRectangle',
                                   'name': 'background'}, t=300)
    check('N2 ...y se le anaden partes con insert style=miboton (STYLE-079)',
          mc.abre(r, 'SN_STYLES_PARTE_INSERTADA_FMT') and "StyleName = 'background'" in mc.lee(NUEVO), r[:400])

    antes = bytes_de(NUEVO)
    r = srv.call('delphi_styles', {'command': 'insert', 'path': NUEVO, 'classname': 'TLayout', 'name': 'uno'}, t=300)
    check('N3 el nombre de otro style del fichero: STYLE-007 y nada escrito',
          mc.abre(r, 'SR_STYLES_NAME_TAKEN_FMT') and bytes_de(NUEVO) == antes, r[:300])

    r = srv.call('delphi_styles', {'command': 'insert', 'path': NUEVO, 'child': 'background', 'classname': 'TText',
                                   'name': 'texto'}, t=300)
    check('N4 child sin style: STYLE-031 y nada escrito',
          mc.abre(r, 'SR_STYLES_NEED_STYLE') and bytes_de(NUEVO) == antes, r[:300])

    antes_sc = bytes_de(SIN_CONTENEDOR)
    r = srv.call('delphi_styles', {'command': 'insert', 'path': SIN_CONTENEDOR, 'classname': 'TLayout',
                                   'name': 'otro'}, t=300)
    check('N5 un fichero que no empieza por TStyleContainer: STYLE-085 y nada escrito',
          mc.abre(r, 'SR_STYLES_SIN_CONTENEDOR_FMT') and bytes_de(SIN_CONTENEDOR) == antes_sc, r[:300])

    r = srv.call('delphi_styles', {'command': 'insert', 'path': NUEVO, 'classname': 'TLayout', 'name': 'malo',
                                   'props': 'NoExisteEstaProp=1'}, t=300)
    check('N6 una propiedad que la clase no tiene: negada como set y nada escrito',
          mc.abre(r, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') and bytes_de(NUEVO) == antes, r[:400])

    r = srv.call('delphi_styles', {'command': 'lint', 'path': NUEVO}, t=300)
    j = mc.como_json(r) or {}
    check('N7 lint del fichero como queda: limpio, y el style nuevo contado', j.get('clean') is True
          and j.get('styleNames') == 3, r[:500])
finally:
    srv.mata()
mc.borra(BASE)
mc.fin('un style nuevo de primer nivel con insert sin style (A24 de la 1.36)')
