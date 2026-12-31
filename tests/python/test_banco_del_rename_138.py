# -*- coding: utf-8 -*-
"""1.38: el banco del renombrado, con el COMPILADOR de juez.

Cada caso es un proyecto pequeno hecho para romper un rename (tests/python/banco_rename/c1..c13: los escribio un revisor de la
1.38 y los amplio la revision; c14..c16, del 26-dic-2026: los homonimos que los dos jueces cuentan distinto, y formas
de nombrar que faltaban). Se compila y se ejecuta ANTES, se renombra (mode=apply) y se compila y se ejecuta
DESPUES. El veredicto no sale de un texto de la respuesta:

  aplicado  el programa sigue compilando y escribe lo MISMO
  dicho     se aplico, ya no compila o escribe otra cosa, y la respuesta LO DICE: el compilador, que compila el
            proyecto antes y despues, dio el sitio y el motivo (compilerFindings, RENAME-043; desde la 1.38)
  sin comprobar  se aplico, ya no compila o escribe otra cosa, y la respuesta dice que el compilador NO pudo
            comprobarlo (compilerChecked=false, RENAME-045) y manda compilar, o que la unidad es suelta y solo se
            miro su carpeta (RENAME-040)
  por mirar  se aplico, y lo que ya no va es un nombre escrito en una cadena que el programa busca al ejecutar: la
            respuesta la pone para mirar, con su linea (RENAME-051, desde la 1.41; antes, negado: RENAME-020)
  roto      se aplico, ya no compila o escribe otra cosa, y nadie lo dijo
  negado    no se aplico (y entonces no puede haber escrito nada)

David, 24-dic-2026: "compilas el proyecto y si te falta algo por renombrar, pues te van a salir toda la lista de lo que te
falta". Un rename no se deshace: lo que rompe se DICE, como en el IDE, y quien renombra lo arregla. Lo que no puede
quedar es roto y callado.

  B0 los proyectos de los casos compilan antes de tocarlos
  B1 ningun rename se aplica y rompe SIN DECIRLO, fuera de ROTOS_CONOCIDOS (lo que el compilador no ve: un nombre en
     una cadena, por RTTI, por OLE, lo que exporta una DLL)
  B2 ...y esa lista esta al dia: lo que ya no rompe callado sale de ella (deuda declarada, que solo encoge)
  B2b los que rompe diciendo que el compilador no lo comprobo, los de SIN_COMPROBAR y ninguno mas
  B2c los que rompe por una cadena, los de POR_MIRAR y ninguno mas, y en cada uno la respuesta nombra su linea
  B3 un rename negado no escribe nada
  B4 los que se aplicaban bien se siguen aplicando (APLICAN): arreglar uno roto no puede costar negar uno bueno
  B4b ...y son TODOS los que se aplican: uno que no esta en la lista podria dejar de aplicarse sin que nadie lo viera
     (el 28-dic-2026 eran 7)
  B7 se niegan los de siempre: uno mas es un rename que se perdio; uno menos, uno que se gano, y hay que mirarlo
  B5 el compilador no avisa en falso: uno que queda igual no trae nada suyo
  B6 un rename que dice que se aplico ha cambiado algun fichero

Medido el 24-dic-2026 con esta bateria: la 1.37.0 publicada rompia 41 de los 148 de c1..c13 (aplicaba bien 33 y negaba
72), sin que nada lo viese: las baterias miraban la respuesta, no el programa.

Uso:  python tests/python/test_banco_del_rename_138.py [exe]      (MCP_BANCO_TABLA=1: el veredicto de cada caso)
"""
import os
import re
import sys
import json
import importlib
import mcp_cliente as mc
from mcp_cliente import check

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'banco_rename'))
import arnes

