"""1.35 (Z3a#1 de la revision entera): set del tamano de la RAIZ y sus hijos anclados y alineados.

En el IDE, cambiar el ClientWidth de un form mueve un boton anclado a la derecha y ensancha un alTop, y lo
guarda asi. El juez es el escritor del IDE con el valor puesto en el form YA cargado (el ayudante, --set):
medido a mano, ClientWidth 900 -> 1000 deja un akRight de Left 500 en 600 y un alTop de Width 900 en 1000.
set de la raiz se quedaba solo con lo de la raiz y los hijos seguian como estaban; ahora lo que el cambio
hizo en OTROS se aplica como en el set de un hijo (LoQueHizoEnOtros, el de los anclados de un panel, 1.31).

  R1 ClientWidth 620 -> 900: el akRight de Left 500 a 780, el alTop y el alBottom a Width 900, y los tres en
     othersWritten (ROJO contra el build anterior: Left 500 y Width 620)
  R2 ClientHeight 420 -> 500: el alBottom de Top 320 a 400
  R3 (guarda, regla 7) set del Caption de la raiz: solo esa linea cambia, los hijos byte a byte
  R4 (D3 de la revision 3) el MISMO Caption otra vez: nada escrito y menos pasadas del ayudante que el cambio de R3
     (un set de la raiz que no cambia nada no paga el juicio SIN)
"""
import atexit
import glob
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('raiz_anclados_135')
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
os.makedirs(VCL)
atexit.register(mc.borra, BASE)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='raiz-anclados-135', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def valor(texto, componente, prop):
    """El valor de prop en el bloque de componente (su nivel propio), o None."""
    m = re.search(r'object %s: \w+\r?\n(.*?)\r?\n\s*end' % componente, texto, re.S)
    if not m:
        return None
    v = re.search(r'^\s*%s = (.*)$' % prop, m.group(1), re.M)
    return v.group(1).strip() if v else None


def hijos(texto):
    """Lo de debajo de la cabecera de la raiz y sus propiedades: los bloques de los hijos."""
    i = texto.find('  object ')
    return texto[i:] if i >= 0 else ''


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Ra', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    raiz = mc.lee(F).splitlines()[0].split()[1].rstrip(':')
    r = d(command='insert', path=F, items=[
        {'classname': 'TPanel', 'component': 'Arriba', 'props': 'Align=alTop;Height=41'},
        {'classname': 'TButton', 'component': 'Derecha', 'props': 'Left=500;Top=60;Anchors=[akTop,akRight]'},
        {'classname': 'TMemo', 'component': 'Cuerpo', 'props': 'Align=alBottom;Height=100'}])
    t = mc.lee(F)
    check('fixture: un alTop, un boton anclado a la derecha en Left 500 y un alBottom en un form de 620 x 420',
          not mc.fallo(r) and 'ClientWidth = 620' in t
          and valor(t, 'Derecha', 'Left') == '500' and valor(t, 'Cuerpo', 'Top') == '320', r[:300])

    # R1
    r = d(command='set', path=F, component=raiz, prop='ClientWidth', value='900')
    t = mc.lee(F)
    otros = ' '.join(((mc.como_json(r) or {}).get('othersWritten') or []))
    check('R1 ClientWidth 620 -> 900: el akRight a Left 780, el alTop y el alBottom a Width 900, y en othersWritten '
          '(ROJO contra el build anterior: se quedaban en 500 y 620)',
          not mc.fallo(r) and 'ClientWidth = 900' in t and valor(t, 'Derecha', 'Left') == '780'
          and valor(t, 'Arriba', 'Width') == '900' and valor(t, 'Cuerpo', 'Width') == '900'
          and all(n in otros for n in ('Derecha', 'Arriba', 'Cuerpo')),
          (r[:600], valor(t, 'Derecha', 'Left'), valor(t, 'Arriba', 'Width'), valor(t, 'Cuerpo', 'Width')))

    # R2
    r = d(command='set', path=F, component=raiz, prop='ClientHeight', value='500')
    t = mc.lee(F)
    check('R2 ClientHeight 420 -> 500: el alBottom de Top 320 a 400',
          not mc.fallo(r) and 'ClientHeight = 500' in t and valor(t, 'Cuerpo', 'Top') == '400',
          (r[:400], valor(t, 'Cuerpo', 'Top')))

    # R3 (guarda, regla 7)
    antes = mc.lee(F)
    p0 = mc.pasadas_del_ayudante(SRV)
    r = d(command='set', path=F, component=raiz, prop='Caption', value="'Otro titulo'")
    p_cambio = mc.pasadas_del_ayudante(SRV) - p0
    t = mc.lee(F)
    check('R3 (guarda) el Caption de la raiz: solo esa linea, los hijos byte a byte',
          not mc.fallo(r) and "Caption = 'Otro titulo'" in t and hijos(t) == hijos(antes), r[:400])

    # R4 (D3)
    antes = open(F, 'rb').read()
    p0 = mc.pasadas_del_ayudante(SRV)
    r = d(command='set', path=F, component=raiz, prop='Caption', value="'Otro titulo'")
    p_nada = mc.pasadas_del_ayudante(SRV) - p0
    print('NOTA: medido, pasadas del ayudante: el cambio de R3 %d, el mismo valor otra vez %d' % (p_cambio, p_nada))
    check('R4 el mismo Caption otra vez: nada escrito y menos pasadas que el cambio (sin el juicio SIN; D3)',
          not mc.fallo(r) and open(F, 'rb').read() == antes and 0 < p_cambio and p_nada < p_cambio
          and p_nada <= 1,  # (absoluto: un cambio que costara mas no la dejaria verde sin D3; ronda 5)
          (r[:300], p_cambio, p_nada))
finally:
    s.cierra()

mc.fin('1.35: set del tamano de la raiz y sus hijos anclados')
