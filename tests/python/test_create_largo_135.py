# -*- coding: utf-8 -*-
r"""Z2#5 de las revisiones de la 1.35 (W3c): delphi_create de un PROYECTO en una carpeta tan honda que
solo algunos de sus ficheros pasan del largo que escribe el servidor (GUARD-028) negaba, y dejaba
escritos los de antes: medio proyecto (medido el 17-dic con sonda_z2_5.py: con 222-226 caracteres
quedaban P.dpr y P.dproj). CreateDelphiProject miraba antes de escribir los choques con lo que ya
existe, no la puerta de cada fichero; ahora cada destino pasa por WriteTargetDenied antes de crear
nada (la carpeta tampoco).

  L1 en cada largo de carpeta alrededor del limite, kind=vcl (el que mas ficheros escribe): o crea
     el proyecto ENTERO, o niega y no deja NADA (ni ficheros ni la carpeta).
     ROJA contra el build sin el arreglo: en algun largo niega y quedan ficheros.
  L2 la medida es util: hay largos que crean y largos que niegan con GUARD-028.
  L3 lo que crea, entero: el .dpr, el .dproj, la unidad y su .dfm (L1 solo miraba lo que niega;
     revisor del paisaje de la ronda de la 1.35).

Uso:  python tests/python/test_create_largo_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: W3c, delphi_create de un proyecto, todo o nada tambien por el largo'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('create-largo-135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='largo', t=300)


def carpeta_de(largo):
    d = JAIL
    while len(d) < largo:
        d = os.path.join(d, 'x' * min(20, largo - len(d) - 1))
    return d


def lo_que_queda():
    quedan = []
    for raiz, ds, fs in os.walk(JAIL):
        quedan += [os.path.join(raiz, f) for f in fs]
    return quedan


try:
    medias = []     # largos que niegan y dejan algo
    incompletos = []  # largos que crean y les falta algo
    crean, niegan = 0, 0
    for largo in range(200, 246):
        d = carpeta_de(largo)
        r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': 'P', 'dir': d})
        if mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'):
            crean += 1
            exts = sorted({os.path.splitext(q)[1].lower() for q in lo_que_queda()})
            if not {'.dpr', '.dproj', '.pas', '.dfm'} <= set(exts):
                incompletos.append((len(d), exts))
        else:
            if mc.es(r, 'SR_GUARD_RUTA_LARGA_FMT'):
                niegan += 1
            if lo_que_queda() or os.path.isdir(d):
                medias.append((len(d), sorted(os.path.basename(q) for q in lo_que_queda())))
        mc.borra(JAIL)
        os.makedirs(JAIL)
    check('L1 en cada largo, kind=vcl: el proyecto entero o nada (ni ficheros ni carpeta)', not medias, medias[:5])
    check('L2 la medida es util: hay largos que crean (%d) y largos que niegan con GUARD-028 (%d)' % (crean, niegan),
          crean > 0 and niegan > 0, (crean, niegan))
    check('L3 cada proyecto que crea esta entero: .dpr, .dproj, la unidad y su .dfm', not incompletos,
          incompletos[:5])
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
