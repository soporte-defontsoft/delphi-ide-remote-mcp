# -*- coding: utf-8 -*-
"""W16 de la 1.35 (informe de campo; reproducido en Fedora el 18-dic-2026): un Deploy
sobre un trabajo de remote-run VIVO reescribia la carpeta del proyecto en el destino,
de la que el trabajo corre, y con ella su <job>.out y su <job>.pid. El programa seguia
vivo, delphi_paserver command=jobs lo listaba, y ni output (RUN-018) ni kill (JOB-006)
lo alcanzaban.

Los dos arreglos (David: "W16 de raiz tambien"):
  a) la salida y el pid viven en la HERMANA de la carpeta del proyecto, <carpeta>.jobs
     (Lsp.NombresDeTrabajo.CarpetaDeLosTrabajos, EL nombrador del servidor y del
     lanzador), que un deploy no reescribe;
  b) delphi_build target=Deploy se niega (BUILD-086) mientras un trabajo de ese proyecto
     siga vivo en ese perfil, como el IDE pide parar el programa antes de desplegar.

Sin PAServer: paclient es tests/python/paclient_stub.py, que corre el LANZADOR de verdad (el
node\\McpRunJob.exe del build bajo prueba, mc.nodo_junto), como test_remoterun. El
proyecto NO compila, a proposito y desde el principio: lo que pasa la puerta (T6, T7, y
T4 en un build sin ella) se para en el compilador, antes del Deploy de msbuild. Ese
despliega con el paclient del IDE, que no lee el APPDATA de la bateria
(mc.appdata_perfil): no encuentra el perfil falso y prueba localhost:64211 (medido el
18-dic-2026 con la primera version de esta bateria, y con su rojo); con un PAServer en
esta maquina, desplegaria alli.

  T1  un remote-run largo vuelve con stillRunning
  T2  su .out y su .pid estan en <scratch>/<Proyecto>.jobs, no en la del proyecto
  T3  se borra lo que un deploy reescribe (lo borrable de la carpeta del proyecto):
      output sigue leyendo el trabajo vivo, y su .pid sigue en su sitio
  T4  delphi_build target=Deploy con ese perfil: BUILD-086 con el trabajo, el perfil y
      el .dproj, sin compilar
  T5  kill, el que BUILD-086 nombra, lo encuentra por su .pid (no por el nombre del
      vigia, el camino de reserva) y lo para de verdad
  T6  el mismo Deploy con el trabajo parado: la puerta deja pasar (llega al compilador)
  T8  con dos trabajos, el parado y uno vivo nuevo: BUILD-086 nombra el VIVO
  T7  lo que no se puede preguntar no niega: el PAServer sin contestar, el Deploy pasa
  T9  (revisores de correccion y de paisaje de la 1.35) con los dos trabajos acabados y su salida leida (output vio
      la linea de su codigo), el Deploy ya no pregunta por sus .pid (ROJO: un paclient --get que falla por cada
      trabajo recordado, hasta diez, en cada Deploy) y pasa la puerta

ROJO contra b3855afd (con SU lanzador, el de produccion): T2, T3 (.pid), T4, T5, T8.

Uso:  python tests/python/test_trabajo_vivo_deploy_135.py [exe]
"""
import atexit, json, os, shutil, subprocess, sys, time
import mcp_cliente as mc
from mcp_cliente import check

PROJ = 'Espera135'
PERFIL = 'w16-%d' % os.getpid()        # FALSO, solo en el APPDATA de prueba
HOST = '192.0.2.1'                     # TEST-NET-1: nada contesta

BASE = mc.carpeta('trabajovivo135')
atexit.register(mc.borra, BASE)
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
SERVERDIR = os.path.join(BASE, 'server')
EXE = mc.copia_exe(SERVERDIR)
RUNJOB_EXE = mc.nodo_junto(SERVERDIR)
SCRATCH = os.path.join(BASE, 'scratch'); os.makedirs(SCRATCH)
ESPERA = os.path.join(SCRATCH, '_espera')          # cuanto espera el stub al trabajo (por fichero)
SIN_PASERVER = os.path.join(SCRATCH, '_sin_paserver')
# la carpeta del proyecto en el destino y su hermana, la de los trabajos
DEPLOY = os.path.join(SCRATCH, PROJ)
JOBS = DEPLOY + '.jobs'
os.makedirs(DEPLOY)
APP = os.path.join(DEPLOY, PROJ + '.exe')          # el "binario desplegado": python, copiado
shutil.copy(sys.executable, APP)
LENTO = os.path.join(DEPLOY, 'lento.py')


def planta_lento():
    open(LENTO, 'w', encoding='utf-8').write(
        'import time\nprint("arrancando", flush=True)\ntime.sleep(120)\n')


