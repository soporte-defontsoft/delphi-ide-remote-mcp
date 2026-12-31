# -*- coding: utf-8 -*-
r"""1.41: delphi_adb logcat con filter cuando el log del dispositivo no llega entero.

Cinco informes de campo (28 al 30-dic-2026): 45 s de espera, un log a medias al que le faltaba lo RECIENTE, que es lo que
se busca (adb manda primero lo viejo), y ADB-036 echando la culpa a adb ("ended with exit code 1") cuando lo habia parado
nuestro plazo. La lentitud era nuestra (el tubo de 4 KB, dbb68b86); esto mide lo que se contesta con un enlace lento de
verdad. El adb es de mentira, y su dispositivo, segun el serial:

  LENTO1   el log entero se para tras lo viejo; lo ultimo (-t) contesta enseguida
  LENTO2   tampoco llega lo ultimo: una linea, y se para
  RAPIDO1  contesta entero
  CORTADO1 escribe algo y acaba con error el solo (un disconnect a mitad)

  L1 LENTO1: la linea reciente ESTA, y se dice que solo se busco en lo ultimo (ADB-050), sin culpar a adb (ADB-036)
  L2 ...antes de los 45 s de siempre
  L3 LENTO1, un texto que no sale: no dice que el log este vacio (ADB-022): dice que no esta en lo que llego (ADB-052)
  L4 LENTO1 con out=: el fichero lleva la reciente, y la nota va en incompleteNote
  L5 LENTO2: lo que llego de lo ultimo, y que lo paro este servidor (ADB-051), no adb
  L6 LENTO2 sin filter: lo mismo, ADB-051
  L7 RAPIDO1: solo las que casan, las mas recientes, y ninguna nota
  L8 RAPIDO1, un texto que no sale: ADB-022, como siempre
  L9 CORTADO1: ADB-036 con el codigo de adb, como siempre

Rojo contra la 1.40.0: L1, L3, L4, L5, L6.

Uso:  python tests/python/test_logcat_141.py [exe]
"""
import os, shutil, threading, time
import mcp_cliente as mc
from mcp_cliente import check

DEVS = 'LENTO1 LENTO2 RAPIDO1 CORTADO1'.split()
BASE = mc.carpeta('logcat_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
VIEJA = '12-26 21:59:00.000 I/Viejo( 1): linea '
NUEVA = '12-31 14:19:33.000 I/FMX( 2): menu cargado en 5566 ms'

s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='logcat-141', t=120)
try:
    ADB_IN = mc.de_mentira(s.call, os.path.join(JAIL, 'stubs'), 'AdbLento',
        "  var A: TArray<string> := [];\n"
        "  for var I := 1 to ParamCount do\n"
        "    A := A + [ParamStr(I)];\n"
        "  var Dev := '';\n"
        "  if (Length(A) >= 2) and (A[0] = '-s') then\n"
        "  begin\n"
        "    Dev := A[1];\n"
        "    A := Copy(A, 2, MaxInt);\n"
        "  end;\n"
        "  if (Length(A) >= 1) and (A[0] = 'get-state') then\n"
        "    Writeln('device')\n"
        "  else if (Length(A) >= 1) and (A[0] = 'logcat') then\n"
        "  begin\n"
        "    var LoUltimo := string.Join(' ', A).Contains(' -t ');\n"
        "    if not LoUltimo then\n"
        "      for var K := 1 to 200 do\n"
        "        Writeln('" + VIEJA + "', K);\n"
        "    if LoUltimo and (Dev = 'LENTO2') then\n"
        "      Writeln('" + VIEJA + "', 9999);\n"
        "    Flush(Output);\n"
        "    if Dev = 'CORTADO1' then\n"
        "      Halt(255);\n"
        "    if (Dev = 'LENTO2') or ((Dev = 'LENTO1') and not LoUltimo) then\n"
        "      Sleep(120000);\n"
        "    Writeln('" + NUEVA + "');\n"
        "  end;\n")
    # el adb que nombra el SDK va FUERA de la jaula: uno en una carpeta que la sesion escribe no se lanza (ADB-035)
    ADB = os.path.join(mc.fuera_de_la_jaula('logcat-141'), os.path.basename(ADB_IN))
    shutil.copy(ADB_IN, ADB)
finally:
    s.cierra()
APPD, _ = mc.appdata_perfil(os.path.join(BASE, 'ad'), 'mcp-logcat-141', '127.0.0.1')
mc.apunta_adb(APPD, ADB)
DICHO = {}


