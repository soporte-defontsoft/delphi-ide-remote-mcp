"""1.35: check-binding sin la tabla del disenador dice que no se sabe, no que la herencia salga de la unidad.

Medido el 16-dic-2026 (F1 de la 1.35, sonda_cadena): con la tabla generandose, check-binding de un frame decia
DSGN-033 "the inheritance goes outside this unit (TFichaArticulo -> TFrame)" y en el servicio, con su tabla, no lo
decia. La cadena no era del motor: DeLaInstalacion preguntaba a la tabla SIN esperarla y, sin ella, tomaba TFrame por
una base del usuario en otra unidad. Ahora sin tabla se dice ASI (DSGN-267, con la razon de MetaTable), y con ella,
nada.

  B1 un servidor con su cache VACIA (la tabla por generar) y un form que hereda de TForm: check-binding al momento
     dice DSGN-267, no DSGN-033 (ROJO contra la 1.34: DSGN-033 con "-> TForm")
  B2 con la tabla ya lista, el mismo form: sin nota de "a medias" (TForm es de la instalacion)
"""
import atexit
import glob
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('binding_sin_tabla_135')
atexit.register(mc.borra, BASE)  # tambien si algo lanza a mitad (revisor de la 1.35)
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
CACHE = os.path.join(BASE, 'cache')
os.makedirs(VCL)
os.makedirs(CACHE)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
# su cache, VACIA: la tabla del disenador se genera desde cero (la de las baterias ya la tiene)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'LOCALAPPDATA': CACHE}), nombre='binding-sin-tabla-135', t=300)

try:
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Bt', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]

    # B1
    r = s.call('delphi_designer', {'command': 'check-binding', 'path': F})
    j = mc.como_json(r) or {}
    nota = str(j.get('partialNote', ''))
    # que la tabla NO estaba, medido aparte y en el DISCO: la tabla solo pasa de no estar a estar, asi que si
    # DESPUES aun no hay fichero, tampoco estaba para check-binding. Sin esto, un arreglo que no dijera nada sin
    # tabla dejaba B1 sin medir y la bateria verde (revisor de la 1.35). Se preguntaba a info, que ESPERA la tabla
    # hasta 30 s: con la maquina libre se genera en 28 y B1 no se media nunca (la puerta de la 1.37, 22-dic-2026)
    version = (mc.como_json(s.call('delphi_workspace', {})) or {}).get('activeDelphi') or ''
    patron = mc.patron_de_tablas(version, 'vcl')
    if version and not [f for _d, _s, fs in os.walk(CACHE) for f in fs if patron.match(f)]:
        check('B1 sin tabla todavia, la herencia que para en TForm: DSGN-267 (no se sabe, y por que), no DSGN-033 '
              '(ROJO contra la 1.34)', mc.es(nota, 'SN_DESIGNER_BINDING_SIN_TABLA_FMT'), r[:500])
    else:
        print('NOTA: B1 no se mide: la tabla ya estaba cuando llego check-binding (%s)' % r[:200])

    # B2
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        pass
    r = s.call('delphi_designer', {'command': 'check-binding', 'path': F})
    j = mc.como_json(r) or {}
    check('B2 con la tabla, el mismo form: sin nota de "a medias" (TForm es de la instalacion)',
          not mc.fallo(r) and not j.get('partialNote') and j.get('clean') is True, r[:500])
finally:
    s.cierra()

mc.fin('1.35: check-binding sin la tabla del disenador')
