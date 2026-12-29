# -*- coding: utf-8 -*-
"""Las paredes de Hermes (1.14.1).

Tres informes de Hermes en la VM 13.2 (5-oct-2026, con la 1.13.1) que seguian
vivos en la 1.14.0, medidos el 6-oct-2026 antes de tocar nada.

  P1  delphi_diagnostics de una unidad SIN ajustes de proyecto (ningun
      .delphilsp.json ni .dproj desde su carpeta hacia arriba) contesta
      LSP-035 NOT_FOUND en el acto: el motor sin ajustes no publica NUNCA
      (medido: 4,5 min con una unidad valida, 80 s con un error de sintaxis;
      Hermes se fue a los 300 s de su cliente creyendo caido el transporte).
      Antes: "in-progress, llama otra vez" para siempre
  P2  ...y no arranca un motor para nada: el servidor no tiene ni un
      DelphiLSP hijo despues
  P3  (guarda) una unidad que NINGUN proyecto lista pero que vive junto a uno
      SI se analiza con los ajustes de ese proyecto: su E2029, no LSP-035 (la
      regla es "sin ajustes", no "sin registrar"; medido el mismo dia)
  P4  (guarda) delphi_config add-unit con unit= ANADE la unidad: "unit" es
      un alias de path desde la 0.64 (ApplyArgAliases). El rechazo "con el
      esquema entero" que conto Hermes no salio del servidor: su puente
      valida en local antes de enviar (el esquema no prohibe propiedades
      extra; medido el 6-oct-2026)
  P5  delphi_build target=<plataforma> (Win32, win64): BUILD-004 dice que es
      una plataforma y que va en platform=, con su nombre canonico
  P6  (guarda) un target que no es plataforma: BUILD-004 sin esa pista
  P7  delphi_list POR PAGINAS, como su hermana delphi_search: cortaba en 500
      y lo de detras no se alcanzaba (Hermes en la raiz de referencia de un
      ERP: las 500 primeras eran copias de backups\\). 720 ficheros: pagina de
      500 con hasMore/nextOffset y LIST-010; byFolder dice donde estan (la
      carpeta de las copias primero); recorrer nextOffset llega a TODOS sin
      repetir; maxresults=50 da 50; un offset pasado el final, 0 y sin mas
  P7b ...y un maxresults por ENCIMA del tope (5000) daba 500 EN SILENCIO (Hermes,
      revision completa de la 1.27.0, en delphi_list y delphi_search): la
      pagina lo dice en pageNote, LIST-017, solo cuando el tope es el que
      corta (con lo que queda cabiendo, o sin pedir mas, no)
  P8  ...y el modo dirs=true igual: 510 carpetas, 500 + 10, LIST-013
  (P9, la purga del arranque de una raiz de red repetida en dos workspaces,
      salio con esa purga en la 1.23: V31, el arranque no toca las raices)

Usage:  python tests/python/test_paredes_1141.py [path-to-DelphiLspMcp.exe]
"""
import os, subprocess, time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('paredes_1141')
EXEDIR = os.path.join(BASE, 'srv')
JAIL = os.path.join(BASE, 'jail')
SUELTA = os.path.join(JAIL, 'Suelta')
PROY = os.path.join(JAIL, 'Proy')
for d in (EXEDIR, SUELTA):
    os.makedirs(d)
EXE = mc.copia_exe(EXEDIR)

# una unidad valida, en una carpeta sin proyecto ni ajustes en ningun sitio
# de la jaula que la nombre
USUELTA = os.path.join(SUELTA, 'USuelta.pas')
with open(USUELTA, 'w', newline='\r\n') as f:
    f.write('unit USuelta;\n\ninterface\n\nfunction Suma(A, B: Integer): Integer;\n\n'
            'implementation\n\nfunction Suma(A, B: Integer): Integer;\nbegin\n'
            '  Result := A + B;\nend;\n\nend.\n')

