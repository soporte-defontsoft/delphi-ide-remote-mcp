# -*- coding: utf-8 -*-
r"""1.41: lo que el lanzador de trabajos (McpRunJob) mata, y lo que no.

@kill saca el PID del .pid que dejo el trabajo. Windows reutiliza los PID: si el destino se reinicio con un trabajo vivo,
ese numero puede ser hoy de otro programa, y por eso antes de matar mira que el binario sea de SU carpeta. De uno de ruta
larga (mas de 260 letras) Windows no contestaba en el sitio que se le daba, y se mataba igual. Lo vio leyendo el codigo
alguien de fuera (28-dic-2026). El PID de aqui es SIEMPRE el de un proceso de la bateria, arrancado por ella.

  M1 un .pid que apunta a un programa de ruta larga de OTRA carpeta: vivo, y se dice que es de otro
  M2 ...y su .pid se va: no habia nada que matar
  M3 control: uno de ruta corta de otra carpeta, vivo tambien
  M4 control: el de SU carpeta, muerto, con su codigo
  M5 control: el de su carpeta con una ruta de mas de 260 letras, muerto tambien (solo negarse lo dejaria vivo)
  M6 uno que no se deja matar: se dice, y el .pid SIGUE, que es lo unico que lo encuentra. El proceso es el 4, el sistema:
     Windows no deja ni abrirlo, y el lanzador no llega a intentarlo

Rojo contra la 1.40.0: M1, M6.

Uso:  python tests/python/test_lanzador_mata_141.py [exe]
"""
import os, shutil, subprocess, sys
import mcp_cliente as mc
from mcp_cliente import check

if sys.platform != 'win32':
    mc.fin('lanzador, lo que mata 1.41', sin_checks='mide el lanzador de Windows')
BASE = mc.carpeta('lanzador_mata_141')
LANZADOR = mc.binario_del_nodo('McpRunJob.exe')
PING = os.path.join(os.environ['SystemRoot'], 'System32', 'PING.EXE')
TROZO = 'una-carpeta-de-nombre-largo-para-pasar-del-tope'
VIVOS = []


def sin_tope(ruta):
    """La misma ruta, sin el tope de 260 letras."""
    return '\\\\?\\' + ruta


def larga(base, letras):
    """Una carpeta de esas letras debajo de base, creada."""
    d = base
    while len(d) < letras:
        d = os.path.join(d, TROZO[:max(1, letras - len(d) - 1)])
    os.makedirs(sin_tope(d))
    return d


def victima(carpeta, nombre='Victima.exe'):
    """Un programa de la bateria corriendo desde esa carpeta un minuto largo."""
    exe = os.path.join(carpeta, nombre)
    shutil.copy(PING, sin_tope(exe))
    # (executable aparte: la linea de ordenes no admite un programa de ruta larga)
    p = subprocess.Popen(['Victima', '-n', '90', '127.0.0.1'], executable=sin_tope(exe), stdout=subprocess.DEVNULL,
                         stdin=subprocess.DEVNULL, creationflags=subprocess.CREATE_NO_WINDOW)
    VIVOS.append(p)
    return p


def mata(proyecto, job, pid):
    """Lo que contesta @kill <job> en esa carpeta de proyecto, con ese numero en su .pid; y si el .pid sigue."""
    jobs = proyecto + '.jobs'
    os.makedirs(sin_tope(jobs), exist_ok=True)
    suyo = sin_tope(os.path.join(jobs, job + '.pid'))
    with open(suyo, 'w') as f:
        f.write(str(pid))
    lanza = 'f' + job
    exe = os.path.join(proyecto, 'run-%s.exe' % lanza)
    shutil.copy(LANZADOR, exe)
    with open(sin_tope(os.path.join(proyecto, 'run-%s.job' % lanza)), 'w', encoding='utf-8') as f:
        f.write('@kill\n%s.out\n10000\n%s\n' % (lanza, job))
    subprocess.run([exe], timeout=60, creationflags=subprocess.CREATE_NO_WINDOW)
    salida = sin_tope(os.path.join(jobs, lanza + '.out'))
    texto = open(salida, encoding='utf-8-sig', errors='replace').read() if os.path.exists(salida) else ''
    return texto, os.path.exists(suyo)


def sigue(p):
    try:
        p.wait(3)
        return False
    except subprocess.TimeoutExpired:
        return True


try:
    PROY = os.path.join(BASE, 'proy')
    os.makedirs(PROY)
    otra = larga(os.path.join(BASE, 'otra'), 300)
    v = victima(otra)
    check('fixture: un programa de ruta larga (%d letras), corriendo' % len(otra), v.poll() is None, v.returncode)
    r, queda = mata(PROY, '1', v.pid)
    check('M1 un .pid de un programa de ruta larga de OTRA carpeta: vivo, y se dice que es de otro',
          sigue(v) and mc.es(r, 'SR_JOB_NO_PUDE_MATAR_FMT') and 'another program' in r, r[:400])
    check('M2 ...y su .pid se va', not queda and bool(r), r[:200])

    corta = os.path.join(BASE, 'corta')
    os.makedirs(corta)
    v = victima(corta)
    r, queda = mata(PROY, '2', v.pid)
    check('M3 control: uno de ruta corta de otra carpeta, vivo tambien', sigue(v) and mc.es(r, 'SR_JOB_NO_PUDE_MATAR_FMT'), r[:400])

    v = victima(PROY)
    r, queda = mata(PROY, '3', v.pid)
    check('M4 control: el de SU carpeta, muerto (137) y dicho', not sigue(v) and v.returncode == 137 and
          mc.es(r, 'SK_JOB_TERMINADO_EL_TRABAJO_FMT') and not queda, (v.returncode, r[:400]))

    suya = larga(os.path.join(BASE, 'suya'), 225)
    v = victima(suya, 'Victima-de-nombre-tan-largo-que-se-pasa-del-tope.exe')
    r, queda = mata(suya, '4', v.pid)
    check('M5 control: el de su carpeta, con una ruta de mas de 260 letras, muerto tambien', not sigue(v) and v.returncode == 137 and
          mc.es(r, 'SK_JOB_TERMINADO_EL_TRABAJO_FMT'), (v.returncode, r[:400]))

    r, queda = mata(PROY, '5', 4)
    check('M6 uno que no se deja matar: se dice, y su .pid sigue', mc.es(r, 'SR_JOB_NO_PUDE_MATAR_FMT') and queda, (queda, r[:400]))
finally:
    for p in VIVOS:
        if p.poll() is None:
            p.kill()
        p.wait(10)
mc.fin('lanzador, lo que mata 1.41')
