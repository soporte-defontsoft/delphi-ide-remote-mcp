# -*- coding: utf-8 -*-
r"""1.41: cambiarle el nombre a una unidad, y moverla en un proyecto que la nombra sin su 'in'.

Encontrado el 1-ene-2027 con operaciones al azar sobre los ejemplos del IDE. Renombrar una unidad no es una operacion
del servidor desde la 1.23 (un move toca lo que se le nombra), y quien lo pide recibe el camino a mano; el camino no
llevaba a ninguna parte:
  1. delphi_rename_symbol sobre el nombre en su cabecera, donde apunta cualquiera, contestaba LSP-003 ("you are pointing
     at text that is not a symbol") y no RENAME-041, que solo salia desde un uses.
  2. RENAME-041 mandaba a fix-references, que busca el fichero por su NOMBRE: el de una renombrada no lo encuentra, y el
     proyecto se quedaba sin compilar.
  3. fix-references no miraba las unidades que el .dpr o el .dpk nombra sin su 'in' (contains UConsts;): movida una,
     "0 re-pointed, 0 that do not appear", con el proyecto roto.

    R1 rename sobre la cabecera: RENAME-041, con lo que hay que hacer. Nada escrito
    R2 ...y desde el uses de otra unidad, lo mismo
    R3 control: un simbolo de esa unidad se sigue renombrando, y el nombre nuevo ilegal dice lo suyo (RENAME-001, 002)
    P1 los pasos que dice, uno a uno, con un form que no es el principal y otra unidad que la usa: el proyecto compila, el
       .dpr conserva el orden y los CreateForm, y el .dproj lista la nueva y no la vieja
    P2 fix-references, a medio camino: dice que una renombrada no se busca, y que hacer
    F1 un .dpr que nombra una unidad sin su 'in', y la unidad movida a una subcarpeta: fix-references la re-apunta en los
       dos ficheros y el proyecto compila
    F2 ...y en un paquete (.dpk)
    F3 control: otra vez fix-references, 0 cambios y ni un byte
    F4 el .dpr ya arreglado a mano, y el .dproj no: fix-references cambia su entrada, y no anade otra a cada llamada
    F5 control: un proyecto sano con su .dpr en otra carpeta (MainSource src\App.dpr): 0 cambios y ni un byte
    F6 el .dpr bien, el .dproj viejo, y una copia antigua de la unidad en otra carpeta: la del .dpr manda, y el .dpr ni un
       byte (por su nombre daba con la copia y cambiaba el .dpr); F7 la entrada nueva ya en el .dproj: no se pone dos veces
    F8 el .dpr nombra otra unidad de fuera de las raices, con su entrada vieja en el .dproj: fix-references sigue con las
       demas, y contesta lo mismo exista o no ese fichero (GUARD-002 y nada mas, en la r4)
    R4 rename sobre el nombre de un programa: RENAME-055 (save-as), no los pasos de una unidad
       (F4, F5 y R4, del segundo lector de la 1.41: rojas contra la r2; F6, contra la r3)

Rojo contra la 1.40.0: R1, P2, F1 y F2.

Uso:  python tests/python/test_unidad_renombrada_141.py [ruta\DelphiLspMcp.exe]
"""
import os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('unidad_renombrada_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='unidad_renombrada_141', t=200)


def compila(proyecto):
    return mc.como_json(s.call('delphi_build', {'project': proyecto})).get('success') is True


def referencias(dproj):
    return [x for x in re.findall(r'<DCCReference Include="([^"]+)"', mc.lee(dproj)) if x.lower().endswith('.pas')]


try:
    d = os.path.join(JAIL, 'uno')
    dproj, dpr = os.path.join(d, 'App.dproj'), os.path.join(d, 'App.dpr')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': d})
    for k, n in (('form-vcl', 'UFicha'), ('unit', 'UUsa')):
        s.call('delphi_create', {'kind': k, 'name': n, 'dir': d, 'project': dproj})
    s.call('delphi_edit', {'path': os.path.join(d, 'UUsa.pas'), 'adduses': 'UFicha'})
    usa = mc.lee(os.path.join(d, 'UUsa.pas')).splitlines()
    en_uses = next(i for i, l in enumerate(usa) if 'UFicha' in l)
    antes = mc.lee(dpr), mc.lee(dproj), mc.lee(os.path.join(d, 'UFicha.pas'))
    check('(preparacion) el proyecto compila', compila(dproj))
    pide = lambda f, l, c, nuevo, modo='apply': s.call('delphi_rename_symbol', {
        'path': os.path.join(d, f), 'line': l, 'character': c, 'newname': nuevo, 'mode': modo})
    r = pide('UFicha.pas', 0, 7, 'UCliente')
    check('R1 rename sobre la cabecera de la unidad: RENAME-041, con que hacer. ROJO contra 1.40.0',
          mc.es(r, 'SR_RENAME_UNIDAD_FMT') and not mc.es(r, 'SR_REFS_NO_DEFINITION_FMT'), r[:500])
    r = pide('UUsa.pas', en_uses, usa[en_uses].index('UFicha') + 1, 'UCliente')
    check('R2 ...y desde el uses de otra unidad', mc.es(r, 'SR_RENAME_UNIDAD_FMT'), r[:500])
    check('R2 ...sin escribir nada', (mc.lee(dpr), mc.lee(dproj), mc.lee(os.path.join(d, 'UFicha.pas'))) == antes)
    r = pide('UFicha.pas', 0, 7, 'begin')
    r2 = pide('UFicha.pas', 0, 7, '1A')
    check('R3 control: el nombre nuevo ilegal dice lo suyo', mc.es(r, 'SR_RENAME_RESERVED_FMT') and mc.es(r2, 'SR_RENAME_BAD_IDENT_FMT'),
          r[:200] + r2[:200])
    r = pide('App.dpr', 0, 9, 'Otro')
    check('R4 rename sobre el nombre de un programa: RENAME-055, no los pasos de una unidad', mc.es(r, 'SR_RENAME_PROYECTO_FMT')
          and not mc.es(r, 'SR_RENAME_UNIDAD_FMT'), r[:400])
    fuente = mc.lee(os.path.join(d, 'UFicha.pas')).splitlines()
    clase = re.search(r'(\w+) = class\(TForm\)', '\n'.join(fuente)).group(1)
    en = next(i for i, l in enumerate(fuente) if clase + ' = class' in l)
    r = pide('UFicha.pas', en, fuente[en].index(clase) + 1, clase + 'Nueva', 'preview')
    check('R3 control: un simbolo de la unidad se sigue pudiendo renombrar', '"applicable":true' in r.replace(' ', ''), r[:400])

    # P: los pasos de RENAME-041
    for ext in ('.pas', '.dfm'):
        s.call('delphi_move', {'path': os.path.join(d, 'UFicha' + ext), 'dest': os.path.join(d, 'UCliente' + ext)})
    s.call('delphi_edit', {'path': os.path.join(d, 'UCliente.pas'), 'old': 'unit UFicha;', 'new': 'unit UCliente;'})
    r = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
    check('P2 fix-references a medio camino: una renombrada no se busca, y que hacer. ROJO contra 1.40.0',
          mc.es(r, 'SN_ARREGLA_RENOMBRADAS') and 'UFicha.pas' in r, r)
    entrada = next(l for l in mc.lee(dpr).splitlines() if 'UFicha.pas' in l)
    s.call('delphi_edit', {'path': dpr, 'old': entrada, 'new': entrada.replace('UFicha in', 'UCliente in').replace('UFicha.pas', 'UCliente.pas')})
    s.call('delphi_config', {'command': 'add-unit', 'project': dproj, 'path': os.path.join(d, 'UCliente.pas')})
    s.call('delphi_config', {'command': 'remove-unit', 'project': dproj, 'path': os.path.join(d, 'UFicha.pas')})
    s.call('delphi_edit', {'path': os.path.join(d, 'UUsa.pas'), 'old': usa[en_uses], 'new': usa[en_uses].replace('UFicha', 'UCliente')})
    check('P1 los pasos que dice RENAME-041: el proyecto compila', compila(dproj))
    check('P1 ...el .dpr, como estaba con el nombre nuevo (orden y CreateForm)',
          mc.lee(dpr) == antes[0].replace('UFicha in', 'UCliente in').replace('UFicha.pas', 'UCliente.pas'), mc.lee(dpr))
    check('P1 ...y el .dproj lista la nueva y no la vieja', 'UCliente.pas' in referencias(dproj) and 'UFicha.pas' not in referencias(dproj),
          str(referencias(dproj)))

    for letra, clase_p, ext, fuente_p in (('F1', 'project-vcl', '.dpr', 'un .dpr'), ('F2', 'project-package', '.dpk', 'un .dpk')):
        d = os.path.join(JAIL, letra)
        s.call('delphi_create', {'kind': clase_p, 'name': 'Pro' + letra, 'dir': d})
        dproj, prin = os.path.join(d, 'Pro%s.dproj' % letra), os.path.join(d, 'Pro' + letra + ext)
        un = 'UConsts' + letra   # dos ficheros con el mismo nombre en el workspace no se adivinan
        s.call('delphi_create', {'kind': 'unit', 'name': un, 'dir': d, 'project': dproj})
        s.call('delphi_edit', {'path': prin, 'atline': next(i for i, l in enumerate(mc.lee(prin).splitlines(), 1) if un + '.pas' in l),
                               'fragment': "%s in '%s.pas'" % (un, un), 'new': un})
        sin_in = un + ' in' not in mc.lee(prin) and compila(dproj)
        s.call('delphi_move', {'path': os.path.join(d, un + '.pas'), 'dest': os.path.join(d, 'comun', un + '.pas')})
        r = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
        check("%s %s que nombra la unidad sin su 'in', y ella movida: re-apuntada en los dos ficheros, y compila. ROJO contra 1.40.0"
              % (letra, fuente_p), sin_in and "%s in 'comun\\%s.pas'" % (un, un) in mc.lee(prin)
              and 'comun\\%s.pas' % un in referencias(dproj) and un + '.pas' not in referencias(dproj) and compila(dproj),
              '%s | %s | %s' % (sin_in, r[:400], referencias(dproj)))
        foto = mc.lee(prin), mc.lee(dproj)
        r = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
        check('F3 control: otra vez, nada que hacer y ni un byte (%s)' % ext, (mc.lee(prin), mc.lee(dproj)) == foto and ': 0 re-pointed, 0 that' in r, r)
    d = os.path.join(JAIL, 'F4')
    dproj, prin = os.path.join(d, 'ProF4.dproj'), os.path.join(d, 'ProF4.dpr')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'ProF4', 'dir': d})
    s.call('delphi_create', {'kind': 'unit', 'name': 'UConstsF4', 'dir': d, 'project': dproj})
    s.call('delphi_move', {'path': os.path.join(d, 'UConstsF4.pas'), 'dest': os.path.join(d, 'sub', 'UConstsF4.pas')})
    linea = next(l for l in mc.lee(prin).splitlines() if 'UConstsF4.pas' in l)
    s.call('delphi_edit', {'path': prin, 'old': linea, 'new': linea.replace("'UConstsF4.pas'", "'sub\\UConstsF4.pas'")})
    r = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
    suyas = [x for x in referencias(dproj) if 'UConstsF4' in x]
    r2 = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
    check('F4 el .dpr arreglado a mano y el .dproj no: su entrada pasa a la nueva, una sola, y la segunda vez nada que hacer',
          suyas == ['sub\\UConstsF4.pas'] and ': 0 re-pointed, 0 that' in r2 and compila(dproj), '%s | %s | %s' % (suyas, r[:300], r2[:200]))

    d = os.path.join(JAIL, 'F6')
    dproj, prin = os.path.join(d, 'ProF6.dproj'), os.path.join(d, 'ProF6.dpr')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'ProF6', 'dir': d})
    s.call('delphi_create', {'kind': 'unit', 'name': 'UConstsF6', 'dir': d, 'project': dproj})
    for que, dest in ((True, 'viejo'), (False, 'bueno')):
        s.call('delphi_move', {'path': os.path.join(d, 'UConstsF6.pas'), 'dest': os.path.join(d, dest, 'UConstsF6.pas'), 'copy': que})
    linea = next(l for l in mc.lee(prin).splitlines() if 'UConstsF6.pas' in l)
    s.call('delphi_edit', {'path': prin, 'old': linea, 'new': linea.replace("'UConstsF6.pas'", "'bueno\\UConstsF6.pas'")})
    foto = mc.lee(prin)
    r = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
    suyas = [x for x in referencias(dproj) if 'UConstsF6' in x]
    check('F6 el .dpr bien y una copia vieja en otra carpeta: el .dproj a la del .dpr, y el .dpr ni un byte', suyas == ['bueno\\UConstsF6.pas']
          and mc.lee(prin) == foto and compila(dproj), '%s | %s' % (suyas, r[:400]))
    mc.escribe_bytes(prin, foto.replace("'bueno\\UConstsF6.pas'", "'UConstsF6.pas'").encode('utf-8-sig'))
    os.remove(os.path.join(d, 'viejo', 'UConstsF6.pas'))
    r = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
    suyas = [x for x in referencias(dproj) if 'UConstsF6' in x]
    check('F7 la entrada nueva ya en el .dproj y el .dpr viejo: el .dpr, arreglado, y una sola', suyas == ['bueno\\UConstsF6.pas']
          and "'bueno\\UConstsF6.pas'" in mc.lee(prin) and compila(dproj), '%s | %s' % (suyas, r[:400]))

    d = os.path.join(JAIL, 'F8')
    dproj, prin = os.path.join(d, 'ProF8.dproj'), os.path.join(d, 'ProF8.dpr')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'ProF8', 'dir': d})
    for un in ('UFueraF8', 'UMovidaF8'):
        s.call('delphi_create', {'kind': 'unit', 'name': un, 'dir': d, 'project': dproj})
    os.makedirs(os.path.join(BASE, 'fuera'))
    os.replace(os.path.join(d, 'UFueraF8.pas'), os.path.join(BASE, 'fuera', 'UFueraF8.pas'))
    os.makedirs(os.path.join(d, 'sub'))
    os.replace(os.path.join(d, 'UMovidaF8.pas'), os.path.join(d, 'sub', 'UMovidaF8.pas'))
    mc.escribe_bytes(prin, open(prin, 'rb').read().replace(b"'UFueraF8.pas'", b"'..\\..\\fuera\\UFueraF8.pas'"))
    foto, dichos = (mc.lee(prin), mc.lee(dproj)), []
    for existe in (True, False):
        mc.escribe_bytes(prin, foto[0].encode('utf-8-sig'))
        mc.escribe_bytes(dproj, foto[1].encode('utf-8-sig'))
        if not existe:
            os.remove(os.path.join(BASE, 'fuera', 'UFueraF8.pas'))
        dichos.append(s.call('delphi_config', {'command': 'fix-references', 'project': dproj}))
    check('F8 una unidad de fuera de las raices: las demas, re-apuntadas, y la misma respuesta exista o no', dichos[0] == dichos[1]
          and ': 1 re-pointed' in dichos[0] and 'sub\\UMovidaF8.pas' in referencias(dproj) and 'UFueraF8' not in dichos[0], ' | '.join(x[:300] for x in dichos))

    d = os.path.join(JAIL, 'F5')
    dproj, prin = os.path.join(d, 'ProF5.dproj'), os.path.join(d, 'src', 'ProF5.dpr')
    s.call('delphi_create', {'kind': 'project-console', 'name': 'ProF5', 'dir': d})
    s.call('delphi_create', {'kind': 'unit', 'name': 'UConstsF5', 'dir': d, 'project': dproj})
    os.makedirs(os.path.join(d, 'src'))
    for f in ('ProF5.dpr', 'UConstsF5.pas'):
        os.replace(os.path.join(d, f), os.path.join(d, 'src', f))
    mc.escribe_bytes(prin, open(prin, 'rb').read().replace(b"UConstsF5 in 'UConstsF5.pas'", b'UConstsF5'))
    x = open(dproj, 'rb').read().replace(b'<MainSource>ProF5.dpr</MainSource>', b'<MainSource>src\\ProF5.dpr</MainSource>')
    mc.escribe_bytes(dproj, x.replace(b'Include="UConstsF5.pas"', b'Include="src\\UConstsF5.pas"'))
    foto = mc.lee(prin), mc.lee(dproj)
    r = s.call('delphi_config', {'command': 'fix-references', 'project': dproj})
    check('F5 control: el .dpr en otra carpeta y todo en su sitio: nada que hacer, y ni un byte', foto == (mc.lee(prin), mc.lee(dproj))
          and 'src\\UConstsF5.pas' in foto[1] and ': 0 re-pointed, 0 that' in r, r[:400])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('unidad renombrada 1.41')