# P7/P8: un arbol que no cabe en una pagina, con las copias delante (como en
# la raiz de Hermes) y lo vivo detras
LISTA = os.path.join(JAIL, 'Lista')
for sub, n in (('backups\\Old', 600), ('src\\Live', 120)):
    d = os.path.join(LISTA, sub)
    os.makedirs(d)
    for i in range(n):
        with open(os.path.join(d, 'U%s%03d.pas' % (sub[0], i)), 'w') as f:
            f.write('unit U%s%03d;\ninterface\nimplementation\nend.\n' % (sub[0], i))
MUCHAS = os.path.join(JAIL, 'Muchas')
for i in range(510):
    os.makedirs(os.path.join(MUCHAS, 'c%03d' % i))

TOKEN = 'pared-1141'
with open(os.path.join(EXEDIR, 'settings.ini'), 'w') as f:
    f.write('\n'.join(['[Workspace.Pared]', 'Token=%s' % TOKEN, 'Roots=%s' % JAIL, '']))

cat = mc.catalogo()
puerto = mc.puerto_libre()
salida = open(os.path.join(BASE, 'servidor.txt'), 'wb')
env = mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'})
proc = mc.lanza_http(EXE, puerto, env, stdout=salida, stderr=subprocess.STDOUT)
c = mc.Http(puerto, TOKEN, t=120, respaldo_json=True)
c.session('paredes-1141')


def llama(tool, args, t=120):
    return mc.texto(c.call_msg(tool, args, t), True)


def pista(nombre, *valores):
    tx = cat[nombre]
    return tx % valores if valores else tx