planta_lento()
DPROJ = os.path.join(JAIL, PROJ, PROJ + '.dproj')

AD, HOSTS = mc.appdata_perfil(BASE, PERFIL, HOST)   # Win64
env = mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'APPDATA': AD, 'DELPHI_MCP_REMOTE_HOSTS': HOSTS,
                  'DELPHI_MCP_PACLIENT': mc.paclient_falso('trabajovivo135'),
                  'MCP_STUB_SCRATCH': SCRATCH, 'MCP_STUB_RUNJOB_EXE': RUNJOB_EXE,
                  'DELPHI_MCP_ALLOW_REMOTE_RUN': '1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS': DPROJ,
                  'MCP_STUB_LOG': os.path.join(BASE, 'stub.log')})
srv = mc.Stdio(EXE, env, nombre='trabajovivo', t=600)
call = srv.call
PIDS = []   # los programas lanzados, por su pid MEDIDO (el nombre del vigia): se paran al salir


def pid_del_vigia(job):
    """El pid del programa de un trabajo, del nombre de su vigia (<job>.wait.<pid>.exe)."""
    for f in os.listdir(DEPLOY):
        medio = f[len(job) + 6:-4]
        if f.startswith(job + '.wait.') and f.endswith('.exe') and medio.isdigit():
            return int(medio)
    return 0


def lanza():
    """Un remote-run de lento.py que vuelve vivo: (respuesta, job, pid)."""
    open(ESPERA, 'w').write('3')   # el stub no espera a que remate
    try:
        r = call('delphi_paserver', {'command': 'remote-run', 'profile': PERFIL, 'project': DPROJ,
                                     'args': 'lento.py', 'timeoutms': 4000}, t=180)
    finally:
        os.remove(ESPERA)
    job = mc.como_json(r).get('jobId') or ''
    pid = pid_del_vigia(job) if job else 0
    if pid:
        PIDS.append(pid)
    return r, job, pid


def deploy():
    return call('delphi_build', {'project': DPROJ, 'platform': 'Win64', 'config': 'Debug',
                                 'target': 'Deploy', 'profile': PERFIL}, t=600)


def espera_muerto(pid, s=10):
    dl = time.time() + s
    while pid and mc.pid_vivo(pid) and time.time() < dl:
        time.sleep(0.2)
    return pid > 0 and not mc.pid_vivo(pid)


