# -*- coding: utf-8 -*-
"""F22 y F23 de la auditoria externa de la 1.35 (GPT Astra 6.3), medidos el 20-dic-2026 con un proyecto del sandbox:

F22: add-resource daba por buena una {$R *.dres} que en el .dpr solo estaba DENTRO de un condicional, y contestaba
CFG-167 ("inside the executable"): el Release salia sin el recurso (FindResource, medido). Y remove-resource quitaba
solo la PRIMERA: con una en cada rama, el Release seguia enlazando el .dres viejo con el recurso "quitado" dentro.
El mismo bucle, ciego a las ramas, en add-unit/remove-unit de un .rc. Ahora: por EL lector de directivas
(PrimerCondicionalAbierto), una que solo esta bajo condicion se dice (CFG-177) y la baja las quita todas.

F23: con un DeployFile manual de clase File del mismo fichero, add-resource no creaba el suyo y CFG-167 decia que si;
y CFG-169 decia "its deploy entry" sin haber quitado ninguno.

  R1 la unica {$R *.dres} dentro de {$IFDEF DEBUG}: add-resource -> CFG-177 y NADA escrito (ROJO contra la 1.35.0)
  R2 un recurso con su {$R *.dres} en cada rama de un {$IFDEF}/{$ELSE}: remove-resource las quita TODAS (ROJO)
  R3 un .rc cuya unica directiva esta bajo condicion: add-unit -> CFG-177 y nada escrito (ROJO)
  R4 F23: con un despliegue manual (clase File) del fichero, CFG-167 dice que ya lo despliega uno de clase File
     (ROJO); y al quitarlo, CFG-169 no dice que quito un despliegue suyo (ROJO)
  R5 control: un proyecto normal, add-resource y remove-resource como siempre (la directiva entra y sale)
  R6 (D08 de la auditoria diferencial de la 1.36.0) sin directiva y con "program X; {$IFDEF DEBUG}" en la cabecera:
     su sitio cae DENTRO del condicional -> add-resource CFG-178 y NADA escrito (ROJO contra la 1.36.0: la metia alli
     con CFG-167 y el Release salia sin el recurso, medido con FindResource)
  R7 lo mismo con un .rc: add-unit -> CFG-178 y nada escrito (ROJO)
  R8 control: el {$IFDEF DEBUG} en la linea siguiente a la cabecera -> la directiva entra, FUERA del condicional

Uso:  python tests/python/test_recursos_condicion_136.py [exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('recursos_condicion_136')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='recursos-condicion', t=300)


def lee(p):
    with open(p, encoding='utf-8-sig', newline='') as f:
        return f.read()


def escribe(p, t):
    with open(p, 'w', encoding='utf-8', newline='') as f:
        f.write(t)


def proyecto(nombre):
    d = os.path.join(JAIL, nombre)
    srv.call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': d}, t=120)
    with open(os.path.join(d, 'marca.bin'), 'wb') as f:
        f.write(b'MARCA-136')
    with open(os.path.join(d, 'Recursos.rc'), 'w', newline='') as f:
        f.write('MARCARC RCDATA "marca.bin"\r\n')
    return d, os.path.join(d, nombre + '.dpr'), os.path.join(d, nombre + '.dproj')


def cfg(**kw):
    return srv.call('delphi_config', kw, t=120)


def dres(t):
    return len(re.findall(r'\{\$R \*\.dres\}', t))


try:
    d, dpr, dproj = proyecto('R1')
    t = lee(dpr)
    escribe(dpr, t.replace('{$R *.res}', '{$R *.res}\r\n{$IFDEF DEBUG}{$R *.dres}{$ENDIF}', 1))
    antes = (lee(dpr), lee(dproj))
    r = cfg(command='add-resource', project=dproj, path=os.path.join(d, 'marca.bin'), name='MARCA')
    check('R1 la unica {$R *.dres} bajo {$IFDEF DEBUG}: CFG-177 y nada escrito (ROJO contra la 1.35.0: CFG-167)',
          mc.abre(r, 'SR_DIRECTIVA_SOLO_BAJO_CONDICION_FMT') and (lee(dpr), lee(dproj)) == antes, r[:400])

    d, dpr, dproj = proyecto('R2')
    r = cfg(command='add-resource', project=dproj, path=os.path.join(d, 'marca.bin'), name='MARCA')
    t = lee(dpr)
    escribe(dpr, t.replace('{$R *.dres}', '{$IFDEF DEBUG}{$R *.dres}{$ELSE}{$R *.dres}{$ENDIF}', 1))
    r = cfg(command='remove-resource', project=dproj, path=os.path.join(d, 'marca.bin'))
    check('R2 una {$R *.dres} en cada rama: remove-resource las quita TODAS (ROJO contra la 1.35.0: quedaba la del '
          'ELSE)', mc.abre(r, 'SN_RECURSO_REMOVED_FMT') and dres(lee(dpr)) == 0, (r[:300], lee(dpr)[-300:]))

    d, dpr, dproj = proyecto('R3')
    t = lee(dpr)
    escribe(dpr, t.replace('{$R *.res}', "{$R *.res}\r\n{$IFDEF DEBUG}{$R 'Recursos.res' 'Recursos.rc'}{$ENDIF}", 1))
    antes = (lee(dpr), lee(dproj))
    r = cfg(command='add-unit', project=dproj, path=os.path.join(d, 'Recursos.rc'))
    check('R3 un .rc cuya unica directiva esta bajo condicion: add-unit -> CFG-177 y nada escrito (ROJO contra la '
          '1.35.0)', mc.abre(r, 'SR_DIRECTIVA_SOLO_BAJO_CONDICION_FMT') and (lee(dpr), lee(dproj)) == antes, r[:400])

    d, dpr, dproj = proyecto('R4')
    # (la plataforma y la configuracion ACTIVAS de un proyecto nuevo son las de Debug: una de las dos de Windows)
    rd = ' | '.join(cfg(command='add-deployfile', project=dproj, path=os.path.join(d, 'marca.bin'), remotedir='datos',
                        platform=p, config='Debug')[:120] for p in ('Win32', 'Win64'))
    r = cfg(command='add-resource', project=dproj, path=os.path.join(d, 'marca.bin'), name='MARCA')
    check('R4 F23: con un despliegue manual de clase File, CFG-167 dice que ya lo lleva ese (ROJO contra la 1.35.0: '
          'decia que anadia el suyo)', mc.abre(r, 'SN_RECURSO_ADDED_FMT')
          and mc.trozo_de_formato('SF_RECURSO_DESPLIEGUE_YA_FMT', 0) in r, (rd[:200], r[:400]))
    r = cfg(command='remove-resource', project=dproj, path=os.path.join(d, 'marca.bin'))
    check('R4b ...y al quitarlo, CFG-169 dice que no tenia despliegue propio (ROJO contra la 1.35.0: "its deploy '
          'entry")', mc.abre(r, 'SN_RECURSO_REMOVED_FMT') and mc.catalogo()['SF_RECURSO_SIN_DESPLIEGUE_PROPIO'] in r,
          r[:400])

    d, dpr, dproj = proyecto('R5')
    r = cfg(command='add-resource', project=dproj, path=os.path.join(d, 'marca.bin'), name='MARCA')
    entra = dres(lee(dpr)) == 1 and mc.catalogo()['SF_RECURSO_DESPLIEGUE_NUEVO'] in r
    r2 = cfg(command='remove-resource', project=dproj, path=os.path.join(d, 'marca.bin'))
    check('R5 control: un proyecto normal, la directiva entra (con su despliegue nuevo) y sale (con el suyo)',
          entra and dres(lee(dpr)) == 0 and mc.trozo_de_formato('SF_RECURSO_DESPLIEGUES_QUITADOS_FMT', 0) in r2,
          (r[:300], r2[:300]))

    def cabecera(nombre, texto):
        d, dpr, dproj = proyecto(nombre)
        escribe(dpr, texto % nombre + 'begin\r\nend.\r\n')
        return d, dpr, dproj

    EN_LA_CABECERA = 'program %s; {$IFDEF DEBUG}\r\n{$APPTYPE CONSOLE}\r\n{$ENDIF}\r\n'
    d, dpr, dproj = cabecera('R6', EN_LA_CABECERA)
    antes = (lee(dpr), lee(dproj))
    r = cfg(command='add-resource', project=dproj, path=os.path.join(d, 'marca.bin'), name='MARCA')
    check('R6 D08: "program R6; {$IFDEF DEBUG}" y sin directiva: add-resource -> CFG-178 y nada escrito (ROJO contra la '
          '1.36.0: {$R *.dres} dentro del IFDEF con CFG-167)',
          mc.abre(r, 'SR_DIRECTIVA_SITIO_BAJO_CONDICION_FMT') and (lee(dpr), lee(dproj)) == antes, (r[:400], lee(dpr)))
    d, dpr, dproj = cabecera('R7', EN_LA_CABECERA)
    antes = (lee(dpr), lee(dproj))
    r = cfg(command='add-unit', project=dproj, path=os.path.join(d, 'Recursos.rc'))
    check('R7 D08 con un .rc: add-unit -> CFG-178 y nada escrito (ROJO contra la 1.36.0: CFG-159 con la directiva dentro)',
          mc.abre(r, 'SR_DIRECTIVA_SITIO_BAJO_CONDICION_FMT') and (lee(dpr), lee(dproj)) == antes, (r[:400], lee(dpr)))
    d, dpr, dproj = cabecera('R8', 'program %s;\r\n{$IFDEF DEBUG}\r\n{$APPTYPE CONSOLE}\r\n{$ENDIF}\r\n')
    r = cfg(command='add-resource', project=dproj, path=os.path.join(d, 'marca.bin'), name='MARCA')
    t = lee(dpr)
    check('R8 control: el {$IFDEF DEBUG} en su linea -> la directiva entra, antes del condicional',
          mc.abre(r, 'SN_RECURSO_ADDED_FMT') and dres(t) == 1 and t.find('{$R *.dres}') < t.find('{$IFDEF DEBUG}'),
          (r[:300], t))
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('recursos bajo un condicional y lo que se dice de sus despliegues (F22/F23 de la auditoria externa de la 1.35)')
