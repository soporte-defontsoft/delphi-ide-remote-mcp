# -*- coding: utf-8 -*-
"""1.38, la lista de cierre (LC5): respuestas falsas que estaban apuntadas "para cuando se vieran" (David, 23-dic-2026:
"tenemos que dejar la 1.38 ya libres de agujeros conocidos y de cosas conocidas"). Las que no necesitan el disenador:

  U1 adduses de una unidad que esta en TODAS las ramas de un condicional: ya estaba, y el fichero sin tocar (ROJO: USES-027
     "en unas compilaciones y en otras no"); con {$ELSEIF} y anidado, lo mismo
  U2 la que falta en una rama, o en un condicional sin {$ELSE}: USES-027, como siempre
  U3 una dentro de un condicional, con su nombre antes en un comentario: USES-027 (ROJO: "ya estaba", el nombre se buscaba
     en el texto y el primero era el del comentario); y con el simbolo del condicional llamado como ella
  U4 los textos: con dos unidades concuerdan, y USES-028 no manda a una rama que no hay
  U5 (LC7) una entrada con una unidad por rama, sin coma ({$IFDEF X} A {$ELSE} B {$ENDIF}; la llevan EurekaLog, FMX.Maps y
     DUnitX): un .dpr con ella se compila (ROJO: USES-026, "arregla esa linea"), view units ensena las dos, la de otra rama
     que esta FUERA de lo que se puede leer se niega igual, y lo que no son dos unidades sigue siendo USES-026
  U6 ...y anadir una unidad a esa clausula: USES-029, que dice que la linea esta bien, y nada escrito
  M1 una minuscula acentuada pegada a un cierre de comillas, unos puntos suspensivos o un signo de abrir: sin aviso de
     acentos rotos (ROJO: EDIT-083 en espanol correcto)
  M2 lo roto de verdad, con dos, tres y cuatro bytes, y la comilla de cerrar que perdio su tercer byte: el aviso
  S1 delphi_config view de un proyecto que declara un SDK que no hay: dicho, tambien en Win64 (ROJO: sdkSource=project)
  S2 ...y uno que si, en otra caja: el nombre que manda el build (con un SDK de Linux64 en la maquina)

Uso:  python tests/test_vigilados_138.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('vigilados_138')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
atexit.register(mc.borra, BASE)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='vigilados-138', t=300)


def unidad(nombre, usa):
    f = os.path.join(JAIL, nombre + '.pas')
    mc.escribe_bytes(f, ('unit %s;\r\n\r\ninterface\r\n\r\n%s\r\n\r\nimplementation\r\n\r\nend.\r\n' % (nombre, usa)).encode())
    return f


def pide(f, unidades):
    antes = open(f, 'rb').read()
    r = s.call('delphi_edit', {'path': f, 'adduses': unidades, 'section': 'interface'})
    return r, open(f, 'rb').read() == antes


try:
    # ---------------------------------------------------------------------------------- USES
    DOS = unidad('UDos', 'uses\r\n  System.SysUtils{$IFDEF DEBUG}, System.Math{$ELSE}, System.StrUtils, System.Math{$ENDIF};')
    r, igual = pide(DOS, 'System.Math')
    check('U1 una unidad en las DOS ramas: ya estaba, y sin tocar (ROJO: USES-027)', not mc.rechazado(r) and igual
          and not mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT'), r[:400])
    TRES = unidad('UTres', 'uses\r\n  System.SysUtils{$IF defined(A)}{$IFDEF B}, System.Math{$ELSE}, System.Math{$ENDIF}'
                  '{$ELSEIF defined(C)}, System.Math{$ELSE}, System.Math, System.Types{$IFEND};')
    r, igual = pide(TRES, 'System.Math')
    check('U1 ...con {$ELSEIF} y otro condicional dentro de una rama', not mc.rechazado(r) and igual
          and not mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT'), r[:400])
    r, igual = pide(DOS, 'System.StrUtils')
    check('U2 la que falta en una rama: USES-027 y sin tocar', mc.rechazado(r) and igual
          and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT'), r[:400])
    SIN = unidad('USin', 'uses\r\n  System.SysUtils{$IFDEF A}, System.Math{$ELSEIF defined(B)}, System.Math{$ENDIF};')
    r, igual = pide(SIN, 'System.Math')
    check('U2 ...en todas las ramas de uno sin {$ELSE}: USES-027', mc.rechazado(r) and igual
          and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT'), r[:400])
    FAST = unidad('UFast', 'uses\r\n  {$IFDEF FastMM4} FastMM4, {$ENDIF} {$IFDEF Otra} System.Types, {$ENDIF} System.SysUtils;')
    r, igual = pide(FAST, 'FastMM4')
    check('U3 el simbolo del condicional se llama como la unidad: USES-027', mc.rechazado(r) and igual
          and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT'), r[:400])
    COM = unidad('UCom', 'uses\r\n  { FastMM4 va la primera } {$IFDEF Memoria} FastMM4, {$ENDIF} System.SysUtils;')
    r, igual = pide(COM, 'FastMM4')
    check('U3 ...y con su nombre antes, en un comentario (ROJO: "ya estaba")', mc.rechazado(r) and igual
          and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT'), r[:400])
    r, igual = pide(FAST, 'FastMM4;System.Types')
    check('U4 con dos unidades el texto concuerda, y nombra las dos', mc.rechazado(r) and igual and 'FastMM4, System.Types' in r
          and ' is in the ' not in r and 'Each is' in r, r[:500])
    TODA = unidad('UToda', '{$IFDEF MSWINDOWS}\r\nuses\r\n  System.SysUtils;\r\n{$ENDIF}')
    r, igual = pide(TODA, 'System.Math')
    check('U4 USES-028: a la otra rama, solo si la hay', mc.rechazado(r) and igual
          and mc.es(r, 'SR_USES_CLAUSULA_EN_CONDICIONAL_FMT') and 'if that has an {$ELSE}' in r, r[:500])

    d = os.path.join(JAIL, 'Consola')
    r = s.call('delphi_create', {'kind': 'project-console', 'name': 'App', 'dir': d})
    check('fixture: un proyecto de consola', not mc.fallo(r), r[:300])
    dpr, dproj = os.path.join(d, 'App.dpr'), os.path.join(d, 'App.dproj')
    de_antes = open(dpr, encoding='utf-8-sig').read()
    for u in ('UNueva', 'UVieja'):
        mc.escribe_bytes(os.path.join(d, u + '.pas'), ('unit %s;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n' % u).encode())

    def compila(usa):
        nuevo = de_antes.replace('System.SysUtils', usa, 1)
        check('fixture: el .dpr con %s' % usa[:40], nuevo != de_antes)
        mc.escribe_bytes(dpr, nuevo.encode())
        r = s.call('delphi_build', {'project': dproj, 'config': 'Debug'}, t=300)
        return r, (mc.como_json(r) or {}).get('success') is True

    r, bien = compila('{$IFDEF VIEJO} SysUtils {$ELSE} System.SysUtils {$ENDIF}')
    check('U5 un .dpr con una unidad por rama en la misma entrada: compila (ROJO: USES-026)', bien, r[:400])
    r, bien = compila("{$IFDEF VIEJO} UVieja in 'UVieja.pas' {$ELSE} UNueva in 'UNueva.pas' {$ENDIF}, System.SysUtils")
    v = s.call('delphi_config', {'project': dproj, 'command': 'view', 'section': 'units'})
    check('U5 ...con su in cada una: compila, y view units ensena las dos (ROJO: la primera)', bien and
          [u.get('unit') for u in (mc.como_json(v) or {}).get('units') or []] == ['UVieja', 'UNueva'], (r[:300], v[:400]))
    r, bien = compila("{$IFDEF VIEJO} UNueva in 'UNueva.pas' {$ELSE} UVieja in '..\\..\\..\\fuera\\UVieja.pas' {$ENDIF}, System.SysUtils")
    check('U5 ...la de la segunda rama, FUERA: no se compila (BUILD-061)', not bien and mc.es(r, 'SR_BUILD_IN_FUERA_FMT'), r[:400])
    r, bien = compila("UNueva {$IFDEF VIEJO} in '..\\..\\..\\fuera\\UVieja.pas' {$ENDIF}, System.SysUtils")
    check('U5 control: un in partido por el condicional no son dos unidades: USES-026', not bien
          and mc.es(r, 'SR_USES_ENTRADA_ILEGIBLE_FMT'), r[:400])
    RAMA = unidad('URama', 'uses\r\n  {$IFDEF NS} Vcl.Graphics {$ELSE} Graphics {$ENDIF}, System.SysUtils;')
    r, igual = pide(RAMA, 'System.Math')
    check('U6 anadir a esa clausula: USES-029, que la linea esta bien, y sin tocar (ROJO: USES-026)', mc.rechazado(r) and igual
          and mc.es(r, 'SR_USES_ENTRADA_EN_RAMAS_FMT') and 'Vcl.Graphics {$ELSE} Graphics' in r, r[:500])

    # ---------------------------------------------------------------------------------- EDIT-083
    F = os.path.join(JAIL, 'UTexto.pas')

    def avisa(texto):
        mc.escribe_bytes(F, "unit UTexto;\r\n\r\ninterface\r\n\r\nconst\r\n  A = 'Ca\u00f1a';\r\n\r\nimplementation\r\n\r\nend.\r\n"
                         .encode('utf-8-sig'))
        r = s.call('delphi_edit', {'path': F, 'old': "  A = 'Ca\u00f1a';", 'new': "  A = '%s';" % texto})
        check('fixture: escrito %s' % ascii(texto), not mc.rechazado(r) and texto in open(F, encoding='utf-8-sig').read(), r[:300])
        return mc.es(r, 'SN_EDIT_FIRMA_MOJIBAKE_NUEVO')

    for que, texto in (('comillas latinas', '\u00abas\u00ed\u00bb'), ('comillas tipograficas', '\u201cest\u00e1\u201d'),
                       ('puntos suspensivos', '\u00bfqu\u00e9\u2026'), ('un signo de abrir', 'est\u00e1\u00a1ya!'),
                       ('una raya', 's\u00ed\u2014dijo'), ('una comilla simple', '\u2018as\u00ed\u2019')):
        check('M1 minuscula acentuada junto a %s: sin aviso (ROJO: EDIT-083)' % que, not avisa(texto), ascii(texto))
    for que, bueno, perdido in (('dos bytes', 'gesti\u00f3n', ''), ('tres', '\u201chola', ''), ('cuatro', '\U0001F600', ''),
                                ('la comilla de cerrar, sin su tercer byte', 'fin\u201d', '\u009d')):
        # leido como lo lee quien lo rompe: en 1252, y el byte que esa pagina no tiene, perdido
        roto = ''.join(bytes([b]).decode('cp1252', 'replace').replace('\ufffd', '\u009d') for b in bueno.encode('utf-8'))
        if perdido:
            roto = roto.replace(perdido, '')
        check('M2 roto de verdad (%s): el aviso' % que, avisa(roto), ascii(roto))

    # ---------------------------------------------------------------------------------- SDK
    d = os.path.join(JAIL, 'App')
    r = s.call('delphi_create', {'kind': 'project-fmx', 'name': 'App', 'dir': d})
    check('fixture: un proyecto FMX', not mc.fallo(r), r[:300])
    dproj = os.path.join(d, 'App.dproj')
    limpio = open(dproj, encoding='utf-8-sig').read()

    def plataforma(nombre, sdk=None):
        xml = limpio
        if sdk:
            # en un grupo de su plataforma, delante del primer ItemGroup
            xml = xml.replace('<ItemGroup>', '<PropertyGroup Condition="\'$(Platform)\'==\'%s\'"><PlatformSDK>%s</PlatformSDK>'
                              '</PropertyGroup>\n    <ItemGroup>' % (nombre, sdk), 1)
        mc.escribe_bytes(dproj, b'\xef\xbb\xbf' + xml.encode('utf-8'))
        r = s.call('delphi_config', {'project': dproj, 'command': 'view', 'section': 'platforms'})
        return {p['name']: p for p in (mc.como_json(r) or {}).get('platforms') or []}.get(nombre, {}), r

    r = s.call('delphi_config', {'project': dproj, 'command': 'add-platform', 'platform': 'Linux64'})
    limpio = open(dproj, encoding='utf-8-sig').read()
    p, r = plataforma('Linux64')
    check('fixture: Linux64 en el proyecto, sin SDK declarado', p and p.get('sdkSource') != 'project', r[:600])
    suyo = p.get('sdk') or ''
    p, r = plataforma('Linux64', 'NoExiste.sdk')
    check('S1 Linux64 con un SDK que no hay: dicho (ROJO: project)', p.get('sdk') == 'NoExiste.sdk'
          and p.get('sdkSource') == 'project-not-installed' and 'project-not-installed (' in r, p)
    p, r = plataforma('Win64', 'NoExiste.sdk')
    check('S1 ...y Win64, que el build tambien niega (ROJO: no salia)', p.get('sdk') == 'NoExiste.sdk'
          and p.get('sdkSource') == 'project-not-installed', p)
    p, r = plataforma('Win64')
    check('S1 control: Win64 sin declarar ninguno, sin campo', p and 'sdk' not in p and 'sdkSource' not in p, p)
    if suyo:
        p, r = plataforma('Linux64', suyo.swapcase())
        check('S2 uno que si hay, en otra caja: el nombre que manda el build (ROJO: el texto del .dproj)',
              p.get('sdk') == suyo and p.get('sdkSource') == 'project', (suyo, p))
    else:
        print('  NOTA S2: esta maquina no tiene un SDK de Linux64 que elegir')
finally:
    s.cierra()
mc.fin('1.38: respuestas falsas en vigilancia')