# los que se aplican, rompen y NADIE lo dice, por su causa. Deuda declarada, que solo encoge (eran 44 antes del
# compilador: 35 los dice el ahora y 1 se niega). SIN JUEZ: el compilador compila igual y no lo ve - lo que exporta una
# DLL, un nombre leido por RTTI o por OLE, o escrito en una cadena de una libreria -
ROTOS_CONOCIDOS = {
    'c3/exports', 'c7/json_campo', 'c10/ole_real', 'c12/cadena_en_libreria', 'c12/exports_dll',
    # FUERA DEL ALCANCE (David, 24-dic-2026): otro proyecto en la misma carpeta, sin project group. Con el grupo
    # (c5/dos_en_carpeta_all) se aplica en los dos
    'c5/dos_en_carpeta'}
# ...y los que se aplican, rompen y la respuesta dice que el compilador NO pudo comprobarlo (RENAME-045): un proyecto
# que lee de fuera de las raices (la puerta del build lo niega) y un .dpr sin .dproj (RENAME-040: suelto)
SIN_COMPROBAR = {
    'c5/uso_fuera_jaula', 'c5/uso_fuera_sp', 'c11/sin_dproj', 'c11/sin_dproj_dpr'}
# ...y los que rompen porque el nombre va tambien en una cadena que se busca al ejecutar: lo que lleva la linea que la
# respuesta tiene que poner para mirar (RENAME-051; B1 de la 1.41: hasta entonces se negaban)
POR_MIRAR = {'c8/cadena_getfield': "GetField('Valor')", 'c12/cadena_misma_carpeta': "'AlIniciar'"}
# los que se aplican y el programa queda igual (39 antes del compilador)
APLICAN = {
    'c2/atrib_nombre_entero', 'c2/cabecera_partida', 'c2/cabecera_partida_impl', 'c2/ifdef_descuadra',
    'c3/cabecera_partida_impl', 'c3/ifdef_mitad', 'c3/miembro_choca_hija', 'c3/prop_republicada_sp',
    'c4/cadena_multilinea', 'c4/fam_generica', 'c4/fam_med_generica', 'c4/fam_normal', 'c4/fam_partida',
    'c4/on_e_segundo', 'c4/on_e_tapa_campo', 'c4/on_e_unico', 'c4/t_array', 'c4/t_classprop', 'c4/t_forward',
    'c4/t_gato', 'c4/t_getter', 'c4/t_nodo', 'c4/t_puntero', 'c4/t_tipofn', 'c4/t_variante', 'c5/dos_en_carpeta_all',
    'c5/fam2_control', 'c5/fam2_partida', 'c6/form_dato', 'c6/form_dato_tag', 'c7/external_name', 'c7/if_const',
    'c7/if_otra_unidad', 'c8/captura_uses_antes', 'c8/if_const_bool', 'c8/if_const_eq', 'c8/if_const_lt',
    'c9/ole_nombrado', 'c9/sobrecarga_global_rtl', 'c9/sobrecarga_rtl', 'c9/with_rtl', 'c11/ifdef_begin_doble',
    'c11/ifdef_end_doble', 'c11/local_a_nombre_usado_por_with', 'c11/main_en_otra_carpeta',
    'c11/main_en_otra_carpeta_dpr', 'c11/main_en_otra_carpeta_ub', 'c13/suelta_uso_en_inc',
    'c13/suelta_uso_en_writeln',
    'c14/alias2_a', 'c14/alias2_c', 'c14/alias_a', 'c14/alias_c', 'c14/anid2_a', 'c14/anid_a', 'c14/campo2',
    'c14/capas_b', 'c14/capas_c', 'c14/capas_c2', 'c14/crtp', 'c14/crtp_uso', 'c14/dos_b', 'c14/dos_c',
    'c14/enlinea', 'c14/fw_crtp', 'c14/fw_crtp_uso', 'c14/fw_entera', 'c14/fw_forward', 'c14/fwn_entera',
    'c14/fwn_forward', 'c14/gen_g', 'c14/genpar', 'c14/genpar0', 'c14/genpar0_i', 'c14/genpar_i', 'c14/grupo_a',
    'c14/grupo_c', 'c14/homo_a', 'c14/konst', 'c14/konst2', 'c14/local_a', 'c14/local_c', 'c14/local_y',
    'c14/local_z', 'c14/met_tipo', 'c14/miem_a', 'c14/miem_p', 'c14/miem_t', 'c14/prop_base', 'c14/prop_redecl',
    'c14/raro_a', 'c14/raro_c', 'c15/cadena_a', 'c15/cadena_c', 'c15/cadena_d', 'c15/gen_c', 'c15/hereda_a',
    'c15/hereda_c', 'c15/partido_a', 'c15/partido_c', 'c15/ricas_a', 'c15/ricas_c', 'c15/rtl_a', 'c15/soltipo_a',
    'c15/soltipo_c', 'c15/tipo_a', 'c15/tipo_c', 'c15/tipo_igual', 'c15/tipo_igual_t', 'c16/amp_campo',
    'c16/amp_metodo', 'c16/ayuda_alias', 'c16/ayuda_metodo', 'c16/ayuda_tipo', 'c16/constructor_virtual',
    'c16/gen_clase', 'c16/gen_defecto', 'c16/gen_lector', 'c16/global_valor', 'c16/heredado', 'c16/metaclase',
    'c16/metodo_valor', 'c16/prop_escritor', 'c16/prop_lector', 'c16/tapa_impl_a', 'c16/tapa_impl_b',
    'c16/tapa_propio_a', 'c16/tapa_propio_d', 'c2/param_sobrecarga1', 'c2/param_sobrecarga2', 'c2/sobrecarga_una',
    'c3/prop_republicada', 'c4/for_var_dos', 'c4/for_var_uno', 'c4/t_defaultprop'}
