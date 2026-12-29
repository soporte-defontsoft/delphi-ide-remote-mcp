"""1.38 (R4): el PRIMER .style de un proyecto lo crea delphi_styles insert, con su estilo dentro.

insert sin style crea un estilo de primer nivel (1.36), pero el fichero tenia que existir y empezar por un
TStyleContainer (STYLE-001, STYLE-085), y ninguna de las dos decia como se siembra: en el completo de la 1.37 un modelo
leyo un .style de Redist y escribio la raiz con delphi_textedit, unas seis llamadas.

  N1 insert sin style en un .style que no esta: el fichero nuevo, con su contenedor y el estilo, y lo dice (ROJO: STYLE-001)
  N2 el siguiente estilo va al mismo fichero, y view y lint lo leen
  N3 con acentos en el nombre: se lee igual
  N4 lo que FMX no cargaria no deja un fichero a medias
  N5 en una carpeta que no esta, la crea con el; (guarda) los demas comandos sobre uno que no esta: STYLE-001
  N6 (guarda) fuera de la jaula: negado, y nada escrito

Uso:  python tests/python/test_primer_style_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('primer_style_138')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
D = os.path.join(JAIL, 'estilos')
os.makedirs(D)
os.makedirs(FUERA)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), con_conversor=True, con_render=True), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='primer-138', t=200)


def styles(cmd, path, **k):
    return s.call('delphi_styles', dict({'command': cmd, 'path': path}, **k), t=120)


try:
    f = os.path.join(D, 'App.style')
    r = styles('insert', f, name='tarjeta', classname='TLayout', props='Align=Center;Size.Width=120')
    t = mc.lee(f) if os.path.exists(f) else ''
    L = t.splitlines()
    check('N1 el fichero nace con su TStyleContainer y el estilo dentro (ROJO en la 1.37: STYLE-001)',
          L[:3] == ['object TStyleContainer', '  object TLayout', "    StyleName = 'tarjeta'"] and L[-2:] == ['  end', 'end'], (r[:300], t))
    check('N1 ...y lo dice: STYLE-090 y STYLE-086', mc.es(r, 'SN_STYLES_FICHERO_NUEVO_FMT') and 'App.style is a new file' in r and mc.es(r, 'SN_STYLES_ESTILO_INSERTADO_FMT'), r[:400])
    r = styles('insert', f, name='boton', classname='TRectangle', props='Fill.Color=xFF204060')
    check('N2 el siguiente, en el mismo, sin decir que es nuevo', mc.es(r, 'SN_STYLES_ESTILO_INSERTADO_FMT') and not mc.es(r, 'SN_STYLES_FICHERO_NUEVO_FMT'), r[:300])
    v = styles('view', f)
    li = styles('lint', D)
    check('N2 view los da y lint no se queja', 'tarjeta' in v and 'boton' in v and mc.como_json(li).get('clean') is True,
          (v[:300], li[:300]))
    g = os.path.join(D, 'Acentos.style')
    r = styles('insert', g, name='sección_año', classname='TLayout')
    check('N3 con acentos en el nombre: view lo lee igual', mc.es(r, 'SN_STYLES_FICHERO_NUEVO_FMT') and 'sección_año' in str(mc.como_json(styles('view', g)) or styles('view', g)), (r[:300], styles('view', g)[:300]))
    m = os.path.join(D, 'Mala.style')
    r = styles('insert', m, name='x', classname='TNoExisteEnFmx')
    check('N4 una clase que FMX no tiene: negado y sin fichero', mc.abre(r, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') and not os.path.exists(m), r[:300])
    r = styles('insert', m, name='x', classname='TLayout', props='NoEsta=1')
    check('N4 una propiedad que no tiene: lo mismo', mc.abre(r, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') and not os.path.exists(m), r[:300])
    n = os.path.join(JAIL, 'nueva', 'de dos', 'A.style')
    r = styles('insert', n, name='x', classname='TNoExisteEnFmx')
    check('N4 en una carpeta que no esta, negado: ni la carpeta', mc.abre(r, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') and not os.path.exists(os.path.join(JAIL, 'nueva')), r[:300])
    r = styles('insert', n, name='x', classname='TLayout')
    check('N5 en una carpeta que no esta: la crea con el fichero (ROJO: STYLE-001; Haiku, cuatro intentos)',
          mc.es(r, 'SN_STYLES_FICHERO_NUEVO_FMT') and os.path.isfile(n), r[:300])
    for c, k in (('view', {}), ('get', {'style': 'x'}), ('insert', {'style': 'x', 'name': 'y', 'classname': 'TLayout'}),
                 ('clone', {'style': 'x', 'name': 'y'})):
        r = styles(c, m, **k)
        check('N5 (guarda) %s sobre uno que no esta: STYLE-001' % c, mc.es(r, 'SR_STYLES_MISSING_FMT') and not os.path.exists(m), r[:200])
    r = styles('insert', os.path.join(D, 'A.txt'), name='x', classname='TLayout')
    check('N5 (guarda) un .txt no es un .style', mc.abre(r, 'SR_STYLES_MISSING_FMT') and not os.path.exists(os.path.join(D, 'A.txt')), r[:200])
    z = os.path.join(FUERA, 'Z.style')
    r = styles('insert', z, name='x', classname='TLayout')
    check('N6 (guarda) fuera de la jaula: negado y nada escrito', mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT') and not os.path.exists(z), r[:200])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.38: el primer .style')
