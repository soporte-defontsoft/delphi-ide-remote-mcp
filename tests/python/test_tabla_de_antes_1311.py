# -*- coding: utf-8 -*-
"""1.31.1 (revisor del paisaje, el limite de P12): una negativa de la tabla de ANTES pide la de ahora sin la pausa.

Con una tabla anterior que sirve, el servidor no regenera mas de una vez cada diez minutos (PAUSA_REGENERAR_MS de
Lsp.DesignerMetaGen): guardar un .pas de la biblioteca cambia la huella cada vez. P12 de la 1.31 salto la pausa cuando
entra o sale una unidad; una clase NUEVA en un .pas que ya estaba seguia esperando hasta diez minutos con DSGN-015.
Ahora la negativa misma (Lsp.DesignerMeta.ConLaTablaDeAntes) pide la tabla de ahora: es la medida de que la de antes
no sirve (PideLaTablaDeAhora).

  T1 fixture: el servidor genera las suyas (cache propia: el LOCALAPPDATA de la bateria) y queda dentro de la pausa
  T2a sin la de ahora y con una de antes plantada (solo TButton): una respuesta POSITIVA de la de antes (info TButton)
      no pide nada: la de ahora se empezo a generar despues de la NEGATIVA de T2, 20 s mas tarde. Cuando empezo lo dice
      ella (su hora menos los ms de su cabecera): esperar a que no estuviera pasaba, con la maquina cargada, contra un
      servidor sin la pausa (medido el 23-dic-2026: PAUSA_REGENERAR_MS = 0 y verde)
  T2 dentro de la pausa: info TEdit, DSGN-015 con DSGN-205
  T3 esa negativa pidio la de ahora: info TEdit contesta en un rato (ROJO contra la r3: la pausa, diez minutos)
  T4 control: con la de ahora, sin la nota DSGN-205
  T5 (revisores de la 1.31.1) lo mismo por el LINT de un form (la nota DSGN-205 de sus avisos): con la de antes otra
     vez y la pausa en curso, el lint de un form con un TEdit pide la de ahora (ROJO contra la build sin la casa
     NotaDeHallazgoConLaTablaDeAntes: el lint pegaba la nota y no pedia nada)

Uso:  python tests/python/test_tabla_de_antes_1311.py [ruta-a-DelphiLspMcp.exe]
"""
import glob
import os
import re
import sys
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('tabla_de_antes_1311')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
APPDATA = os.path.join(BASE, 'appdata')
os.makedirs(APPDATA)
CACHE = mc.cache_servidor('designer', APPDATA)
env = mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'LOCALAPPDATA': APPDATA, 'DELPHI_MCP_LIBRARY_ZONE': '0'})
INFO = {'command': 'info', 'classname': 'TEdit', 'framework': 'vcl', 'filter': 'Text'}


def con_text(r):
    return any(p.get('name') == 'Text' for p in (mc.como_json(r) or {}).get('properties', []))


srv = mc.Stdio(EXE, env, nombre='tabla-de-antes-1311', t=300)
try:
    r = mc.espera_info(srv.call, INFO, con_text)
    version = str((mc.como_json(srv.call('delphi_workspace', {})) or {}).get('activeDelphi') or '')
    patron = mc.patron_de_tablas(version, 'vcl')  # EL lector del nombre de una tabla
    ms = [m for m in (patron.match(os.path.basename(f)) for f in glob.glob(os.path.join(CACHE, '*'))) if m]
    check('T1 fixture: la tabla VCL de la %s generada en su cache, e info TEdit contesta' % version,
          len(ms) == 1 and con_text(r), (r[:300], os.listdir(CACHE)))
    build, huella, gen = ms[0].group(1), ms[0].group(3), int(ms[0].group(4))
    AHORA = mc.nombre_de_tabla(version, build, 'vcl', huella, gen)
    todas = mc.patron_de_tablas(version)

    def de_antes():
        """Sin las de ahora (vcl y fmx), y una de antes (otra huella, misma build y generacion) que solo sabe de
        TButton."""
        for n in os.listdir(CACHE):
            if todas.match(n):
                os.remove(os.path.join(CACHE, n))
        otra = ('e' if huella[0] != 'e' else 'f') * 12
        open(os.path.join(CACHE, mc.nombre_de_tabla(version, build, 'vcl', otra, gen)), 'w', encoding='utf-8').write(
            '# de antes\nC Vcl.StdCtrls:TButton\nP Vcl.StdCtrls:TButton Caption o TCaption\n')

    # la de ahora se genero hace un momento: la pausa esta en curso
    de_antes()
    rb = srv.call('delphi_designer', {'command': 'info', 'classname': 'TButton', 'framework': 'vcl', 'filter': 'Caption'})
    time.sleep(20)
    negada = time.time()
    r = srv.call('delphi_designer', INFO)
    check('T2 dentro de la pausa, con la de antes: DSGN-015 con la nota DSGN-205',
          mc.abre(r, 'SR_DESIGNER_CLASS_FMT') and mc.es(r, 'SN_DSGN_TABLA_ANTERIOR_FMT'), r[:400])
    t0 = time.time()
    while time.time() - t0 < 240 and not con_text(r):
        time.sleep(5)
        r = srv.call('delphi_designer', INFO)
    check('T3 esa negativa pidio la de ahora: info TEdit contesta en %d s (ROJO contra la r3: la pausa, 10 min)'
          % (time.time() - t0), con_text(r), r[:300])
    ahora = os.path.join(CACHE, AHORA)
    cab = mc.lee(ahora).split('\n')[0] if os.path.isfile(ahora) else ''
    ms = re.search(r' source folders in (\d+) ms ', cab)
    antes_de_la_negativa = negada - (os.path.getmtime(ahora) - int(ms.group(1)) / 1000.0) if ms else None
    check('T2a la respuesta positiva de la de antes (info TButton), 20 s antes, no la habia pedido: empezo tras la negativa',
          not mc.fallo(rb) and 'Caption' in rb and antes_de_la_negativa is not None and antes_de_la_negativa < 5,
          (antes_de_la_negativa, cab[:200], rb[:300]))
    check('T4 control: con la de ahora, sin la nota DSGN-205', con_text(r) and not mc.es(r, 'SN_DSGN_TABLA_ANTERIOR_FMT'),
          r[:300])

    # T5: el lint de un form, otra vez con la de antes y la pausa en curso (la de ahora se acaba de generar)
    DFM = os.path.join(BASE, 'Lint5.dfm')
    open(DFM, 'w', encoding='utf-8', newline='\r\n').write(
        "object Form5: TForm5\n  object Edit1: TEdit\n    Text = 'x'\n  end\nend\n")
    de_antes()
    r = srv.call('delphi_designer', {'command': 'lint', 'path': DFM})
    t0 = time.time()
    while time.time() - t0 < 240 and not os.path.exists(os.path.join(CACHE, AHORA)):
        time.sleep(5)
    check('T5 el lint de un form con un TEdit, con la de antes: su nota DSGN-205, y pidio la de ahora (esta en %d s)'
          % (time.time() - t0), mc.es(r, 'SN_DSGN_TABLA_ANTERIOR_FMT') and os.path.exists(os.path.join(CACHE, AHORA)),
          (r[:400], os.listdir(CACHE)))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('la tabla de antes que no sirve pide la de ahora 1.31.1')
