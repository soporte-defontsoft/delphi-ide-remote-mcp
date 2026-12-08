"""1.32.0 (C9 del cierre): delphi_styles quita y anade una parte DENTRO de un estilo.

Un informe de campo (7-dic-2026): pasar una pieza de un .style del relieve al plano pedia QUITAR partes anidadas
y ANADIR otra, y delphi_styles solo tenia set (una propiedad), clone y delete de un estilo entero: se reescribia el
bloque a mano con delphi_textedit. Ahora delete con child quita esa parte (y lo de dentro) e insert anade una
(classname, su StyleName en name, props) la ultima de la parte de child o del estilo; los dos, juzgados por el lector
de FMX antes de escribir, como set.

  E1 delete con child: la parte y lo de dentro fuera; el resto del estilo igual (ROJO contra la 1.31: child no va
     con delete)
  E2 insert de una parte con sus propiedades bajo otra: escrita como la escribe el IDE, y get la ve (ROJO contra la
     1.31: no hay insert)
  E3 insert de una clase que FMX no tiene: la negativa (FMX no cargaria el estilo) y nada escrito
  E4 insert con una propiedad que la clase no publica: la negativa (FMX la ignoraria) y nada escrito
  E5 insert con un nombre que ya tiene otra parte de ese sitio: STYLE-076
  E6 (guarda, regla 7) delete sin child: el estilo entero, como antes
  E7 insert sin name: STYLE-034 habla de la PARTE nueva, y clone sin name, del ESTILO nuevo (el texto decia
     "new style" tambien en insert: Hermes con qwen4-35b-a3b-nvfp4, completo de la 1.32.0, 8-dic-2026; ROJO
     contra la candidata r4)
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('styles_partes_132')
JAIL = os.path.join(BASE, 'jail')
ST = os.path.join(JAIL, 'Styles')
os.makedirs(ST)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_conversor=True, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='styles-partes-132', t=300)
F = os.path.join(ST, 'Pieza.style')
TEXTO = ("object TStyleContainer\n"
         "  object TLayout\n"
         "    StyleName = 'botonaccion'\n"
         "    object TRectangle\n"
         "      StyleName = 'fondo'\n"
         "      Align = Client\n"
         "      object TRectangle\n"
         "        StyleName = 'canto'\n"
         "        Align = Bottom\n"
         "      end\n"
         "      object TFloatAnimation\n"
         "        StyleName = 'baja'\n"
         "        Duration = 0.200000002980232200\n"
         "        PropertyName = 'Opacity'\n"
         "        StartValue = 1.000000000000000000\n"
         "        StopValue = 0.500000000000000000\n"
         "      end\n"
         "    end\n"
         "    object TText\n"
         "      StyleName = 'text'\n"
         "    end\n"
         "  end\n"
         "  object TLayout\n"
         "    StyleName = 'otroestilo'\n"
         "  end\n"
         "end\n")
with open(F, 'w', encoding='utf-8', newline='\r\n') as f:
    f.write(TEXTO)


def st(**kw):
    kw.setdefault('path', F)
    return s.call('delphi_styles', kw, t=300)


try:
    # E1
    r = st(command='delete', style='botonaccion', child='fondo/baja')
    t = mc.lee(F)
    check('E1 delete con child: la animacion fuera con lo suyo, el resto del estilo igual (ROJO contra la 1.31: child '
          'no va con delete)',
          not mc.fallo(r) and "'baja'" not in t and 'TFloatAnimation' not in t and "'canto'" in t and "'text'" in t
          and mc.es(r, 'SN_STYLES_PARTE_BORRADA_FMT'), (r[:300], t))

    # E2
    r = st(command='insert', style='botonaccion', child='fondo', classname='TRectangle', name='borde',
           props='Fill.Color=xFF112233;Align=Top')
    g = st(command='get', style='botonaccion', child='fondo/borde')
    t = mc.lee(F)
    check('E2 insert de una parte bajo otra, con sus propiedades: escrita como el IDE, la ultima de su padre, y get la '
          've (ROJO contra la 1.31: no hay insert)',
          not mc.fallo(r) and mc.es(r, 'SN_STYLES_PARTE_INSERTADA_FMT') and "StyleName = 'borde'" in t
          and 'Fill.Color = xFF112233' in t and not mc.fallo(g) and 'TRectangle' in g
          and t.index("'canto'") < t.index("'borde'") < t.index("'text'"), (r[:300], g[:300], t))

    # E3
    antes = open(F, 'rb').read()
    r = st(command='insert', style='botonaccion', classname='TRectanguloQueNoExiste', name='raro')
    check('E3 insert de una clase que FMX no tiene: la negativa del lector de FMX, que la nombra, y nada escrito',
          (mc.abre(r, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') or mc.abre(r, 'SR_STYLES_PARTE_NO_CARGARIA_FMT'))
          and 'TRectanguloQueNoExiste' in r and open(F, 'rb').read() == antes, r[:300])

    # E4
    r = st(command='insert', style='botonaccion', classname='TRectangle', name='malo', props='Inventada=1')
    check('E4 insert con una propiedad que la clase no publica: la negativa de FMX (la ignoraria) y nada escrito',
          (mc.abre(r, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') or mc.abre(r, 'SR_STYLES_PARTE_NO_CARGARIA_FMT'))
          and 'Inventada' in r and open(F, 'rb').read() == antes, r[:300])

    # E5
    r = st(command='insert', style='botonaccion', child='fondo', classname='TRectangle', name='borde')
    check('E5 insert con el nombre de otra parte del mismo sitio: STYLE-076 y nada escrito',
          mc.abre(r, 'SR_STYLES_PARTE_YA_ESTA_FMT') and open(F, 'rb').read() == antes, r[:300])

    # E6
    r = st(command='delete', style='otroestilo')
    t = mc.lee(F)
    check('E6 (guarda) delete sin child: el estilo entero, como antes',
          not mc.fallo(r) and "'otroestilo'" not in t and "'botonaccion'" in t and mc.es(r, 'SN_STYLES_DELETED_FMT'),
          (r[:300], t))

    # E7
    antes = open(F, 'rb').read()
    r = st(command='insert', style='botonaccion', classname='TRectangle')
    r2 = st(command='clone', style='botonaccion')
    check('E7 insert sin name: STYLE-034 nombra la parte nueva, y clone sin name el estilo nuevo; nada escrito',
          mc.abre(r, 'SR_STYLES_NEED_NAME_FMT') and 'new part' in r and 'new style' not in r
          and mc.abre(r2, 'SR_STYLES_NEED_NAME_FMT') and 'new style' in r2 and open(F, 'rb').read() == antes,
          (r[:300], r2[:300]))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.32.0: delphi_styles quita y anade partes dentro de un estilo')