try:
    # ------------------------------------------------------------- P1/P2
    t0 = time.time()
    t = llama('delphi_diagnostics', {'path': USUELTA}, 120)
    dt = time.time() - t0
    check('P1 diagnostics de una unidad sin ajustes de proyecto: LSP-035 NOT_FOUND, no "in-progress"',
          mc.abre(t, 'SR_LSP_LINT_SIN_AJUSTES_FMT') and mc.resultado(t) == 'NOT_FOUND'
          and 'in-progress' not in t, t[:400])
    check('P1 ...en el acto (%.1f s), no tras la espera del lint' % dt, dt < 15, '%.1f s' % dt)
    check('P1 ...y dice la salida: add-unit o crear el proyecto',
          'add-unit' in t and 'delphi_create' in t, t[:400])
    check('P2 ...sin arrancar un motor para nada: ningun DelphiLSP hijo del servidor',
          mc.hijos_lsp(proc.pid) == [], mc.hijos_lsp(proc.pid))

    # ---------------------------------------------------------------- P3
    r = llama('delphi_create', {'kind': 'project-vcl', 'name': 'Proy', 'dir': PROY}, 120)
    UFUERA = os.path.join(PROY, 'UFuera.pas')
    with open(UFUERA, 'w', newline='\r\n') as f:
        f.write('unit UFuera;\n\ninterface\n\nfunction Doble(A: Integer): Integer;\n\n'
                'implementation\n\nfunction Doble(A: Integer): Integer;\nbegin\n'
                '  Result := A * 2 +;\nend;\n\nend.\n')
    t = llama('delphi_diagnostics', {'path': UFUERA}, 180)
    if mc.como_json(t).get('status') == 'in-progress':  # el primer lint de un motor frio
        t = llama('delphi_diagnostics', {'path': UFUERA}, 180)
    check('P3 (guarda) una unidad sin registrar JUNTO a un proyecto se analiza con sus ajustes: E2029, no LSP-035',
          'E2029' in t and not mc.es(t, 'SR_LSP_LINT_SIN_AJUSTES_FMT'), '%s | %s' % (r[:150], t[:400]))
    # el control de P2: con ajustes el motor SI arranca, y la sonda lo ve; sin el, "ningun hijo" pasaba
    # tambien con una sonda que no encontrara ninguno (revisor de baterias de la 1.27)
    check('P2 control: tras P3 (con ajustes) hay un DelphiLSP hijo del servidor, y la sonda lo ve',
          mc.hijos_lsp(proc.pid) != [], mc.hijos_lsp(proc.pid))

    # ---------------------------------------------------------------- P4
    DPROJ = os.path.join(PROY, 'Proy.dproj')
    t = llama('delphi_config', {'project': DPROJ, 'command': 'add-unit', 'unit': UFUERA})
    with open(os.path.join(PROY, 'Proy.dpr'), encoding='utf-8-sig') as f:
        dpr = f.read()
    check('P4 (guarda) delphi_config add-unit con unit= anade la unidad: alias de path',
          mc.abre(t, 'SN_UNIT_ADDED_FMT') and 'UFuera' in dpr, t[:400])

    # ------------------------------------------------------------- P5/P6
    t = llama('delphi_build', {'project': DPROJ, 'target': 'Win32'})
    check('P5 delphi_build target=Win32: BUILD-004 dice que es una plataforma y que va en platform=',
          mc.abre(t, 'SR_BUILD_TARGET_FMT')
          and pista('SF_BUILD_TARGET_ES_PLATAFORMA_FMT', 'Win32', 'Win32') in t, t[:500])
    t = llama('delphi_build', {'project': DPROJ, 'target': 'win64'})
    check('P5 ...en minusculas tambien, con el nombre canonico (Win64)',
          pista('SF_BUILD_TARGET_ES_PLATAFORMA_FMT', 'win64', 'Win64') in t, t[:500])
    t = llama('delphi_build', {'project': DPROJ, 'target': 'Rebuild'})
    check('P6 (guarda) un target que no es plataforma: BUILD-004 sin esa pista',
          mc.abre(t, 'SR_BUILD_TARGET_FMT') and 'is a platform' not in t, t[:400])

    # ---------------------------------------------------------------- P7
    p1 = mc.como_json(llama('delphi_list', {'root': LISTA}))
    check('P7 delphi_list de 720: pagina de 500 con hasMore y nextOffset=500',
          p1.get('total') == 720 and p1.get('shown') == 500 and len(mc.ficheros(p1)) == 500
          and p1.get('hasMore') is True and p1.get('nextOffset') == 500,
          {k: p1.get(k) for k in ('total', 'shown', 'hasMore', 'nextOffset')})
    check('P7 ...LIST-010 dice cuantas de cuantas y la pagina siguiente',
          pista('SN_LIST_CAPPED_FMT', 500, 720, 500) in p1.get('shownNote', ''), p1.get('shownNote'))
    bf = p1.get('byFolder', [])
    check('P7 ...byFolder dice DONDE estan, la carpeta de las copias primero',
          bf[:2] == ['backups\\Old = 600', 'src\\Live = 120'], bf)
    check('P7 ...y con las dos dentro no dice que falte ninguna', len(bf) == 2 and 'byFolderNotShown' not in p1, (bf, p1.get('byFolderNotShown')))
    for n in range(12):
        os.makedirs(os.path.join(LISTA, 'pocas', 'c%02d' % n))
        mc.escribe_bytes(os.path.join(LISTA, 'pocas', 'c%02d' % n, 'U.pas'), b'unit U;\r\n')
    pp = mc.como_json(llama('delphi_list', {'root': os.path.join(LISTA, 'pocas'), 'maxresults': 5}))
    check('P7b doce carpetas: byFolder da diez y dice que faltan dos (ROJO: nada lo decia; Hermes, la r4 de la 1.38)',
          len(pp.get('byFolder') or []) == 10 and pp.get('byFolderNotShown') == 2, {k: pp.get(k) for k in ('total', 'byFolder', 'byFolderNotShown')})
    mc.borra(os.path.join(LISTA, 'pocas'))
    vistos, ofs, paginas = [], 0, 0
    while paginas < 10:
        pg = mc.como_json(llama('delphi_list', {'root': LISTA, 'offset': ofs}))
        paginas += 1
        vistos += [e['path'] for e in mc.ficheros(pg)]
        if not pg.get('hasMore'):
            break
        ofs = pg['nextOffset']
    check('P7 ...recorrer nextOffset llega a las 720 y sin repetir (lo vivo tambien)',
          len(vistos) == 720 and len(set(vistos)) == 720
          and sum(1 for v in vistos if 'Live' in v) == 120, (paginas, len(vistos), len(set(vistos))))
    p50 = mc.como_json(llama('delphi_list', {'root': LISTA, 'maxresults': 50}))
    check('P7 ...maxresults=50 da 50 y la siguiente en 50',
          p50.get('shown') == 50 and p50.get('nextOffset') == 50, {k: p50.get(k) for k in ('shown', 'nextOffset')})
    pg5k = mc.como_json(llama('delphi_list', {'root': LISTA, 'maxresults': 5000}))
    check('P7b maxresults=5000 sobre 720: 500 y LIST-017 dice el tope y lo pedido',
          pg5k.get('shown') == 500 and pista('SN_LISTAS_TOPE_FMT', 500, 5000) in pg5k.get('pageNote', ''),
          {k: pg5k.get(k) for k in ('shown', 'hasMore', 'pageNote')})
    pg5k2 = mc.como_json(llama('delphi_list', {'root': LISTA, 'maxresults': 5000, 'offset': 500}))
    check('P7b ...(guarda) si lo que queda cabe (220 desde 500), sin nota: el tope no corto nada',
          pg5k2.get('shown') == 220 and 'pageNote' not in pg5k2, {k: pg5k2.get(k) for k in ('shown', 'pageNote')})
    check('P7b ...(guarda) la pagina de siempre, sin maxresults, tampoco la lleva: no se pidio mas',
          p1.get('shown') == 500 and 'pageNote' not in p1, p1.get('pageNote'))
    sk = mc.como_json(llama('delphi_search', {'root': LISTA, 'query': 'implementation', 'maxresults': 5000}))
    check('P7b ...delphi_search igual (la misma pagina): 720 aciertos, 500 y LIST-017',
          sk.get('total') == 720 and sk.get('shown') == 500
          and pista('SN_LISTAS_TOPE_FMT', 500, 5000) in sk.get('pageNote', ''),
          {k: sk.get(k) for k in ('total', 'shown', 'pageNote')})
    pfin = mc.como_json(llama('delphi_list', {'root': LISTA, 'offset': 10000}))
    check('P7 ...un offset pasado el final: 0 y sin mas',
          pfin.get('total') == 720 and pfin.get('shown') == 0 and pfin.get('hasMore') is False,
          {k: pfin.get(k) for k in ('total', 'shown', 'hasMore')})

    # ---------------------------------------------------------------- P8
    d1 = mc.como_json(llama('delphi_list', {'root': MUCHAS, 'dirs': True}))
    d2 = mc.como_json(llama('delphi_list', {'root': MUCHAS, 'dirs': True, 'offset': d1.get('nextOffset', 0)}))
    n1 = [f['path'] for f in mc.ficheros(d1, hijos='dirs')]
    n2 = [f['path'] for f in mc.ficheros(d2, hijos='dirs')]
    check('P8 dirs=true por paginas: 500 + 10 de 510, sin repetir, con LIST-013',
          d1.get('total') == 510 and len(n1) == 500 and d1.get('nextOffset') == 500
          and pista('SN_LIST_DIRS_CAPPED_FMT', 500, 510, 500) in d1.get('shownNote', '')
          and len(n2) == 10 and d2.get('hasMore') is False
          and not set(n1) & set(n2),
          ({k: d1.get(k) for k in ('total', 'shown', 'nextOffset')}, len(n2)))
finally:
    proc.kill()
proc.wait(10)
salida.close()

mc.borra(BASE)  # no se quedaba en la maquina (revisor de baterias de la 1.27)
mc.fin('paredes 1.14.1 battery')
