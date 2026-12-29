# -*- coding: utf-8 -*-
"""LA matriz del motor: cada aparicion de cada nombre de formas_pascal.py, preguntada a las tools (1.38, 24-dic-2026).

David: "si no, estamos tapando parches, prueba sobre prueba". Los fallos de definition, references y rename se iban
arreglando por la forma que los enseno; esta los mide todos a la vez contra una verdad que comprobo el compilador. Medido
con el motor a pelo (sin el servidor): da la LINEA y nunca la columna; su peticion declaration contesta la rutina que contiene
la posicion, salvo en una cabecera; calla en la declaracion de ciertas formas, y desde otra aparicion la senala; y no mira la
visibilidad (un campo privado tapa a la variable de la unidad que se llama igual).

  M0 en FRIO: con el servidor recien arrancado, la primera llamada de todas. El motor contesta un error (-32603) o null
     mientras abre el proyecto, y hay que esperarlo (ROJA contra una compilacion de esta misma version, el 24-dic-2026:
     se rendia al error, y ninguna medida en caliente lo veia)
  M1 delphi_definition (sin kind y con declaration) en cada aparicion: el simbolo de esa posicion, con su nombre y su columna.
     Ninguna respuesta falsa; donde el motor no contesta nunca, SIN_RESPUESTA, y ninguna mas (la lista solo encoge)
  M2 delphi_references desde cada declaracion: ninguna confirmada que sea de otro simbolo, y lo que falte, en unverified
  M3 delphi_rename_symbol (vista previa) desde cada declaracion: si se deja, cambia justo sus apariciones
  M4 delphi_hover en cada aparicion: la linea que dice es una donde ESE nombre se declara. El motor describe la
     declaracion que senala su definicion, y donde esa definicion se corrige (el segundo on E: de un except, un
     parametro que se llama como un campo) describia la de otro, con su tipo (revisor de la 1.38: ROJA sin el arreglo)

Uso:  python tests/python/test_matriz_del_motor_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import shutil
import formas_pascal as formas
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('matriz_motor_138')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
D = os.path.join(JAIL, 'p')
RUTINA = ('function ', 'procedure ', 'constructor ', 'operator ')
# los simbolos de los que el motor no da la definicion en alguna aparicion, preguntado tambien desde las demas: un parametro
# de un tipo de rutina o de una propiedad, uno de tipo (TT), la clausula de resolucion de
# una interfaz, el accesor de una propiedad de su interfaz, el tipo de un puntero escrito antes que el, la etiqueta en su sitio,
# y el campo de una generica por una INSTANCIA (L.FIt de un TG<Integer>: hover dice 'TG<System.Integer>.FIt', que no es el
# nombre de ninguna clase de la unidad; dentro de la clase si se sabe, y la matriz lo mide en 'clase_generica')
SIN_RESPUESTA = {
    'anonima/AN1', 'etiqueta/Et1', 'etiquetas/Et:a', 'etiquetas/Et:b', 'generica_usada/FIt1', 'interfaces_iguales/Lee:a', 'interfaces_iguales/Lee:b',
    'interfaz/Lee1', 'interfaz/Pon1', 'metodo_generico/TT', 'propiedad_indexada/APar2', 'resolucion_de_metodo/IC1',
    'resolucion_de_metodo/Lee1', 'resolucion_de_metodo/Otro1', 'tipo_funcion/APar1', 'tipo_metodo/APar1', 'tipo_puntero/TC1',
    'tipo_referencia/APar1'}
# ...y de los que da la de otro que se llama igual, y nada lo desmiente: el campo PRIVADO por la variable, y dos
# declaraciones en la misma linea (el motor solo da la linea)
DA_OTRO = {'campo_y_variable/Niv:g', 'parametro_como_rutina/Eco:p', 'records_en_una_linea/CX:b'}
# (en references y en rename, tambien el otro de cada pareja)
CONFUNDE = DA_OTRO | {'campo_y_variable/Niv:f', 'parametro_como_rutina/Eco:r', 'records_en_una_linea/CX:a'}
# ...y de los que hover describe a otro que se llama igual (los de DA_OTRO que hover conoce)
HOVER_DE_OTRO = {'campo_y_variable/Niv:g'}
# las cuentas de hoy (1.40.0, 28-dic-2026), que solo pueden crecer. Sin ellas, references podia dejar de contestar del todo
# y sus dos checks salian verdes (miran lo que contesta), hover se conformaba con 400 y rename con el 80 %
REFERENCES_CONTESTA, HOVER_CONTESTA, RENAME_SE_DEJA = 341, 539, 317

fuentes, verdad = formas.lee()
lineas = {f: t.split('\n') for f, t in fuentes.items()}
sitios, papel, nombre = {}, {}, {}
for f, l, c, nom, s, p in verdad:
    sitios.setdefault(s, set()).add((f, l, c))
    nombre[s] = nom
    if p:
        papel.setdefault(s, {})[p] = (f, l, c)


def en_cabecera(sitio):
    """Si cae entre los parentesis de una cabecera, partida o no: un parametro se declara en las dos."""
    f, l, c = sitio
    k = l
    while k > l - 6 and not any(x in lineas[f][k] for x in RUTINA):
        k -= 1
    antes = '\n'.join(lineas[f][k:l] + [lineas[f][l][:c]])
    return any(x in antes for x in RUTINA) and antes.count('(') > antes.count(')')


def pregunta(tool, sitio, **mas):
    r = s.call(tool, dict({'path': os.path.join(D, sitio[0]), 'line': sitio[1], 'character': sitio[2]}, **mas), 300)
    try:
        return mc.como_json(r) or {}, r
    except ValueError:
        return {}, r


def filas(j, campo):
    return {(f['name'], h.get('line0'), h.get('character0')) for d in j.get(campo) or [] for f in d['files'] for h in f['hits']}


def dice(sim, sitio, que):
    return '%s, linea %d (%s): %s' % (sim, sitio[1] + 1, lineas[sitio[0]][sitio[1]].strip()[:60], que)


s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='matriz', t=300)
try:
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Matriz', 'dir': D}, 120)
    EJEMPLO = os.path.join(mc.variable_de_rsvars(s.call, 'BDSCOMMONDIR'), 'Samples', 'Object Pascal', 'VCL', 'InetWinSockets',
                           'Web.Win.Sockets.pas')
finally:
    s.cierra()
for f, t in fuentes.items():
    open(os.path.join(D, f), 'w', newline='\r\n', encoding='ascii').write(t)

# en frio: una declaracion que el motor calla, en el proyecto; y un paquete de los ejemplos del IDE, copiado, en el que el
# motor contesta -32603 a lo primero que se le pide (3 de 3; con un proyecto de delphi_create no pasa)
SUELTA = os.path.join(BASE, 'suelta')
frio = [('delphi_references', JAIL, os.path.join(D, papel['tipo_array/TV1']['='][0])) + papel['tipo_array/TV1']['='][1:] + ('"confirmed"',)]
if os.path.isfile(EJEMPLO):
    shutil.copytree(os.path.dirname(EJEMPLO), SUELTA)
    ls = open(EJEMPLO, encoding='latin-1').read().split('\n')
    fila = next(i for i, x in enumerate(ls) if 'FBytesReceived :=' in x)
    frio.append(('delphi_definition', SUELTA, os.path.join(SUELTA, os.path.basename(EJEMPLO)), fila, ls[fila].index('FBytesReceived'), '"path"'))
for k, (tool, raiz, ruta, l, c, quiere) in enumerate(frio):
    s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': raiz, 'LOCALAPPDATA': os.path.join(BASE, 'casa%d' % k)}), nombre='frio', t=300)
    try:
        r = s.call(tool, {'path': ruta, 'line': l, 'character': c}, 300)
        check('M0 en frio, %s en %s' % (tool, os.path.basename(ruta)), quiere in r, r[:300])
    finally:
        s.cierra()

s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='matriz', t=300)
try:
    pregunta('delphi_hover', papel['tipo_array/G1']['='])  # el proyecto, abierto

    falsas, calla, da_otro = [], set(), set()
    for f, l, c, nom, sim, p in verdad:
        cabeceras = {x for x in sitios[sim] if en_cabecera(x)} if en_cabecera(papel[sim]['=']) else set()
        for kind, espera in (('definition', papel[sim].get('@', papel[sim]['='])), ('declaration', papel[sim]['='])):
            j, r = pregunta('delphi_definition', (f, l, c), kind=kind)
            da = (os.path.basename(j.get('path', '')), j.get('line0'), j.get('character0'))
            if not j.get('path'):
                calla.add(sim)
            elif da not in cabeceras | {espera} or j.get('name', '').lower() != nom.lower():
                da_otro.add(sim)
                if sim not in DA_OTRO:
                    falsas.append(dice(sim, (f, l, c), '%s da %s %s' % (kind, da[1:], j.get('name'))))
    check('M1 definition y declaration en %d apariciones: ninguna respuesta falsa (ROJA contra la 1.37.0)' % len(verdad),
          not falsas and len(verdad) > 800, (len(falsas), falsas[:12]))
    check('M1b ...y donde el motor no contesta, los de siempre', calla <= SIN_RESPUESTA, sorted(calla - SIN_RESPUESTA))
    check('M1c ...y las dos listas, al dia: lo que ya contesta sale de ellas', not (SIN_RESPUESTA - calla) and not (DA_OTRO - da_otro),
          (sorted(SIN_RESPUESTA - calla), sorted(DA_OTRO - da_otro)))

    j, r = pregunta('delphi_definition', ('UF_locales.pas', 0, len('unit ')))
    check('M1d el nombre de la unidad en su cabecera es esa linea, y no se renombra desde ahi', j.get('name') == 'UF_locales' and
          j.get('line0') == 0 and not pregunta('delphi_rename_symbol', ('UF_locales.pas', 0, len('unit ')), newname='UOtra')[0].get('applicable'),
          r[:300])

    de_otro, ejemplos, hovers = set(), [], 0
    for f, l, c, nom, sim, p in verdad:
        r = s.call('delphi_hover', {'path': os.path.join(D, f), 'line': l, 'character': c}, 300)
        m = re.match(r'(\S+\.\w+):(\d+) \(', r)
        if not m:
            continue
        hovers += 1
        suyas = {x[:2] for x in papel[sim].values()} | ({x[:2] for x in sitios[sim] if en_cabecera(x)}
                                                       if en_cabecera(papel[sim]['=']) else set())
        if (m.group(1), int(m.group(2)) - 1) not in suyas:
            de_otro.add(sim)
            if sim not in HOVER_DE_OTRO:
                ejemplos.append(dice(sim, (f, l, c), 'hover dice la linea %s: %s' % (m.group(2), ' '.join(r.split())[:160])))
    check('M4 hover en %d apariciones: ninguno describe la declaracion de OTRO del mismo nombre (ROJA sin el arreglo)' % hovers,
          not ejemplos, (len(ejemplos), ejemplos[:10]))
    check('M4d ...y contesta en las %d de siempre' % HOVER_CONTESTA, hovers >= HOVER_CONTESTA, hovers)
    check('M4b ...y su lista, al dia', not (HOVER_DE_OTRO - de_otro), sorted(HOVER_DE_OTRO - de_otro))
    j, r = pregunta('delphi_hover', papel['excepciones_anidadas/E:c']['='])
    check('M4c el segundo on E: de un except: su linea tal cual, y dice que el motor describia la del primero (LSP-067)',
          mc.es(r, 'SN_HOVER_DE_OTRA_DECLARACION_FMT') and 'EAbort' in r and 'EConvertError' not in r, r[:500])

    sobran, faltan, inexactas, mudas, se_deja = [], [], [], [], 0
    for sim, pp in sorted(papel.items()):
        suyos = set().union(*(sitios[x] for x in formas.familia(sim)))
        j, r = pregunta('delphi_references', pp['='])
        si, duda = filas(j, 'confirmed'), filas(j, 'unverified')
        if sim not in CONFUNDE and si - suyos:
            sobran.append(dice(sim, pp['='], sorted(x[1] + 1 for x in si - suyos)))
        if not j:
            mudas.append(sim)
        if j and sim not in CONFUNDE and sitios[sim] - si - duda:
            faltan.append(dice(sim, pp['='], sorted(x[1] + 1 for x in sitios[sim] - si - duda)))
        j, r = pregunta('delphi_rename_symbol', pp['='], newname=nombre[sim] + 'Zz')
        if j.get('applicable'):
            se_deja += 1
            if filas(j, 'changes') != suyos and sim not in CONFUNDE:
                inexactas.append(dice(sim, pp['='], sorted(x[1] + 1 for x in filas(j, 'changes') ^ suyos)))
    check('M2 references desde las %d declaraciones: ninguna confirmada de otro' % len(papel), not sobran, sobran[:12])
    check('M2b ...y lo que falta se dice', not faltan, faltan[:12])
    check('M2c ...y contesta en las %d de siempre' % REFERENCES_CONTESTA, len(papel) - len(mudas) >= REFERENCES_CONTESTA,
          mudas[:12])
    check('M3 rename desde las %d: si se deja, sus apariciones y nada mas' % len(papel), not inexactas, inexactas[:12])
    check('M3b ...y se deja en las %d de siempre (la 1.37.0, en 1 de cada 4 no)' % RENAME_SE_DEJA, se_deja >= RENAME_SE_DEJA,
          (se_deja, len(papel)))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('la matriz del motor 1.38')
