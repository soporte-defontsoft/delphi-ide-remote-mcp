# -*- coding: utf-8 -*-
"""1.38: el banco del renombrado, con el COMPILADOR de juez.

Cada caso es un proyecto pequeno hecho para romper un rename (tests/banco_rename/c1..c13: los escribio un revisor de la
1.38 y los amplio la revision). Se compila y se ejecuta ANTES, se renombra (mode=apply) y se compila y se ejecuta
DESPUES. El veredicto no sale de un texto de la respuesta:

  aplicado  el programa sigue compilando y escribe lo MISMO
  roto      se aplico y ya no compila, o compila y escribe otra cosa
  negado    no se aplico (y entonces no puede haber escrito nada)

  B0 los proyectos de los casos compilan antes de tocarlos
  B1 ningun rename se aplica y rompe, fuera de ROTOS_CONOCIDOS
  B2 ...y esa lista esta al dia: lo que ya no rompe sale de ella (deuda declarada, que solo encoge)
  B3 un rename negado no escribe nada
  B4 los que se aplicaban bien se siguen aplicando (APLICAN): arreglar uno roto no puede costar negar uno bueno

Medido el 24-dic-2026 con esta bateria: la 1.37.0 publicada rompia 41 de estos 148 (aplicaba bien 33 y negaba 72),
sin que nada lo viese: las baterias miraban la respuesta, no el programa.

Uso:  python tests/test_banco_del_rename_138.py [exe]      (MCP_BANCO_TABLA=1: el veredicto de cada caso)
"""
import os
import sys
import json
import importlib
import mcp_cliente as mc
from mcp_cliente import check

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'banco_rename'))
import arnes

# los que hoy se aplican y rompen: el diseno del renombrado de la 1.38 (plan-1-38, bloque C) los va cerrando
ROTOS_CONOCIDOS = {
    'c1/captura_uses', 'c1/captura_uses_rtl', 'c1/enum_tapa_const', 'c1/heredado_captura', 'c1/itf_rtl',
    'c1/miembro_tapa_copy', 'c1/miembro_tapa_global', 'c1/ovr_rtl', 'c2/atrib_desde_clase', 'c2/atrib_desde_uso',
    'c2/local_a_result', 'c2/local_a_self', 'c2/param_a_result', 'c3/exports', 'c3/helper_tapa', 'c3/itf_allroots',
    'c3/itf_base_desde_uso', 'c3/itf_sp_nadie', 'c3/param_a_result', 'c3/with_captura', 'c5/clase_a_nombre_rtl',
    'c5/clase_a_tlist', 'c5/dos_en_carpeta', 'c5/fam2_alias', 'c5/fam2_anidada', 'c5/inc_otra_ext',
    'c5/inc_subcarpeta', 'c5/uso_fuera_jaula', 'c5/uso_fuera_sp', 'c6/global_a_prop_form', 'c6/raiz_tapada',
    'c7/externalsym', 'c7/if_declared', 'c7/json_campo', 'c7/operador', 'c8/captura_en_dpr', 'c8/if_const_ge',
    'c8/if_sizeof', 'c8/miembro_oculta_rtl', 'c10/ole_real', 'c11/local_en_inc', 'c12/cadena_en_libreria',
    'c12/exports_dll', 'c12/implements_deleg'}
# los que se aplican y el programa queda igual
APLICAN = {
    'c2/atrib_nombre_entero', 'c2/cabecera_partida', 'c2/cabecera_partida_impl', 'c2/ifdef_descuadra',
    'c3/cabecera_partida_impl', 'c3/ifdef_mitad', 'c3/miembro_choca_hija', 'c3/prop_republicada_sp',
    'c4/cadena_multilinea', 'c4/fam_generica', 'c4/fam_med_generica', 'c4/fam_normal', 'c4/fam_partida',
    'c4/on_e_unico', 'c4/t_array', 'c4/t_classprop', 'c4/t_forward', 'c4/t_gato', 'c4/t_getter', 'c4/t_puntero',
    'c4/t_tipofn', 'c4/t_variante', 'c5/dos_en_carpeta_all', 'c5/fam2_control', 'c5/fam2_partida',
    'c7/external_name', 'c7/if_const', 'c7/if_otra_unidad', 'c8/captura_uses_antes', 'c8/if_const_bool',
    'c8/if_const_eq', 'c8/if_const_lt', 'c9/ole_nombrado', 'c11/ifdef_begin_doble', 'c11/ifdef_end_doble',
    'c11/local_a_nombre_usado_por_with', 'c11/main_en_otra_carpeta', 'c11/main_en_otra_carpeta_dpr',
    'c11/main_en_otra_carpeta_ub'}
# el programa escribe su propio nombre: su salida cambia con un rename bien hecho
CAMBIA_SU_SALIDA = {'c6/raiz_variable', 'c6/raiz_clase'}

BASE = mc.carpeta('banco_rename_138')
J = os.path.join(BASE, 'jail')
os.makedirs(J)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J}), nombre='banco-138', t=240)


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
    if any('NO COMPILA' in a for a in antes):
        return 'fixture', antes
    f0 = arnes.foto(base)
    args = dict(arnes.donde(base, *c['en']), newname=c['nuevo'], mode='apply')
    if c.get('allroots'):
        args['allroots'] = True
    r = s.call('delphi_rename_symbol', args, t=200) or ''
    j = mc.como_json(r) or {}
    f1 = arnes.foto(base)
    escribio = sorted(os.path.relpath(p, base) for p in f1 if f0.get(p) != f1[p])
    if not j.get('applied'):
        return ('negado y escribio' if escribio else 'negado'), (escribio, r[:300])
    despues = [arnes.compila(base, p[0], p[1], c.get('define', ''))[0] + exporta(base, c) for p in progs]
    return ('aplicado' if antes == despues else 'roto'), (antes, despues)


try:
    arnes.DCC = os.path.join(mc.raiz_ide(s.call), 'bin', 'dcc64.exe')
    check('B0 preparacion: el dcc64 de la instalacion activa', os.path.isfile(arnes.DCC), arnes.DCC)
    veredicto, detalle = {}, {}
    for k in range(1, 14):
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
    check('B0 los %d proyectos compilan antes de tocarlos' % len(veredicto), not malos and len(veredicto) >= 140,
          [(k, detalle[k]) for k in sorted(malos)][:6])
    rotos = los('roto') - CAMBIA_SU_SALIDA
    nuevos = sorted(rotos - ROTOS_CONOCIDOS)
    check('B1 ningun rename se aplica y rompe, fuera de los %d conocidos' % len(ROTOS_CONOCIDOS), not nuevos,
          [(k, detalle[k]) for k in nuevos][:6])
    check('B2 ...y la lista de conocidos, al dia: lo que ya no rompe sale de ella', not (ROTOS_CONOCIDOS - rotos),
          sorted(ROTOS_CONOCIDOS - rotos))
    check('B3 un rename negado no escribe nada', not los('negado y escribio'),
          [(k, detalle[k]) for k in sorted(los('negado y escribio'))][:6])
    ya_no = sorted(APLICAN - los('aplicado'))
    check('B4 los %d que se aplicaban bien se siguen aplicando' % len(APLICAN), not ya_no,
          [(k, veredicto[k], detalle[k]) for k in ya_no][:6])
finally:
    s.mata()

mc.borra(BASE)
mc.fin('1.38: el banco del renombrado')