# ...y los que se niegan. Los demas se aplican, y la respuesta dice lo que rompen
NIEGAN = {
    'c1/external', 'c1/itf_misma_carpeta', 'c1/itf_searchpath_clase', 'c2/generico_lista_gen',
    'c2/generico_lista_propia', 'c2/generico_lista_propia_sp', 'c2/generico_tpair', 'c2/nombre_programa',
    'c2/unidad_desde_cualif', 'c2/unidad_desde_unit', 'c2/unidad_desde_uses', 'c3/ifdef_dos_decl',
    'c3/inc_compartido', 'c3/nombre_programa', 'c3/unidad_sin_in_cualif', 'c3/unidad_sin_in_uses',
    'c4/resolucion_cls', 'c4/resolucion_itf', 'c4/t_variante_bytes', 'c5/prop_rtl', 'c6/form_manejador',
    'c6/raiz_tapada_global', 'c7/external_dpr', 'c7/external_impl', 'c7/generico_solo', 'c7/tpair_en_su_unidad',
    'c7/unidad_puntos', 'c7/unidad_puntos_unit', 'c7/unidad_unit_sin_in', 'c8/if_sizeof',
    'c9/calificado_rtl', 'c9/hija_tlist_generica', 'c9/nodo_anidado', 'c9/variante_miembro', 'c10/coste_250',
    'c11/param_en_inc', 'c13/suelta_with', 'c14/anid2_c', 'c14/anid_c', 'c14/gen_a',
    'c14/homo_b', 'c14/intfdecl', 'c14/kalias_b', 'c14/kalias_e', 'c15/gen_a', 'c16/amp_campo_uso',
    'c16/enum_anidado', 'c16/enum_anidado_uso', 'c16/enum_scoped', 'c16/enum_scoped_uso', 'c16/gen_prop',
    'c16/prop_stored'}
CAMBIA_SU_SALIDA = {'c6/raiz_variable', 'c6/raiz_clase'}

BASE = mc.carpeta('banco_rename_138')
J = os.path.join(BASE, 'jail')
os.makedirs(J)
# un proyecto por caso, y sin tope un motor por proyecto: 211 vivos y 4,4 GB (medido el 28-dic-2026)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J, 'DELPHI_MCP_MAX_ENGINES': '8'}),
             nombre='banco-138', t=240)


