# -*- coding: utf-8 -*-
"""R1 de los revisores de la 1.33: las puertas del build preguntan que compila un proyecto a SU <MainSource>.

Preguntaban a DprDe, que solo mira el NOMBRE del .dproj (<nombre>.dpr, o .dpk si no hay .dpr). msbuild compila
el <MainSource>. Medido el 10-dic-2026 contra produccion (test-mcp-server\\MideP1133): un AppP1.dproj subido sin
AppType y con <MainSource>SondaP1Pkg.dpk</MainSource> salia hacia dcc64 con -LE/-LN de
Users\\Public\\...\\Bpl y Dcp: un .dpk que compilara dejaba su .bpl y su .dcp FUERA de las raices. Y los IN de un
<MainSource>..\\Otro\\Main.dpr no los juzgaba nadie (lectura fuera). Ahora todas las preguntas de "que compila"
van por FuentesDelProyecto / FuentePrincipalDe (Lsp.Dproj); DprDe queda para lo que se crea.

El .dpk de K1 va ROTO a proposito: ni contra la 1.32.0 escribe nada fuera (dcc para antes).

  K1 .dproj sin AppType con <MainSource>Pkg.dpk: el build suple DCC_BplOutput y DCC_DcpOutput DENTRO del proyecto
     y dcc no lleva -LE/-LN de las carpetas globales (ROJO contra 1.32.0: sin outputSupplied, -LE de Public\\...\\Bpl)
  K2 <MainSource>..\\Otro\\Main.dpr con uses S in '<fuera>\\S.pas': BUILD niega el IN de fuera (ROJO contra 1.32.0)
  C1 control: Otro\\Main.dproj, el mismo Main.dpr por su propio nombre, se niega en las dos versiones
  C2 la victima de fuera, intacta; nada de Pkg en las carpetas globales del IDE

Uso:  python tests/python/test_fuente_principal_133.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('fuente_principal_133')
JAIL = os.path.join(BASE, 'jail')
APP = os.path.join(JAIL, 'App')
OTRO = os.path.join(JAIL, 'Otro')
APP2 = os.path.join(JAIL, 'App2')
FUERA = os.path.join(BASE, 'fuera')                     # fuera de las raices
for d in (APP, OTRO, APP2, FUERA):
    os.makedirs(d)
S_FUERA = os.path.join(FUERA, 'SFuera133.pas')
open(S_FUERA, 'wb').write(b'unit SFuera133;\r\ninterface\r\nimplementation\r\nend.\r\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='fuente-principal', t=240)
PUBLICO = r'\Users\Public\Documents\Embarcadero'


def sin(texto, *lineas):
    """El .dproj sin las lineas que llevan alguno de esos textos."""
    return b''.join(l for l in texto.splitlines(keepends=True) if not any(x in l for x in lineas))


def globales():
    """Lo de Pkg que hubiera en las carpetas globales del IDE (no debe haber nada nunca): las de BDSCOMMONDIR,
    la variable que pone el rsvars.bat de la instalacion (mc.variable_de_rsvars, como el servidor)."""
    hay = []
    for sub in ('Bpl', 'Dcp'):
        for raiz in (os.path.join(COMUN, sub, p) for p in ('Win32', 'Win64')):
            if os.path.isdir(raiz):
                hay += [f for f in os.listdir(raiz) if f.lower().startswith('pkg133')]
    return hay


COMUN = mc.variable_de_rsvars(s.call, 'BDSCOMMONDIR')
check('fixture: BDSCOMMONDIR del IDE (las carpetas globales que C2 mira)', bool(COMUN) and os.path.isdir(COMUN), COMUN)
try:
    # K1: un paquete por delphi_create; su .dproj, sin AppType ni salidas de paquete, con OTRO nombre
    s.call('delphi_create', {'kind': 'project-package', 'name': 'Pkg133', 'dir': APP})
    dproj = open(os.path.join(APP, 'Pkg133.dproj'), 'rb').read()
    open(os.path.join(APP, 'AppK1.dproj'), 'wb').write(
        sin(dproj, b'<AppType>', b'<DCC_BplOutput>', b'<DCC_DcpOutput>'))
    os.remove(os.path.join(APP, 'Pkg133.dproj'))
    dpk = os.path.join(APP, 'Pkg133.dpk')
    roto = open(dpk, 'rb').read().replace(b'end.', b'esto no compila\r\n\r\nend.')  # leer ANTES de abrir para escribir
    check('K1 fixture: el .dpk sigue diciendo package y va roto', b'package Pkg133' in roto and b'esto no' in roto,
          roto[:120])
    open(dpk, 'wb').write(roto)
    log1 = os.path.join(APP, 'k1.log')
    r = s.call('delphi_build', {'project': os.path.join(APP, 'AppK1.dproj'), 'platform': 'Win64',
                                'config': 'Debug', 'verbosity': 'verbose', 'out': log1}, t=240)
    j = mc.como_json(r)
    sup = {x.get('property'): x.get('dir', '') for x in (j.get('outputSupplied') or [])}
    texto = open(log1, encoding='utf-8', errors='replace').read() if os.path.isfile(log1) else ''
    dcc = next((l for l in texto.splitlines() if 'dcc64.exe' in l and ' -LE' in l), '')
    le = re.search(r' -LE("[^"]*"|\S*)', dcc)
    check('K1 MainSource=Pkg133.dpk sin AppType: suple DCC_BplOutput y DCC_DcpOutput dentro y dcc no apunta a '
          'Public\\...\\Bpl (ROJO contra 1.32.0)',
          'DCC_BplOutput' in sup and 'DCC_DcpOutput' in sup and le and PUBLICO.lower() not in le.group(1).lower(),
          (sup, le.group(1) if le else dcc[:200], r[:300]))

    # K2: <MainSource>..\Otro\Main.dpr con un IN hacia fuera de las raices
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Main133', 'dir': OTRO})
    dpr = os.path.join(OTRO, 'Main133.dpr')
    t = open(dpr, 'rb').read()
    usa = b"uses\r\n  SFuera133 in '" + S_FUERA.encode('mbcs') + b"',"
    open(dpr, 'wb').write(t.replace(b'uses', usa, 1) if b'uses' in t else
                          t.replace(b'{$R *.res}', b'{$R *.res}\r\n\r\n' + usa[:-1] + b';', 1))
    d2 = open(os.path.join(OTRO, 'Main133.dproj'), 'rb').read().replace(
        b'<MainSource>Main133.dpr</MainSource>', b'<MainSource>..\\Otro\\Main133.dpr</MainSource>')
    open(os.path.join(APP2, 'AppK2.dproj'), 'wb').write(d2)
    r = s.call('delphi_build', {'project': os.path.join(APP2, 'AppK2.dproj'), 'platform': 'Win64'}, t=240)
    check('K2 <MainSource>..\\Otro\\Main133.dpr con un IN de fuera: el build lo niega (ROJO contra 1.32.0)',
          mc.rechazado(r) and mc.es(r, 'SR_BUILD_IN_FUERA_FMT'), r[:400])

    # C1: el mismo Main133.dpr por su propio .dproj
    r = s.call('delphi_build', {'project': os.path.join(OTRO, 'Main133.dproj'), 'platform': 'Win64'}, t=240)
    check('C1 control: Otro\\Main133.dproj (su propio nombre) se niega por el mismo IN, en las dos versiones',
          mc.rechazado(r) and mc.es(r, 'SR_BUILD_IN_FUERA_FMT'), r[:400])
finally:
    s.cierra()

check('C2 la victima de fuera intacta y nada de Pkg133 en las carpetas globales del IDE',
      os.listdir(FUERA) == ['SFuera133.pas'] and not globales(), (os.listdir(FUERA), globales()))
mc.borra(BASE)
mc.fin('build: lo que compila un proyecto es su MainSource (R1, 1.33)')
