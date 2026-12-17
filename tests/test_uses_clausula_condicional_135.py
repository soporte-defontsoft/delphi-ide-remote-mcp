# -*- coding: utf-8 -*-
"""Z2#2 de la revision de la 1.35: un uses ENTERO dentro de un condicional no es un uses de todas las configuraciones.

Medido el 17-dic-2026 en el sandbox, contra produccion: una unidad con
`{$IFDEF MSWINDOWS} uses System.Classes; {$ENDIF}` en la implementacion; `delphi_edit adduses System.SysUtils`
la escribio DENTRO del condicional y contesto ADDED: en Linux o Android la unidad no estaria. El lector de la
clausula (FindUses) veia las ramas de DENTRO (USES-001) y los condicionales de una entrada (USES-027), no el que
abre la clausula entera. Ahora lo dice (TUsesClause.EnCondicional): anadir, USES-028; una que ya esta en ella esta
solo en ese condicional, USES-027. Renombrar o quitar una entrada no cambia en que configuraciones esta: sigue.

  C1 adduses a la implementacion con su uses entero bajo {$IFDEF MSWINDOWS}: USES-028 y el fichero sin tocar
     (ROJO contra la 1.34: ADDED dentro del condicional)
  C2 adduses de una unidad que esa clausula ya lleva: USES-027 y sin tocar (ROJO: "ya estaba")
  C3 guarda: removeuses de una de sus entradas sigue (REMOVED), y la otra se queda dentro del condicional
  C4 guarda: adduses a la interfaz, sin uses: lo estrena, como siempre
  C5 guarda: a la implementacion, una que la interfaz lleva sin condicional: USES-009, como siempre
  C6 adduses a la implementacion de una que la INTERFAZ lleva en un uses entero bajo condicional: USES-027
     nombrando la interfaz, sin tocar (ROJO: USES-009 "ya esta en la interfaz")
  C7-C9 (L12 de la revision 3 de la 1.35: USES-028 solo lo preguntaba adduses de una unidad) adduses a un .dpr,
     add-unit a un proyecto y add-requires a un paquete, con su clausula entera bajo {$IFDEF}: USES-028 y nada
     tocado (ROJO contra el build anterior: escribian dentro del condicional); su texto nombra la clausula por su
     palabra ("the uses clause", "the requires clause": decia "the uses uses", 4D4 de la ronda 4)
  C10-C12 (4L de la ronda 4) una unidad que esa clausula ya lleva, pedida otra vez por adduses al .dpr, add-unit y
     add-requires: USES-027 (solo esta en un condicional) y nada tocado (ROJO: "ya estaba")
  C13 (ronda 5) un requires NORMAL con una entrada dentro de su {$IFDEF}: add-requires de ella, USES-027 y nada
     tocado (ROJO: "ya estaba")

Uso:  python tests/test_uses_clausula_condicional_135.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('uses_clausula_condicional_135')
atexit.register(mc.borra, BASE)  # tambien si algo lanza a mitad
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
RAIZ = os.path.join(BASE, 'raiz')
os.makedirs(RAIZ)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ}), nombre='uses-clausula-condicional', t=300)
call = srv.call
IFDEF = b'{$IFDEF MSWINDOWS}\r\nuses\r\n  System.Classes, System.Types;\r\n{$ENDIF}\r\n'


def unidad(nombre, seccion):
    r = call('delphi_create', {'kind': 'unit', 'name': nombre, 'dir': RAIZ})
    pas = os.path.join(RAIZ, nombre + '.pas')
    t = open(pas, 'rb').read()
    n = t.replace(seccion + b'\r\n', seccion + b'\r\n\r\n' + IFDEF, 1)
    open(pas, 'wb').write(n)
    return pas, not mc.fallo(r) and n != t and IFDEF in n, r[:200]


try:
    pas, ok, info = unidad('UCondImpl', b'implementation')
    check('preparacion: la implementacion con su uses entero bajo {$IFDEF MSWINDOWS}', ok, info)

    antes = open(pas, 'rb').read()
    r = call('delphi_edit', {'path': pas, 'adduses': 'System.SysUtils', 'section': 'implementation'})
    check('C1 adduses a un uses entero bajo condicional: USES-028 y el fichero sin tocar (ROJO contra la 1.34: '
          'ADDED dentro del condicional)',
          mc.rechazado(r) and mc.es(r, 'SR_USES_CLAUSULA_EN_CONDICIONAL_FMT') and 'System.SysUtils' in r
          and open(pas, 'rb').read() == antes, r[:400])

    r = call('delphi_edit', {'path': pas, 'adduses': 'System.Classes', 'section': 'implementation'})
    check('C2 adduses de una que esa clausula ya lleva: USES-027 y sin tocar (ROJO: "ya estaba")',
          mc.rechazado(r) and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and open(pas, 'rb').read() == antes, r[:400])

    # las guardas, en una unidad suya: contra la 1.34 C1 escribio en la de arriba, y una guarda tiene que pasar
    # en los dos builds (lo que ya funcionaba)
    pas, ok, info = unidad('UCondGuarda', b'implementation')
    check('preparacion de las guardas: otra unidad igual', ok, info)
    r = call('delphi_edit', {'path': pas, 'removeuses': 'System.Types', 'section': 'implementation'})
    t = open(pas, 'rb').read()
    check('C3 guarda: removeuses de una de sus entradas sigue, y la otra se queda dentro del condicional',
          not mc.rechazado(r) and b'System.Types' not in t and b'{$IFDEF MSWINDOWS}\r\nuses\r\n  System.Classes;'
          in t and b'{$ENDIF}' in t, (r[:300], t[-300:]))

    r = call('delphi_edit', {'path': pas, 'adduses': 'System.SysUtils', 'section': 'interface'})
    t = open(pas, 'rb').read()
    check('C4 guarda: adduses a la interfaz, sin uses: la estrena, como siempre',
          not mc.rechazado(r) and t.index(b'System.SysUtils') < t.index(b'implementation'), (r[:300], t[:300]))

    antes = open(pas, 'rb').read()
    r = call('delphi_edit', {'path': pas, 'adduses': 'System.SysUtils', 'section': 'implementation'})
    check('C5 guarda: a la implementacion, una que la interfaz lleva sin condicional: USES-009, como siempre',
          mc.es(r, 'SN_ADDUSES_PRESENT_OTHER_FMT') and not mc.es(r, 'SR_USES_CLAUSULA_EN_CONDICIONAL_FMT')
          and open(pas, 'rb').read() == antes, r[:400])

    pas2, ok, info = unidad('UCondIntf', b'interface')
    check('preparacion C6: la interfaz con su uses entero bajo {$IFDEF MSWINDOWS}', ok, info)
    antes = open(pas2, 'rb').read()
    r = call('delphi_edit', {'path': pas2, 'adduses': 'System.Classes'})
    check('C6 adduses a la implementacion de una que la interfaz lleva en un uses entero bajo condicional: USES-027 '
          'nombrando la interfaz, sin tocar (ROJO: USES-009 "ya esta en la interfaz")',
          mc.rechazado(r) and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and 'interface uses' in r
          and open(pas2, 'rb').read() == antes, r[:400])

    # C7, C8: un programa con su uses entero bajo condicional
    PD = os.path.join(RAIZ, 'prog')
    r = call('delphi_create', {'kind': 'project-console', 'name': 'RCond', 'dir': PD})
    dpr, dproj = os.path.join(PD, 'RCond.dpr'), os.path.join(PD, 'RCond.dproj')
    t = open(dpr, 'rb').read()
    n = re.sub(rb'uses\r\n(.*?;)\r\n', rb'{$IFDEF MSWINDOWS}\r\nuses\r\n\1\r\n{$ENDIF}\r\n', t, count=1, flags=re.S)
    open(dpr, 'wb').write(n)
    call('delphi_create', {'kind': 'unit', 'name': 'UNueva', 'dir': PD})
    check('preparacion C7-C8: un programa con su uses entero bajo {$IFDEF MSWINDOWS} y una unidad suya',
          not mc.fallo(r) and n != t and b'{$IFDEF MSWINDOWS}\r\nuses' in n
          and os.path.exists(os.path.join(PD, 'UNueva.pas')), r[:200])
    antes, antes_dproj = open(dpr, 'rb').read(), open(dproj, 'rb').read()
    r = call('delphi_edit', {'path': dpr, 'adduses': 'System.Classes'})
    check('C7 adduses a un .dpr con su uses entero bajo condicional: USES-028 y sin tocar (ROJO: dentro)',
          mc.rechazado(r) and mc.es(r, 'SR_USES_CLAUSULA_EN_CONDICIONAL_FMT') and open(dpr, 'rb').read() == antes
          and 'The uses clause of RCond.dpr' in r and 'uses uses' not in r, r[:400])
    r = call('delphi_edit', {'path': dpr, 'adduses': 'System.SysUtils'})
    check('C10 adduses al .dpr de una unidad que ya lleva su uses bajo condicional: USES-027 y sin tocar (ROJO: '
          '"ya estaba")', mc.rechazado(r) and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and 'System.SysUtils' in r
          and open(dpr, 'rb').read() == antes, r[:400])
    r = call('delphi_config', {'command': 'add-unit', 'project': dproj, 'path': os.path.join(PD, 'UNueva.pas')})
    check('C8 add-unit a ese proyecto: USES-028, ni el .dpr ni el .dproj tocados (ROJO: dentro)',
          mc.rechazado(r) and mc.es(r, 'SR_USES_CLAUSULA_EN_CONDICIONAL_FMT') and open(dpr, 'rb').read() == antes
          and open(dproj, 'rb').read() == antes_dproj and 'The uses clause of' in r, r[:400])
    # C11: la unidad ya en esa clausula (dentro del condicional), pedida otra vez por add-unit
    t = open(dpr, 'rb').read()
    n = t.replace(b'System.SysUtils;', b"System.SysUtils,\r\n  UNueva in 'UNueva.pas';", 1)
    open(dpr, 'wb').write(n)
    antes, antes_dproj = open(dpr, 'rb').read(), open(dproj, 'rb').read()
    r = call('delphi_config', {'command': 'add-unit', 'project': dproj, 'path': os.path.join(PD, 'UNueva.pas')})
    check('C11 add-unit de una unidad que el uses lleva solo bajo condicional: USES-027, nada tocado (ROJO: "ya '
          'estaba")', n != t and mc.rechazado(r) and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and 'UNueva' in r
          and open(dpr, 'rb').read() == antes and open(dproj, 'rb').read() == antes_dproj, r[:400])

    # C9: un paquete con su requires entero bajo condicional
    KD = os.path.join(RAIZ, 'paq')
    r = call('delphi_create', {'kind': 'project-package', 'name': 'RPaq', 'dir': KD})
    dpk = os.path.join(KD, 'RPaq.dpk')
    t = open(dpk, 'rb').read()
    n = re.sub(rb'requires\r\n(.*?;)\r\n', rb'{$IFDEF MSWINDOWS}\r\nrequires\r\n\1\r\n{$ENDIF}\r\n', t, count=1,
               flags=re.S)
    open(dpk, 'wb').write(n)
    check('preparacion C9: un paquete con su requires entero bajo {$IFDEF MSWINDOWS}',
          not mc.fallo(r) and n != t and b'{$IFDEF MSWINDOWS}\r\nrequires' in n, (r[:200], t[:300]))
    antes = open(dpk, 'rb').read()
    r = call('delphi_config', {'command': 'add-requires', 'project': dpk, 'requires': 'vcl'})
    check('C9 add-requires a ese paquete: USES-028 y sin tocar (ROJO: dentro)',
          mc.rechazado(r) and mc.es(r, 'SR_USES_CLAUSULA_EN_CONDICIONAL_FMT') and open(dpk, 'rb').read() == antes
          and 'The requires clause of RPaq.dpk' in r and 'requires uses' not in r, r[:400])
    r = call('delphi_config', {'command': 'add-requires', 'project': dpk, 'requires': 'rtl'})
    check('C12 add-requires de uno que el requires lleva solo bajo condicional: USES-027 y sin tocar (ROJO: "ya '
          'estaba")', b'rtl' in antes and mc.rechazado(r) and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT')
          and open(dpk, 'rb').read() == antes, r[:400])

    # C13: un requires normal con UNA entrada dentro de su condicional
    KD2 = os.path.join(RAIZ, 'paq2')
    r = call('delphi_create', {'kind': 'project-package', 'name': 'RPaq2', 'dir': KD2})
    dpk2 = os.path.join(KD2, 'RPaq2.dpk')
    t = open(dpk2, 'rb').read()
    n = re.sub(rb'requires\r\n\s*rtl;', rb'requires\r\n  rtl{$IFDEF MSWINDOWS},\r\n  vcl{$ENDIF};', t, count=1)
    open(dpk2, 'wb').write(n)
    antes = open(dpk2, 'rb').read()
    r = call('delphi_config', {'command': 'add-requires', 'project': dpk2, 'requires': 'vcl'})
    check('C13 add-requires de uno que un requires normal lleva solo dentro de su {$IFDEF}: USES-027 y sin tocar '
          '(ROJO: "ya estaba")', n != t and b'vcl{$ENDIF}' in n and mc.rechazado(r)
          and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and open(dpk2, 'rb').read() == antes, (r[:400], t[:300]))
finally:
    srv.cierra()

mc.fin('un uses entero dentro de un condicional no es de todas las configuraciones (Z2#2, 1.35)')