def exporta(base, c):
    """Lo que la DLL de un caso ensena FUERA con el nombre viejo y con el nuevo ('' si no es una DLL): tambien es
    su salida, y quien la carga por su nombre no vuelve a compilar con ella."""
    dll = os.path.join(base, '_out', 'P', 'P.dll')
    if not os.path.isfile(dll):
        return ''
    import ctypes
    import ctypes.wintypes as w
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.LoadLibraryW.restype = w.HMODULE
    k.GetProcAddress.argtypes = [w.HMODULE, ctypes.c_char_p]
    k.GetProcAddress.restype = ctypes.c_void_p
    k.FreeLibrary.argtypes = [w.HMODULE]
    h = k.LoadLibraryW(dll)
    try:
        return ' exporta ' + ','.join(n for n in (c['en'][2], c['nuevo']) if k.GetProcAddress(h, n.encode()))
    finally:
        k.FreeLibrary(h)


def corre(clave, c):
    """El veredicto del caso y su detalle."""
    base = os.path.join(J, clave.replace('/', '_'))
    for r, t in c['f'].items():
        # (@BASE@: la carpeta del caso, para el programa que lo juzga desde FUERA de la jaula)
        arnes.esc(os.path.join(base, *r.split('/')), t.replace('@BASE@', base))
    progs = c.get('progs') or [(c.get('prog', 'App/P.dpr'), c.get('busca', []))]
    if not c.get('sin_dproj'):
        for p in progs:
            arnes.dproj(base, p[0], p[1], c.get('define', ''), fw=c.get('fw', 'None'))
    for r, t in c.get('f2', {}).items():
        arnes.esc(os.path.join(base, *r.split('/')), t)
    antes = [arnes.compila(base, p[0], p[1], c.get('define', ''))[0] + exporta(base, c) for p in progs]
    # (uno que no se deja ejecutar no mide nada: dos fallos iguales parecian "queda igual"; N02 de la auditoria de la 1.38.0)
    if any('NO COMPILA' in a or 'NO EJECUTA' in a for a in antes):
        return 'fixture', antes
    # (los casos de varios proyectos que comparten algo: en UN project group, el alcance de un rename desde la 1.38;
    # hasta la 1.37 pedian allroots=true)
    if c.get('allroots'):
        arnes.grupo(base, 'Grupo.groupproj', [p[0] for p in progs])
    f0 = arnes.foto(base)
    args = dict(arnes.donde(base, *c['en']), newname=c['nuevo'], mode='apply')
    r = s.call('delphi_rename_symbol', args, t=200) or ''
    j = mc.como_json(r) or {}
    f1 = arnes.foto(base)
    escribio = sorted(os.path.relpath(p, base) for p in f1 if f0.get(p) != f1[p])
    if not j.get('applied'):
        return ('negado y escribio' if escribio else 'negado'), (escribio, r[:300])
    despues = [arnes.compila(base, p[0], p[1], c.get('define', ''))[0] + exporta(base, c) for p in progs]
    dice = ['%s:%s %s' % (os.path.basename(h.get('path', h.get('file', ''))), h.get('line', ''), h.get('says', ''))
            for h in j.get('compilerFindings') or []]
    # (aplicado y sin cambiar un fichero no es un exito aunque el programa escriba lo mismo: N02 tambien. Su veredicto no
    # esta en ninguna lista: si era de los que se aplican, B4 lo dice; y si no, B6)
    if not escribio:
        return 'aplicado sin escribir', (antes, r[:300])
    if antes == despues:
        return ('aplicado y avisado' if dice else 'aplicado'), (antes, dice[:3])
    # (...o que es una unidad SUELTA, RENAME-040: "renamed in its own folder, the only place looked at... A unit
    # elsewhere that uses it keeps the old name". Desde el 25-dic-2026 una asi no pasa por el compilador - se compilaba
    # entero el proyecto mas cercano para decir que no la compila -, y ya no lleva RENAME-045)
    if not dice and ((j.get('compilerChecked') is False and mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT'))
                     or mc.es(r, 'SN_RENAME_SIN_PROYECTO_FMT')):
        return 'sin comprobar', (antes, despues, mc.ids(r)[:6])
    if not dice and mc.es(r, 'SN_RENAME_STRINGS_FMT'):
        return 'por mirar', (antes, despues, ' '.join(j.get('warnings') or []))
    return ('dicho' if dice else 'roto'), (antes, despues, dice[:3])


try:
    arnes.DCC = os.path.join(mc.raiz_ide(s.call), 'bin', 'dcc64.exe')
    check('B0 preparacion: el dcc64 de la instalacion activa', os.path.isfile(arnes.DCC), arnes.DCC)
    veredicto, detalle = {}, {}
    for k in range(1, 17):
        for c in importlib.import_module('c%d' % k).CASOS:
            clave = 'c%d/%s' % (k, c['n'])
            try:
                veredicto[clave], detalle[clave] = corre(clave, c)
            except Exception as e:  # el caso no se pudo medir: cuenta como fixture malo, con su porque
                veredicto[clave], detalle[clave] = 'fixture', '%s: %s' % (type(e).__name__, str(e)[:300])
            if os.environ.get('MCP_BANCO_TABLA'):
                print('TABLA %-34s %s' % (clave, veredicto[clave]), flush=True)
    los = lambda v: {k for k, x in veredicto.items() if x == v}
    malos = los('fixture')
    check('B0 los %d proyectos compilan antes de tocarlos' % len(veredicto), not malos and len(veredicto) >= 240,
          [(k, detalle[k]) for k in sorted(malos)][:6])
    rotos = los('roto') - CAMBIA_SU_SALIDA
    nuevos = sorted(rotos - ROTOS_CONOCIDOS)
    print('NOTA: %d aplicados, %d dichos por el compilador, %d sin comprobar y dicho, %d rotos y callados, %d negados'
          % (len(los('aplicado')), len(los('dicho')), len(los('sin comprobar')), len(rotos), len(los('negado'))))
    check('B1 ningun rename se aplica y rompe SIN DECIRLO, fuera de los %d conocidos' % len(ROTOS_CONOCIDOS), not nuevos,
          [(k, detalle[k]) for k in nuevos][:6])
    check('B2 ...y la lista de conocidos, al dia: lo que ya no rompe callado sale de ella', not (ROTOS_CONOCIDOS - rotos),
          sorted(ROTOS_CONOCIDOS - rotos))
    check('B2b los que rompe diciendo que el compilador no pudo comprobarlo (RENAME-045): los %d de siempre' % len(SIN_COMPROBAR),
          los('sin comprobar') == SIN_COMPROBAR, sorted(los('sin comprobar') ^ SIN_COMPROBAR))
    check('B2c los que rompe por una cadena que se busca al ejecutar: los %d de siempre, cada uno con su linea para mirar (RENAME-051)'
          % len(POR_MIRAR), los('por mirar') == set(POR_MIRAR) and
          all(re.search(r'\.pas:\d+ .*' + re.escape(que), detalle[k][2]) for k, que in POR_MIRAR.items()),
          [(k, detalle[k]) for k in sorted(los('por mirar') | set(POR_MIRAR))][:4])
    check('B3 un rename negado no escribe nada', not los('negado y escribio'),
          [(k, detalle[k]) for k in sorted(los('negado y escribio'))][:6])
    ya_no = sorted(APLICAN - los('aplicado'))
    check('B4 los %d que se aplicaban bien se siguen aplicando' % len(APLICAN), not ya_no,
          [(k, veredicto[k], detalle[k]) for k in ya_no][:6])
    sin_lista = sorted(los('aplicado') - APLICAN)
    check('B4b ...y no falta ninguno en la lista', not sin_lista, sin_lista)
    niegan = sorted(los('negado') ^ NIEGAN)
    check('B7 se niegan los %d de siempre, ni uno mas ni uno menos' % len(NIEGAN), not niegan,
          [(k, veredicto[k], detalle[k]) for k in niegan][:6])
    check('B6 un rename que dice que se aplico ha cambiado algun fichero', not los('aplicado sin escribir'),
          [(k, detalle[k]) for k in sorted(los('aplicado sin escribir'))][:6])
    en_falso = sorted(los('aplicado y avisado') - CAMBIA_SU_SALIDA)
    check('B5 el compilador no avisa en falso: uno que queda igual no trae nada suyo', not en_falso,
          [(k, detalle[k]) for k in en_falso][:6])
finally:
    s.mata()

mc.borra(BASE)
mc.fin('1.38: el banco del renombrado')