try:
    r = call('delphi_create', {'kind': 'project-console', 'name': PROJ, 'dir': os.path.join(JAIL, PROJ)})
    check('(preparacion) el proyecto de consola nace', not mc.fallo(r) and os.path.isfile(DPROJ), r[:200])
    # ...y no compila (ver arriba): el compilador es lo ultimo a lo que llega un Deploy
    mc.no_compila(DPROJ)

    # T1
    r, job1, pid1 = lanza()
    j = mc.como_json(r)
    check('T1 un remote-run largo vuelve vivo (stillRunning) con lo que lleva escrito',
          j.get('stillRunning') is True and 'arrancando' in (j.get('output') or '') and job1 != '', r[:300])
    check('T1 (preparacion) su programa vive, por el pid del nombre del vigia',
          pid1 > 0 and mc.pid_vivo(pid1), (pid1, os.listdir(DEPLOY)))

    # T2
    OUT1, PID1 = job1 + '.out', job1 + '.pid'
    check('T2 su .out y su .pid estan en la carpeta de los trabajos, <proyecto>.jobs (ROJO contra b3855afd)',
          os.path.isfile(os.path.join(JOBS, OUT1)) and os.path.isfile(os.path.join(JOBS, PID1)),
          (os.listdir(JOBS) if os.path.isdir(JOBS) else 'sin %s.jobs' % PROJ, os.listdir(DEPLOY)))
    check('T2 ...y ninguno en la del proyecto, la que reescribe un deploy',
          not os.path.exists(os.path.join(DEPLOY, OUT1)) and not os.path.exists(os.path.join(DEPLOY, PID1)),
          os.listdir(DEPLOY))

    # T3: lo que haria un deploy en un destino Linux, donde nada bloquea un fichero abierto; aqui se
    # quedan los que Windows tiene en uso (el programa, su vigia)
    for f in os.listdir(DEPLOY):
        try:
            os.remove(os.path.join(DEPLOY, f))
        except OSError:
            pass
    r = call('delphi_paserver', {'command': 'output', 'profile': PERFIL, 'project': DPROJ, 'job': job1}, t=120)
    jo = mc.como_json(r)
    check('T3 con la carpeta del proyecto reescrita, output sigue leyendo el trabajo vivo',
          jo.get('stillRunning') is True and 'arrancando' in (jo.get('output') or ''), r[:300])
    check('T3 ...y su .pid sigue en su sitio (ROJO contra b3855afd: se iba con la carpeta)',
          os.path.isfile(os.path.join(JOBS, PID1)), (os.listdir(JOBS) if os.path.isdir(JOBS) else None))

    # T4
    out = deploy()
    check('T4 Deploy con el trabajo vivo: BUILD-086 con el trabajo, el perfil y el .dproj (ROJO contra b3855afd)',
          mc.rechazado(out) and mc.es(out, 'SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT') and job1 in out
          and PERFIL in out and PROJ + '.dproj' in out, out[:500])
    check('T4 ...sin llegar al compilador', mc.NO_COMPILA not in out, out[:300])

    # T5
    r = call('delphi_paserver', {'command': 'kill', 'profile': PERFIL, 'project': DPROJ, 'job': job1}, t=180)
    j = mc.como_json(r)
    check('T5 kill lo encuentra por su .pid, no por el nombre del vigia (ROJO contra b3855afd: el .pid se fue '
          'con la carpeta y quedaba el camino de reserva)',
          j.get('killed') is True and mc.es(j.get('output') or '', 'SK_JOB_TERMINADO_EL_TRABAJO_FMT')
          and '.pid' in (j.get('output') or '')
          and mc.catalogo()['SF_JOB_NOMBRE_DEL_VIGIA'] not in (j.get('output') or ''), r[:600])
    check('T5 ...y el programa ha muerto de verdad', espera_muerto(pid1), pid1)
    dl = time.time() + 10
    while os.path.exists(os.path.join(JOBS, PID1)) and time.time() < dl:
        time.sleep(0.2)
    check('T5 ...y su .pid se ha ido', not os.path.exists(os.path.join(JOBS, PID1)),
          os.listdir(JOBS) if os.path.isdir(JOBS) else None)

    # T6: lo que pasa la puerta se para en el compilador, antes de que el Deploy de msbuild
    # llame al paclient del IDE (ver arriba)
    out = deploy()
    check('T6 el mismo Deploy con el trabajo parado: la puerta deja pasar (llega al compilador, que se para en '
          'el error puesto)',
          not mc.es(out, 'SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT') and mc.NO_COMPILA in out
          and 'E0003' not in out, out[:500])

    # T8: el parado (job1) y uno vivo nuevo
    planta_lento()
    r, job2, pid2 = lanza()
    check('T8 (preparacion) un segundo trabajo vivo', mc.como_json(r).get('stillRunning') is True
          and pid2 > 0 and mc.pid_vivo(pid2), r[:300])
    out = deploy()
    check('T8 con un trabajo parado y otro vivo, BUILD-086 nombra el VIVO',
          mc.es(out, 'SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT') and job2 in out and job1 not in out, out[:500])

    # T7: el PAServer no contesta; lo que no se puede preguntar no niega (el Deploy fallaria despues por
    # su cuenta, al desplegar)
    open(SIN_PASERVER, 'w').close()
    try:
        out = deploy()
    finally:
        os.remove(SIN_PASERVER)
    check('T7 con el PAServer sin contestar no se sabe si vive: el Deploy no se niega por el (llega al '
          'compilador)',
          not mc.es(out, 'SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT') and mc.NO_COMPILA in out, out[:500])

    r = call('delphi_paserver', {'command': 'kill', 'profile': PERFIL, 'project': DPROJ, 'job': job2}, t=180)
    check('(limpieza) kill del segundo trabajo', mc.como_json(r).get('killed') is True and espera_muerto(pid2),
          r[:300])

    # T9: los que este proceso VIO acabar no se preguntan en cada Deploy
    for job in (job1, job2):
        r = call('delphi_paserver', {'command': 'output', 'profile': PERFIL, 'project': DPROJ, 'job': job}, t=180)
        check('T9 (preparacion) output de %s: acabado' % job, mc.como_json(r).get('stillRunning') is False, r[:300])
    LOG = os.path.join(BASE, 'stub.log')
    open(LOG, 'w').close()
    out = deploy()
    with open(LOG, encoding='utf-8') as f:
        preguntas = [ln.strip() for ln in f if '--get' in ln and '.pid' in ln]
    check('T9 con los dos trabajos acabados y leidos, el Deploy no pregunta por sus .pid (ROJO: un --get por '
          'trabajo) y pasa la puerta (llega al compilador)',
          not preguntas and mc.NO_COMPILA in out, (preguntas, out[:300]))
finally:
    # lo que siga vivo, por su pid MEDIDO
    for p in PIDS:
        if mc.pid_vivo(p):
            subprocess.run(['taskkill', '/PID', str(p), '/T', '/F'], capture_output=True)
    srv.mata()
mc.fin('trabajo vivo y deploy (W16 de la 1.35)')
