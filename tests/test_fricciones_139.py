# -*- coding: utf-8 -*-
"""Cuatro fricciones pequenas de los informes de los agentes (E7, E10, E11 y E15 de la 1.39).

  P1 la posicion que da delphi_search para "&Type" vale en definition, references y en el preview de un rename
     (ROJO con la 1.38: LSP-029 y LSP-030; una columna mas alla, si)
  P2 ...y contesta lo mismo que la de "Type"
  P3 un USO de un nombre escapado no lo resuelve el motor, ni en el nombre, y la respuesta lo dice entre lo que no contesta
  D1 delphi_build de un paquete dice donde dejo su .dcp, y esta alli (ROJO con la 1.38)
  D2 ...tambien cuando va en otra carpeta que el .bpl
  D3 un programa no lo dice
  D4 con una carpeta para Debug y otra para Release, la de ESE build, con los dos .dcp ya en su sitio (ROJO con la candidata
     r1 de la 1.39: tras compilar Release contestaba el de Debug; segundo lector)
  V1 set-property VerInfo_AutoIncVersion=true sin un VerInfo_Build en el grupo de ese build: lo avisa, con la version que
     lleva hoy, la que tendria y la llamada que lo pone
  V2 ...y es verdad: el build siguiente escribe esa version
  V3 con su VerInfo_Build puesto, sin aviso, y msbuild cuenta desde el
  V4 un proyecto nuevo (1.0.0.0) no baja: sin aviso (ROJO con la r1: "goes DOWN"), y sale 1.0.0.1
  L1 una unidad que ningun proyecto alcanza se niega en diagnostics, como dice ahora su descripcion

Uso:  python tests/test_fricciones_139.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('fricciones_139')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='fricciones-139', t=240)
call = s.call


def crea(kind, nombre):
    r = call('delphi_create', {'kind': kind, 'name': nombre, 'dir': os.path.join(JAIL, nombre)})
    return os.path.join(JAIL, nombre, nombre + '.dproj'), r


def pon(dproj, nombre, valor, **kw):
    return call('delphi_config', dict({'command': 'set-property', 'project': dproj, 'name': nombre, 'value': valor}, **kw))


def compila(dproj, **kw):
    r = call('delphi_build', dict({'project': dproj, 'platform': 'Win64', 'config': 'Release'}, **kw))
    return r, (mc.como_json(r) or {})


def suyo(dproj, nombre, grupo):
    """El valor de esa propiedad en el PropertyGroup con esa Condition ('' si no esta)."""
    xml = mc.lee(dproj)
    v = ''
    for m in re.finditer(r"(?s)<PropertyGroup Condition=\"'\$\(([^)]+)\)'!=''\">(.*?)</PropertyGroup>", xml):
        if m.group(1) == grupo:
            for w in re.findall(r'<%s>([^<]*)</%s>' % (nombre, nombre), m.group(2)):
                v = w
    return v


try:
    # ---- P: la posicion de un nombre escapado
    P, r = crea('project-console', 'Escapado')
    U = os.path.join(JAIL, 'Escapado', 'UEsc.pas')
    call('delphi_create', {'kind': 'unit', 'name': 'UEsc', 'project': P, 'content':
         'unit UEsc;\r\n\r\ninterface\r\n\r\ntype\r\n  TCosa = class\r\n    &Type: Integer;\r\n    procedure Pinta;\r\n  end;\r\n\r\n'
         'implementation\r\n\r\nprocedure TCosa.Pinta;\r\nbegin\r\n  &Type := &Type + 1;\r\nend;\r\n\r\nend.\r\n'})
    j = mc.como_json(call('delphi_search', {'root': U, 'query': '&Type'})) or {}
    hits = [h for f in j.get('folders', []) for x in f.get('files', []) for h in x.get('hits', [])]
    pos = [(h['line0'], h['character0']) for h in hits]
    linea = mc.lee(U).splitlines()
    check('fixture: search da la posicion del &', len(pos) >= 2 and linea[pos[0][0]][pos[0][1]] == '&', (pos, str(j)[:300]))
    L, C = pos[0]  # donde se declara: lo unico que el motor resuelve de un nombre escapado (P3)

    def pregunta(tool, col, **mas):
        return call(tool, dict({'path': U, 'line': L, 'character': col}, **mas))

    def limpia(t):
        return re.sub(r'"(durationMs|ms|seconds)":[\d.]+', '', t)
    pares = [(t, pregunta(t, C, **m), pregunta(t, C + 1, **m)) for t, m in (
        ('delphi_definition', {}), ('delphi_hover', {}), ('delphi_references', {}),
        ('delphi_rename_symbol', {'newname': 'Clase', 'mode': 'preview'}))]
    check('P1 en el & contestan (ROJO con la 1.38: LSP-029 y LSP-030); hover no, ni en el nombre: es del motor',
          all(not mc.fallo(a) and not mc.es(a, 'SR_LSP_NO_IDENTIFIER') and not mc.es(a, 'SN_LSP_NULL_NOTE') for t, a, _ in pares if t != 'delphi_hover'),
          [(t, a[:200]) for t, a, _ in pares])
    check('P2 ...lo mismo que en el nombre', all(limpia(a) == limpia(b) for _, a, b in pares),
          [(t, a[:150], b[:150]) for t, a, b in pares if limpia(a) != limpia(b)])

    L, C = pos[1]
    uso = [pregunta(t, C + 1) for t in ('delphi_definition', 'delphi_references')]
    check('P3 un uso no lo resuelve el motor, y se dice', all('a use of a name written with &' in r for r in uso), [r[-300:] for r in uso])

    # ---- D: el .dcp de un paquete
    PK, r = crea('project-package', 'Paquete')
    r, j = compila(PK)
    dcp = mc.real(j.get('dcp') or '')
    check('D1 el build de un paquete dice donde esta su .dcp, y esta alli (ROJO con la 1.38)',
          mc.compila(r) and dcp.lower().endswith('paquete.dcp') and os.path.isfile(dcp), r[:500])
    otra = os.path.join(JAIL, 'Paquete', 'dcps')
    r0 = pon(PK, 'DCC_DcpOutput', '.\\dcps')
    r, j = compila(PK)
    dcp = mc.real(j.get('dcp') or '')
    check('D2 ...tambien en otra carpeta que el .bpl', mc.compila(r) and os.path.isfile(dcp)
          and os.path.samefile(os.path.dirname(dcp), otra)
          and not os.path.samefile(os.path.dirname(mc.real(j.get('output') or '')), otra), (r[:500], r0[:200]))
    r, j = compila(P)
    check('D3 un programa no lo dice', mc.compila(r) and 'dcp' not in j and j.get('output'), r[:300])
    DOS, r = crea('project-package', 'DosCarpetas')
    suya = {}
    for c in ('Debug', 'Release'):
        pon(DOS, 'DCC_DcpOutput', '.\\dcp' + c, platform='Win64', config=c)
    for c in ('Debug', 'Release', 'Debug'):
        r, j = compila(DOS, config=c)
        suya.setdefault(c, []).append(os.path.basename(os.path.dirname(mc.real(j.get('dcp') or ''))) if mc.compila(r) else r[:300])
    check('D4 con una carpeta por configuracion, la de ese build (ROJO con la r1)',
          suya == {'Debug': ['dcpDebug'] * 2, 'Release': ['dcpRelease']}, suya)

    # ---- V: el autoincremento
    V, r = crea('project-vcl', 'Version')
    r0 = call('delphi_config', {'command': 'set-version', 'project': V, 'version': '1.2.3.45', 'include': True})
    r = pon(V, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    check('V1 sin un VerInfo_Build en el grupo de ese build: el aviso, con la version de hoy, la que tendria y la llamada',
          '1.2.3.45 now' in r and 'is 1.2.3.1 after' in r and 'name=VerInfo_Build' in r and 'platform=Win64 config=Release' in r, (r, r0))

    def claves(d):
        return [suyo(d, 'VerInfo_Keys', g) for g in ('Cfg_1_Win64', 'Cfg_2_Win64')]
    r, j = compila(V)
    check('V2 ...y es verdad: msbuild escribe esa version', mc.compila(r) and any('FileVersion=1.2.3.1;' in k for k in claves(V)),
          (claves(V), r[:300]))
    W, r = crea('project-vcl', 'Sembrada')
    pon(W, 'VerInfo_IncludeVerInfo', 'true')
    pon(W, 'VerInfo_Build', '41', platform='Win64', config='Release')
    r = pon(W, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    r2, j = compila(W)
    contado = [suyo(W, 'VerInfo_Build', g) for g in ('Cfg_1_Win64', 'Cfg_2_Win64')]
    check('V3 con el suyo puesto, sin aviso, y cuenta desde el', 'name=VerInfo_Build' not in r and mc.compila(r2)
          and '42' in contado, (r, contado))
    N, r = crea('project-vcl', 'Nueva')
    pon(N, 'VerInfo_IncludeVerInfo', 'true')
    r = pon(N, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    r2, j = compila(N)
    check('V4 de 1.0.0.0 no baja: sin aviso (ROJO con la r1), y sale 1.0.0.1', mc.es(r, 'SN_CFG_PROPERTY_PUESTA_FMT')
          and 'name=VerInfo_Build' not in r and mc.compila(r2) and any('FileVersion=1.0.0.1;' in k for k in claves(N)), (r, claves(N)))

    # ---- L: una unidad sin proyecto
    suelta = os.path.join(BASE, 'jail', 'suelta')
    call('delphi_create', {'kind': 'unit', 'name': 'USola', 'dir': suelta})
    r = call('delphi_diagnostics', {'path': os.path.join(suelta, 'USola.pas')})
    check('L1 una unidad que ningun proyecto alcanza se niega en diagnostics', mc.es(r, 'SR_LSP_LINT_SIN_AJUSTES_FMT'), r[:300])
finally:
    s.cierra()

mc.fin('fricciones de los informes (1.39)')
