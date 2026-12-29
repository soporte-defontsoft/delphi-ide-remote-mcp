"""1.38: el tamano y las demas propiedades de la RAIZ de un form VCL, lo que encontro el revisor de la 1.38 (23-dic-2026).
Mide el .dfm que queda, no lo que dice la respuesta. Rojos contra el commit 80950d42.

  T1 un form mas ancho o mas alto que el escritorio de la sesion guarda lo pedido (ROJO: recortado al escritorio; en el
     servicio, la sesion 0, es de 1024 x 768: medido en produccion, un form de 1600 dejaba 1028 en sus alineados)
  T2 ...y con un ClientWidth asi, su panel alineado arriba mide lo mismo que el form
  T3 Width y un evento en la misma llamada: los dos (ROJO: el Width se perdia, "el valor que ya da su clase")
  T4 un form HEREDADO: set Width escribe el ClientWidth que le toca, y el suyo de antes cambia (ROJO: un Width que no hace
     nada, con ok); el anclado a su derecha se mueve
  T5 ...y un valor que es el de la clase pero tapa el del ancestro (Color = clBtnFace sobre uno rojo) se queda
  T6 repetir un tamano: nada se escribe, y no se dice que se guarde en otra linea

Uso:  python tests/python/test_raiz_tamano_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('raiz_tamano_138')
J = os.path.join(BASE, 'jail')
os.makedirs(J)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True), mc.entorno({'DELPHI_MCP_ROOTS': J}),
             nombre='raiz-tamano-138', t=300)
A = os.path.join(J, 'App')
P = os.path.join(A, 'App.dproj')


def f(n):
    return os.path.join(A, n + '.dfm')


def pon(form, **kw):
    """(respuesta JSON o {}, texto de la respuesta) de un set en la raiz de ese form."""
    r = s.call('delphi_designer', dict(kw, command='set', path=f(form), component='Form' + form[1:]), t=300)
    return (mc.como_json(r) or {}) if not mc.fallo(r) else {}, r


def de(form, prop, sangria='  '):
    """El valor de una propiedad con esa sangria (dos = la raiz); None si no la escribe."""
    m = re.search(r'^%s%s = (.*?)\r?$' % (sangria, prop), mc.lee(f(form)), re.M)
    return m.group(1) if m else None


def tambien(j):
    """Todo lo que una respuesta da por escrito "ademas" (alsoWritten), este donde este."""
    if isinstance(j, dict):
        return [x for k, v in j.items() for x in (v if k == 'alsoWritten' and isinstance(v, list) else tambien(v))]
    if isinstance(j, list):
        return [x for v in j for x in tambien(v)]
    return []


try:
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': A}, t=180)
    for n in ('A', 'B', 'C', 'Rojo'):
        r = s.call('delphi_create', {'kind': 'form-vcl', 'name': 'U' + n, 'project': P, 'formname': 'Form' + n}, t=180)
        check('fixture: el form %s' % n, not mc.fallo(r), r[:200])
    r = mc.espera_info(s.call, {'command': 'info', 'classname': 'TPanel'})
    check('fixture: la tabla VCL del disenador', mc.tabla_lista(r), r[:200])

    # ---- T1, T2
    j, r = pon('UA', props='Width=8000;Height=6000')
    ancho, alto = int(de('UA', 'ClientWidth') or 0), int(de('UA', 'ClientHeight') or 0)
    check('T1 un form mas grande que el escritorio guarda lo pedido, menos su marco (ROJO: el del escritorio)',
          7900 < ancho < 8000 and 5900 < alto < 6000 and de('UA', 'Width') is None, (ancho, alto, r[:400]))
    check('T1 ...y lo que storedIn ya dice no sale otra vez como escrito "ademas" (ROJO en la r14: alsoWritten traia ClientWidth y no ClientHeight)',
          'storedIn' in r and not [x for x in tambien(j) if str(x).startswith('Client')], (tambien(j), r[:500]))
    r = s.call('delphi_designer', {'command': 'insert', 'path': f('UA'), 'classname': 'TPanel', 'component': 'Banda',
                                   'props': 'Align=alTop;Height=30'}, t=300)
    check('T2 un panel alineado arriba, insertado, mide lo que el form (ROJO: el escritorio)',
          de('UA', 'Width', '    ') == str(ancho), (de('UA', 'Width', '    '), r[:300]))
    j, r = pon('UA', prop='ClientWidth', value='9000')
    check('T2 ...y al ensanchar el form, tambien (ROJO)', de('UA', 'ClientWidth') == '9000' and de('UA', 'Width', '    ') == '9000',
          (de('UA', 'Width', '    '), r[:300]))

    # ---- T3
    s.call('delphi_edit', {'path': os.path.join(A, 'UC.pas'), 'insert': 'metodo', 'inclass': 'TFormC', 'visibility': 'published',
                           'code': 'procedure FormCreate(Sender: TObject);\nbegin\nend;'}, t=60)
    j, r = pon('UC', props='Width=800;OnCreate=FormCreate')
    check('T3 Width y un evento en la misma llamada: los dos (ROJO: el Width se perdia)',
          de('UC', 'OnCreate') == 'FormCreate' and 760 < int(de('UC', 'ClientWidth') or 0) < 800 and 'storedIn' in r
          and mc.no_es(r, 'SN_DESIGNER_IDE_NO_GUARDA_FMT'), (de('UC', 'ClientWidth'), r[:600]))
    ancho800 = de('UC', 'ClientWidth')

    # ---- T4, T5
    pon('URojo', prop='Color', value='clRed')
    r = s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UHijo', 'project': P, 'formname': 'FormHijo', 'ancestor': 'TFormRojo'}, t=180)
    check('fixture: un form que hereda', not mc.fallo(r) and mc.lee(f('UHijo')).startswith('inherited '), r[:300])
    r = s.call('delphi_designer', {'command': 'insert', 'path': f('UHijo'), 'classname': 'TButton', 'component': 'BDer',
                                   'props': 'Left=500;Top=20;Anchors=[akTop,akRight]'}, t=300)
    check('fixture: un boton anclado a la derecha', de('UHijo', 'Left', '    ') == '500', r[:300])
    j, r = pon('UHijo', prop='Width', value='800')
    check('T4 heredado: set Width escribe su ClientWidth, y ningun Width (ROJO: Width = 800, que no hace nada)',
          de('UHijo', 'ClientWidth') == ancho800 and de('UHijo', 'Width') is None and 'storedIn' in r, (mc.lee(f('UHijo'))[:300], r[:500]))
    check('T4 ...y el anclado a la derecha se mueve lo mismo',
          int(de('UHijo', 'Left', '    ') or 0) == 500 + int(ancho800) - 620, de('UHijo', 'Left', '    '))
    j, r = pon('UHijo', props='Color=clBtnFace;Width=900')
    check('T5 heredado: el color de la clase, que tapa el rojo del ancestro, se queda; y el ancho cambia',
          de('UHijo', 'Color') == 'clBtnFace' and int(de('UHijo', 'ClientWidth') or 0) == int(ancho800) + 100, (mc.lee(f('UHijo'))[:300], r[:500]))

    # ---- T6
    pon('UB', prop='Width', value='800')
    antes = mc.lee(f('UB'))
    j, r = pon('UB', prop='Width', value='800')
    check('T6 el mismo ancho otra vez: nada se escribe y se dice', mc.lee(f('UB')) == antes and mc.es(r, 'SN_DESIGNER_NADA_CAMBIA_FMT')
          and 'storedIn' not in j, r[:600])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.38: el tamano de la raiz de un form VCL')