def pide(clave, device, args):
    """Una llamada con SU servidor (las que esperan van a la vez) y lo que tardo."""
    uno = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'APPDATA': APPD, 'DELPHI_MCP_ADB_DEVICES': ';'.join(DEVS)}),
                   nombre='logcat-141-' + clave, t=120)
    try:
        t0 = time.time()
        r = uno.call('delphi_adb', dict(args, command='logcat', device=device), t=110)
        DICHO[clave] = (r, time.time() - t0)
    finally:
        uno.cierra()


FICHERO = os.path.join(JAIL, 'log.txt')
LAS = [('L1', 'LENTO1', {'filter': 'menu cargado'}), ('L3', 'LENTO1', {'filter': 'no-sale'}),
       ('L4', 'LENTO1', {'filter': 'menu cargado', 'out': FICHERO}), ('L5', 'LENTO2', {'filter': 'Viejo'}),
       ('L6', 'LENTO2', {'lines': 50}), ('L7', 'RAPIDO1', {'filter': 'Viejo', 'lines': 3}),
       ('L8', 'RAPIDO1', {'filter': 'no-sale'}), ('L9', 'CORTADO1', {'filter': 'Viejo', 'lines': 3})]
HILOS = [threading.Thread(target=pide, args=x) for x in LAS]
for h in HILOS:
    h.start()
for h in HILOS:
    h.join()


def dicho(clave):
    return DICHO.get(clave, ('(no contesto)', 999.0))


r, d = dicho('L1')
check('L1 un enlace lento: la linea reciente esta, y se dice que se busco en lo ultimo, sin culpar a adb',
      NUEVA in r and mc.es(r, 'SN_ADB_LOGCAT_LO_ULTIMO_FMT') and not mc.es(r, 'SN_ADB_LOGCAT_INCOMPLETO_FMT'), r[:500])
check('L2 ...antes de los 45 s de siempre', NUEVA in r and d < 45, '%.1f s' % d)
r, d = dicho('L3')
check('L3 un texto que no sale: no dice que el log este vacio, sino que no esta en lo que llego',
      mc.es(r, 'SN_ADB_LOGCAT_LO_ULTIMO_FMT') and mc.es(r, 'SN_ADB_LOGCAT_NO_EN_LO_QUE_LLEGO') and
      not mc.es(r, 'SN_ADB_LOGCAT_VACIO_CONTENGAN_FMT'), r[:500])
r, d = dicho('L4')
j = mc.como_json(r) or {}
escrito = open(FICHERO, encoding='utf-8-sig').read() if os.path.exists(FICHERO) else ''
check('L4 con out=: el fichero lleva la reciente, y la nota va en incompleteNote',
      NUEVA in escrito and mc.es(str(j.get('incompleteNote')), 'SN_ADB_LOGCAT_LO_ULTIMO_FMT'), (r[:400], escrito[-200:]))
r, d = dicho('L5')
check('L5 tampoco llega lo ultimo: lo que llego de ello, y que lo paro este servidor, no adb',
      VIEJA + '9999' in r and VIEJA + '200' not in r and mc.es(r, 'SN_ADB_LOGCAT_CORTADO_FMT') and
      not mc.es(r, 'SN_ADB_LOGCAT_INCOMPLETO_FMT') and d < 60, ('%.1f s' % d, r[:500]))
r, d = dicho('L6')
check('L6 ...y sin filter, lo mismo',
      VIEJA + '9999' in r and mc.es(r, 'SN_ADB_LOGCAT_CORTADO_FMT') and not mc.es(r, 'SN_PROCESO_CORTADO_FMT') and
      not mc.es(r, 'SN_ADB_LOGCAT_INCOMPLETO_FMT'), ('%.1f s' % d, r[:500]))
r, d = dicho('L7')
check('L7 entero: las tres mas recientes de las que casan, y ninguna nota',
      r.splitlines() == [VIEJA + str(k) for k in (198, 199, 200)], r[:500])
r, d = dicho('L8')
check('L8 entero y el texto no sale: ADB-022, como siempre', mc.es(r, 'SN_ADB_LOGCAT_VACIO_CONTENGAN_FMT'), r[:500])
r, d = dicho('L9')
check('L9 adb acaba con error el solo: ADB-036 con su codigo, como siempre',
      mc.es(r, 'SN_ADB_LOGCAT_INCOMPLETO_FMT') and 'exit code 255' in r and VIEJA + '200' in r, r[:500])
mc.fin('logcat 1.41')
