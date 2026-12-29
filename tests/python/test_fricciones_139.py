# -*- coding: utf-8 -*-
"""Cuatro fricciones pequenas de los informes de los agentes (E7, E10, E11 y E15 de la 1.39).

  P1 la posicion que da delphi_search para "&Type" vale en definition, references y en el preview de un rename
     (ROJO con la 1.38: LSP-029 y LSP-030; una columna mas alla, si)
  P2 ...y contesta lo mismo que la de "Type"
  P3 un USO de un nombre escapado no lo resuelve el motor, ni en el nombre, y la respuesta lo dice entre lo que no contesta
  P4 hover no contesta ni donde se declara, y lo dice (ROJO con la r4: decia que ahi si; completo de la 1.39)
  D1 delphi_build de un paquete dice donde dejo su .dcp, y esta alli (ROJO con la 1.38)
  D2 ...tambien cuando va en otra carpeta que el .bpl
  D3 un programa no lo dice
  D4 con una carpeta para Debug y otra para Release, la de ESE build, con los dos .dcp ya en su sitio (ROJO con la candidata
     r1 de la 1.39: tras compilar Release contestaba el de Debug; segundo lector)
  R1 un rename de &Type a Clase deja Clase, y no &Clase, en la declaracion y en dos usos de una linea, y compila (ROJO con
     la r3 de la 1.39: Mistral 5 Nano, en su encargo dirigido)
  V1 set-property VerInfo_AutoIncVersion=true con platform y config deja en ese grupo las dos claves con que msbuild cuenta
     (VerInfo_Build y VerInfo_Keys), desde la version que lleva, y lo dice
  V2 ...y es verdad en el BINARIO: 1.2.3.45 y despues 1.2.3.46 (ROJO con la r3: avisaba, y lo que mandaba poner subia el
     contador y dejaba el binario siempre igual; esta bateria miraba el contador)
  V3 con su VerInfo_Build puesto antes, cuenta desde el, tambien en el binario (ROJO con la r3)
  V4 un proyecto nuevo: 1.0.0.0 y despues 1.0.0.1
  V5 sin platform ni config no escribe en el grupo de ningun build: dice que se repita con ellos
  V6 set-version despues: cuenta desde la nueva
  V7 un grupo con su VerInfo_Keys y sin VerInfo_Build (el proyecto del informe, y 8 de los 46 reales que pueden bajar)
  V8 sin platform ni config, los builds que bajarian se nombran aunque el de por defecto ya cuente
  V9 el binario que no lleva la version lo dice (V7 a V9, segundo lector de la r5)
  L1 una unidad que ningun proyecto alcanza se niega en diagnostics, como dice ahora su descripcion

Uso:  python tests/python/test_fricciones_139.py [ruta-a-DelphiLspMcp.exe]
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

    r = pregunta('delphi_hover', C + 1)
    check('P4 hover no contesta ni donde se declara, y lo dice', mc.es(r, 'SN_LSP_NULL_NOTE')
          and 'and delphi_hover not even there' in r, r[-400:])

    L, C = pos[1]
    uso = [pregunta(t, C + 1) for t in ('delphi_definition', 'delphi_references')]
    check('P3 un uso no lo resuelve el motor, y se dice', all('a use of a name written with &' in r for r in uso), [r[-300:] for r in uso])

    # ---- R: ...y su rename, escrito
    r = call('delphi_rename_symbol', {'path': U, 'line': pos[0][0], 'character': pos[0][1], 'newname': 'Clase', 'mode': 'apply'})
    queda = mc.lee(U)
    r2, j = compila(P)
    check('R1 &Type a Clase deja Clase, sin el &, tambien dos veces en una linea, y compila (ROJO con la r3)',
          '    Clase: Integer;' in queda and '  Clase := Clase + 1;' in queda and mc.compila(r2), (queda, r[-600:], r2[:300]))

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

    # ---- V: el autoincremento. El juez es el binario: el contador del .dproj puede subir y el no moverse
    def dos_builds(dproj):
        """La version de los binarios de dos builds seguidos de Release."""
        v = []
        for _ in range(2):
            r, j = compila(dproj)
            v.append(mc.version_del_exe(mc.real(j.get('output') or '')) if mc.compila(r) else r[:300])
        return v

    def del_grupo(dproj, cfg='Cfg_2_Win64'):
        m = re.search(r'FileVersion=([\d.]*)', suyo(dproj, 'VerInfo_Keys', cfg))
        return suyo(dproj, 'VerInfo_Build', cfg), m.group(1) if m else ''
    SIEMBRA, OTRO = mc.trozo_de_formato('SF_CFG_AUTOINC_SIEMBRA_FMT', 0), mc.trozo_de_formato('SF_CFG_AUTOINC_SIN_GRUPO_FMT', 0)
    SIN_ELLA = mc.catalogo()['SF_CFG_AUTOINC_NO_INCLUIDA'].strip()
    V, r = crea('project-vcl', 'Version')
    r0 = call('delphi_config', {'command': 'set-version', 'project': V, 'version': '1.2.3.45', 'include': True})
    r = pon(V, 'VerInfo_AutoIncVersion', 'true')
    check('V5 sin platform ni config: que se repita con ellos, y en el grupo de ningun build se escribe nada', OTRO in r
          and 'Win64 Release (1.2.3.45)' in r and SIEMBRA not in r
          and [del_grupo(V, g) for g in ('Cfg_1_Win64', 'Cfg_2_Win64')] == [('', '')] * 2, (r, r0))
    r = pon(V, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    check('V1 con ellos, las dos claves con que cuenta msbuild en ese grupo, desde la version que lleva, y se dice',
          SIEMBRA in r and '1.2.3.45' in r and del_grupo(V) == ('45', '1.2.3.45') and del_grupo(V, 'Cfg_1_Win64') == ('', ''), (r, del_grupo(V)))
    v = dos_builds(V)
    check('V2 ...y es verdad en el binario (ROJO con la r3)', v == ['1.2.3.45', '1.2.3.46'], (v, del_grupo(V)))
    call('delphi_config', {'command': 'set-version', 'project': V, 'version': '2.0.0.10'})
    v = dos_builds(V)
    check('V6 set-version despues: cuenta desde la nueva', v == ['2.0.0.10', '2.0.0.11'], (v, del_grupo(V)))
    W, r = crea('project-vcl', 'Sembrada')
    call('delphi_config', {'command': 'set-version', 'project': W, 'version': '1.0.0.7', 'include': True})
    pon(W, 'VerInfo_Build', '41', platform='Win64', config='Release')
    r = pon(W, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    v = dos_builds(W)
    check('V3 con su VerInfo_Build puesto antes, desde el, tambien en el binario (ROJO con la r3)',
          '1.0.0.41' in r and v == ['1.0.0.41', '1.0.0.42'], (r, v, del_grupo(W)))
    N, r = crea('project-vcl', 'Nueva')
    call('delphi_config', {'command': 'set-version', 'project': N, 'version': '1.0.0.0', 'include': True})
    r = pon(N, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    v = dos_builds(N)
    check('V4 un proyecto nuevo, desde 1.0.0.0', mc.es(r, 'SN_CFG_PROPERTY_PUESTA_FMT') and v == ['1.0.0.0', '1.0.0.1'], (r, v))
    I, r = crea('project-vcl', 'DelInforme')
    call('delphi_config', {'command': 'set-version', 'project': I, 'version': '2.98.0.3', 'include': True})
    pon(I, 'VerInfo_Keys', 'CompanyName=;FileVersion=2.98.0.10;ProductVersion=2.98', platform='Win64', config='Release')
    r = pon(I, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    v = dos_builds(I)
    check('V7 un grupo con sus claves y sin contador, como el del informe (ROJO con la r5)',
          '2.98.0.10' in r and v == ['2.98.0.10', '2.98.0.11'], (r, v, del_grupo(I)))
    pon(I, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Debug')
    r = pon(I, 'VerInfo_AutoIncVersion', 'true')
    check('V8 sin platform ni config, nombra los builds que bajarian aunque el de por defecto ya cuente (ROJO con la r5)',
          OTRO in r and 'Win32 Release (2.98.0.3)' in r and 'Win64' not in r[r.find(OTRO):], r)
    r0 = pon(I, 'VerInfo_AutoIncVersion', 'true', platform='Win32', config='Release')
    r = pon(P, 'VerInfo_AutoIncVersion', 'true', platform='Win64', config='Release')
    check('V9 un binario que no lleva la version (una consola recien creada): lo dice; el que la lleva, no (ROJO con la r5)',
          SIN_ELLA in r and SIEMBRA in r0 and SIN_ELLA not in r0, (r, r0))

    # ---- L: una unidad sin proyecto
    suelta = os.path.join(BASE, 'jail', 'suelta')
    call('delphi_create', {'kind': 'unit', 'name': 'USola', 'dir': suelta})
    r = call('delphi_diagnostics', {'path': os.path.join(suelta, 'USola.pas')})
    check('L1 una unidad que ningun proyecto alcanza se niega en diagnostics', mc.es(r, 'SR_LSP_LINT_SIN_AJUSTES_FMT'), r[:300])
finally:
    s.cierra()

mc.fin('fricciones de los informes (1.39)')
