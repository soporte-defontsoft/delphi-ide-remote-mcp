# -*- coding: utf-8 -*-
"""W20 de la 1.35 (el MURO .rc, Z2#8 de vigilar, medido el 17-dic-2026): un agente no podia meter un .rc en el
build de un proyecto. add-unit solo tomaba .pas, el .dproj no se edita a mano, y {$R 'x.res' 'x.rc'} solo en el
.dpr da E1026 (msbuild compila el <RcCompile> que pone el IDE, no la directiva).

EL JUEZ, medido el 18-dic-2026 con el IDE de David (Proyecto > Anadir al proyecto > Recursos.rc > Guardar todo;
test-mcp-server\\vivo135rc contra vivo135rc-antes): en el .dpr, tras `program X;` y su linea en blanco,
{$R 'Recursos.res' 'Recursos.rc'} y una linea en blanco, antes del uses; en el .dproj,
<RcCompile Include="Recursos.rc"><Form>Recursos.res</Form></RcCompile> detras del <DelphiCompile> y antes de los
<DCCReference>, con el sangrado de sus hermanos; el .rc y el .pas, intactos. (El IDE escribio ademas su bloque
<Deployment> entero: es lo que hace al guardar un proyecto la primera vez, no lo del .rc.)

  R1 add-unit de Recursos.rc: el .dpr como lo deja el IDE (ROJO contra b3855afd: lo negaba)
  R2 ...y el .dproj: el RcCompile detras del DelphiCompile, antes de los DCCReference
  R3 el build lo compila: Recursos.res sale del .rc y el exe lleva su cadena
  R4 otra vez: ya esta, y nada cambia
  R5 remove-unit del .rc: como el IDE (Project Manager > Remove from Project, medido el 18-dic con la gemela
     vivo135rc-quita): la linea de la directiva se queda VACIA (no se borra) y el .dproj vuelve byte a byte
  R6 control: add-unit de un .pas, como siempre
  R7 (revisor del paisaje de la 1.35) un .rc en una carpeta con una comilla (r'q): CFG-174 y ni el .dpr ni el
     .dproj cambian (ROJO: dos ADDED y una directiva {$R 'r''q\\..'} que ni dcc ni el lector leen: E1026)
  R8 (revisor de correccion de la 1.35) un .rc en una SUBCARPETA (sub dir\\Mis Recursos.rc): la .res en la carpeta
     del proyecto, como el IDE (MEDIDO el 19-dic con David, gemela vivo135rc-sub: {$R 'Mis Recursos.res'
     'sub dir\\Mis Recursos.rc'} y <Form>Mis Recursos.res</Form>), y el build la compila (ROJO: la .res con la
     carpeta del .rc, donde msbuild no la deja: E1026)
  R9 (revisores de la ronda 3 de la 1.35) un .rc que se llama como el PROYECTO en una subcarpeta: su .res seria la
     de version (icono, manifiesto, version): CFG-175 y nada cambia (ROJO: ADDED y el exe sin MAINICON ni VERSIONINFO)
  R10 ...y uno con el nombre de otro .rc del proyecto en otra carpeta: CFG-175 y nada cambia (ROJO: ADDED y los
     recursos de uno de los dos perdidos, con el build en success)

Uso:  python tests/python/test_add_unit_rc_135.py [exe]
"""
import ctypes, os, re
import mcp_cliente as mc
from mcp_cliente import check

PROY = 'Rc135'
BASE = mc.carpeta('add_unit_rc_135')
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
DIR = os.path.join(JAIL, PROY)
DPR = os.path.join(DIR, PROY + '.dpr')
DPROJ = os.path.join(DIR, PROY + '.dproj')
RC = os.path.join(DIR, 'Recursos.rc')
ID_CADENA, CADENA = 4242, 'HolaDesdeW20'

srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='rc135', t=600)
call = srv.call


def lee(p):
    with open(p, 'rb') as f:
        return f.read()


def lineas(p):
    return lee(p).decode('utf-8-sig').splitlines()


def cadena_del_exe(exe, ident):
    """La cadena IDENT de la tabla de cadenas del exe (LoadString sobre el exe cargado como datos)."""
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    u = ctypes.WinDLL('user32', use_last_error=True)
    k.LoadLibraryExW.restype = ctypes.c_void_p
    k.LoadLibraryExW.argtypes = [ctypes.c_wchar_p, ctypes.c_void_p, ctypes.c_uint32]
    u.LoadStringW.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_wchar_p, ctypes.c_int]
    k.FreeLibrary.argtypes = [ctypes.c_void_p]
    h = k.LoadLibraryExW(exe, None, 2)    # LOAD_LIBRARY_AS_DATAFILE
    if not h:
        return ''
    try:
        buf = ctypes.create_unicode_buffer(256)
        n = u.LoadStringW(h, ident, buf, 256)
        return buf.value[:n]
    finally:
        k.FreeLibrary(h)


try:
    r = call('delphi_create', {'kind': 'project-vcl', 'name': PROY, 'dir': DIR})
    check('(preparacion) el proyecto VCL nace', os.path.isfile(DPR) and os.path.isfile(DPROJ), r[:200])
    with open(RC, 'w', encoding='ascii', newline='\r\n') as f:
        f.write('STRINGTABLE\n{\n  %d, "%s"\n}\n' % (ID_CADENA, CADENA))
    DPR_ANTES, DPROJ_ANTES, RC_ANTES = lee(DPR), lee(DPROJ), lee(RC)

    r = call('delphi_config', {'command': 'add-unit', 'path': RC, 'project': DPROJ})
    L = lineas(DPR)
    i = next((n for n, l in enumerate(L) if re.match(r'(?i)\s*program\s+%s\s*;' % PROY, l)), -1)
    check('R1 add-unit de Recursos.rc: tras "program X;" y su linea en blanco, la directiva y otra en blanco, '
          'antes del uses, como el IDE (ROJO contra b3855afd: lo negaba)',
          i >= 0 and L[i + 1] == '' and L[i + 2] == "{$R 'Recursos.res' 'Recursos.rc'}" and L[i + 3] == ''
          and L[i + 4].strip().lower() == 'uses', (r[:300], L[:8]))
    P = lineas(DPROJ)
    d = next((n for n, l in enumerate(P) if '<DelphiCompile ' in l), -1)
    fin_d = next((n for n in range(d, len(P)) if '</DelphiCompile>' in P[n]), -1) if d >= 0 else -1
    sangria = P[d][:len(P[d]) - len(P[d].lstrip())] if d >= 0 else ''
    check('R2 ...y el .dproj: el RcCompile detras del DelphiCompile, antes de los DCCReference, con el sangrado de '
          'sus hermanos',
          fin_d > 0 and P[fin_d + 1] == sangria + '<RcCompile Include="Recursos.rc">'
          and P[fin_d + 2] == sangria + '    <Form>Recursos.res</Form>' and P[fin_d + 3] == sangria + '</RcCompile>'
          and '<DCCReference ' in P[fin_d + 4], P[max(d, 0):max(d, 0) + 8])
    check('R2 ...el .rc, intacto', lee(RC) == RC_ANTES, RC)

    r = call('delphi_build', {'project': DPROJ, 'platform': 'Win64', 'config': 'Debug'}, t=600)
    EXE = os.path.join(DIR, 'Win64', 'Debug', PROY + '.exe')
    check('R3 el build lo compila: Recursos.res sale del .rc y el exe lleva su cadena',
          mc.como_json(r).get('success') is True and os.path.isfile(os.path.join(DIR, 'Recursos.res'))
          and cadena_del_exe(EXE, ID_CADENA) == CADENA, r[:400])

    dpr1, dproj1 = lee(DPR), lee(DPROJ)
    r = call('delphi_config', {'command': 'add-unit', 'path': RC, 'project': DPROJ})
    check('R4 otra vez: ya esta, y nada cambia', lee(DPR) == dpr1 and lee(DPROJ) == dproj1 and not mc.fallo(r), r[:300])

    r = call('delphi_config', {'command': 'remove-unit', 'path': RC, 'project': DPROJ})
    # el IDE deja la linea VACIA: 'program X;', su blanca, la linea vacia y la blanca de detras (bytes medidos)
    esperado = DPR_ANTES.replace(('program %s;\r\n\r\n' % PROY).encode(), ('program %s;\r\n\r\n\r\n\r\n' % PROY).encode(), 1)
    check('R5 remove-unit del .rc: la linea de la directiva queda VACIA, como la deja el IDE, y el resto byte a byte',
          esperado != DPR_ANTES and lee(DPR) == esperado, (r[:300], lineas(DPR)[:6]))
    check('R5 ...y el .dproj', lee(DPROJ) == DPROJ_ANTES, r[:300])

    PAS = os.path.join(DIR, 'UOtra.pas')
    with open(PAS, 'w', encoding='utf-8') as f:
        f.write('unit UOtra;\n\ninterface\n\nimplementation\n\nend.\n')
    r = call('delphi_config', {'command': 'add-unit', 'path': PAS, 'project': DPROJ})
    check('R6 control: add-unit de un .pas, como siempre (al uses y al .dproj)',
          "UOtra in 'UOtra.pas'" in lee(DPR).decode('utf-8-sig') and 'UOtra.pas' in lee(DPROJ).decode('utf-8-sig'),
          r[:300])

    COMILLA = os.path.join(DIR, "r'q")
    os.makedirs(COMILLA)
    RCQ = os.path.join(COMILLA, 'a.rc')
    with open(RCQ, 'w', newline='') as f:
        f.write('STRINGTABLE\r\nBEGIN\r\n  4343, "Comilla"\r\nEND\r\n')
    dpr7, dproj7 = lee(DPR), lee(DPROJ)
    r = call('delphi_config', {'command': 'add-unit', 'path': RCQ, 'project': DPROJ})
    check('R7 un .rc en una carpeta con una comilla: CFG-174 y nada cambia (ROJO: ADDED y una directiva que nadie lee)',
          mc.abre(r, 'SR_UNIT_RC_COMILLA_FMT') and lee(DPR) == dpr7 and lee(DPROJ) == dproj7, r[:300])

    SUB = os.path.join(DIR, 'sub dir')
    os.makedirs(SUB)
    RCS = os.path.join(SUB, 'Mis Recursos.rc')
    ID_SUB, CADENA_SUB = 4344, 'HolaDesdeLaSubcarpeta'
    with open(RCS, 'w', encoding='ascii', newline='\r\n') as f:
        f.write('STRINGTABLE\n{\n  %d, "%s"\n}\n' % (ID_SUB, CADENA_SUB))
    r = call('delphi_config', {'command': 'add-unit', 'path': RCS, 'project': DPROJ})
    texto_dpr, texto_dproj = lee(DPR).decode('utf-8-sig'), lee(DPROJ).decode('utf-8-sig')
    rb = call('delphi_build', {'project': DPROJ, 'platform': 'Win64', 'config': 'Debug'}, t=600)
    check('R8 un .rc en una subcarpeta: la .res en la carpeta del proyecto, como el IDE, y el build la compila '
          '(ROJO: la .res con la carpeta del .rc, E1026)',
          "{$R 'Mis Recursos.res' 'sub dir\\Mis Recursos.rc'}" in texto_dpr
          and '<RcCompile Include="sub dir\\Mis Recursos.rc">' in texto_dproj
          and '<Form>Mis Recursos.res</Form>' in texto_dproj
          and mc.como_json(rb).get('success') is True and cadena_del_exe(EXE, ID_SUB) == CADENA_SUB,
          (r[:300], rb[:400]))

    for etiqueta, carpeta, nombre in (('R9', 'otra', PROY + '.rc'), ('R10', 'tercera', 'Mis Recursos.rc')):
        os.makedirs(os.path.join(DIR, carpeta))
        rcx = os.path.join(DIR, carpeta, nombre)
        with open(rcx, 'w', newline='') as f:
            f.write('STRINGTABLE\r\nBEGIN\r\n  4999, "Choca"\r\nEND\r\n')
        dprx, dprojx = lee(DPR), lee(DPROJ)
        r = call('delphi_config', {'command': 'add-unit', 'path': rcx, 'project': DPROJ})
        check('%s %s en %s: su .res chocaria (%s): CFG-175 y nada cambia' % (
                  etiqueta, nombre, carpeta, 'la de version' if etiqueta == 'R9' else 'la de sub dir\\Mis Recursos.rc'),
              mc.abre(r, 'SR_UNIT_RC_RES_CHOCA_FMT') and lee(DPR) == dprx and lee(DPROJ) == dprojx, r[:300])
finally:
    srv.mata()
mc.borra(BASE)
mc.fin('add-unit de un .rc, como el IDE (W20 de la 1.35)')
