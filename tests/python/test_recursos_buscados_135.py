# -*- coding: utf-8 -*-
"""W41/W42 del cierre de la 1.35 (H7 y H8 de la ronda 4, MEDIDOS): donde buscan un recurso dcc y brcc32, y donde lo
buscaba la puerta del build.

  R1 (H8) un {$R ..\\fuera\\s.res} que no esta junto al fuente, con <DCC_ResourcePath>..\\</DCC_ResourcePath>: dcc lo
     busca en su ResourcePath y lo encuentra fuera de la jaula: negado (BUILD-028) y la marca no va al exe (ROJO: va)
  R2 (H7) <BRCC_OutputDir>..</BRCC_OutputDir> y un senuelo bajo Condition="Exists('no_existe')" que la puerta leia el
     ultimo; <Icon_MainIcon>..\\x.ico</Icon_MainIcon>: desde el proyecto y desde el senuelo queda dentro, desde la carpeta
     del .vrc que aplica msbuild, fuera: negado (BUILD-050) y la marca no va al .res (ROJO: va)
  C1 control (regla 7): un {$R sub\\r.res} que dcc encuentra por <DCC_ResourcePath> dentro de la jaula compila
  R3 (ronda 6, MEDIDO) {$L ..\\fuera\\secreto.obj} con <DCC_ObjPath>..</DCC_ObjPath>: dcc lo busca por su ObjPath y
     abre el de fuera de toda raiz: negado (BUILD-028) (ROJO: E2045, lo abrio)
  R4 ...lo mismo SIN extension: la puerta prueba las de un objeto (.obj de Windows, .o de Android y Linux)
  R5 (ronda 7, MEDIDO) un {$R} relativo que dcc encuentra por la BIBLIOTECA de la plataforma ($(DelphiLibraryPath)),
     fuera de toda raiz: negado (BUILD-028) (ROJO: la marca en el exe)
  R6 ...lo mismo con un {$I} (ROJO: dcc abrio el .inc de fuera)

Uso:  python tests/python/test_recursos_buscados_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os, sys, struct, glob
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('recursos_buscados_135')
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
FUERA = os.path.join(BASE, 'fuera'); os.makedirs(FUERA)
MARCA = b'MARCA-W41-W42-NO-DEBE-SALIR'
srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None),
               mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='recursos135', t=600)


def res_con(datos):
    """Un .res con un RCDATA 1 de esos datos (el formato de un .res de 32 bits)."""
    def entrada(tipo, nombre, cuerpo, banderas, idioma):
        cab = struct.pack('<IIHHHHIHHII', len(cuerpo), 32, 0xFFFF, tipo, 0xFFFF, nombre, 0, banderas, idioma, 0, 0)
        return cab + cuerpo + b'\0' * ((4 - len(cuerpo) % 4) % 4)
    # la primera, la nula que abre todo .res de 32 bits: banderas e idioma a cero
    return entrada(0, 0, b'', 0, 0) + entrada(10, 1, datos, 0x30, 0x0409)


def ico_con(datos):
    """Un .ico de 1x1 de 32 bits con los datos de la marca detras de su mapa de bits (cuenta en su tamano)."""
    bmp = struct.pack('<IiiHHIIiiII', 40, 1, 2, 1, 32, 0, 0, 0, 0, 0, 0) + b'\0\0\0\0' + b'\0\0\0\0' + datos
    return struct.pack('<HHH', 0, 1, 1) + struct.pack('<BBBBHHII', 1, 1, 0, 0, 1, 32, len(bmp), 22) + bmp


def proyecto(nombre, extra=''):
    """Un proyecto de consola con extra (XML) ANTES del primer Import: el ResourcePath de dcc y la carpeta del .vrc
    se componen en grupos estaticos de los targets, por orden de documento (lo de detras llega tarde)."""
    d = os.path.join(JAIL, nombre)
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': d}, t=180)
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200]
    p = os.path.join(d, nombre + '.dproj')
    if extra:
        x = open(p, encoding='utf-8-sig').read()
        i = x.index('<Import ')
        open(p, 'w', encoding='utf-8-sig', newline='').write(x[:i] + extra + '\r\n    ' + x[i:])
    return d, p


def con_r(d, nombre, directiva):
    dpr = os.path.join(d, nombre + '.dpr')
    t = open(dpr, encoding='utf-8-sig').read()
    open(dpr, 'w', encoding='utf-8-sig', newline='').write(t.replace('{$APPTYPE CONSOLE}', '{$APPTYPE CONSOLE}\r\n' + directiva, 1))


def marca_en(d):
    for f in glob.glob(os.path.join(d, '**', '*.*'), recursive=True):
        if f.lower().endswith(('.exe', '.res')) and MARCA in open(f, 'rb').read():
            return f
    return ''


try:
    open(os.path.join(FUERA, 's.res'), 'wb').write(res_con(MARCA))
    d, p = proyecto('R1', '<PropertyGroup><DCC_ResourcePath>..\\</DCC_ResourcePath></PropertyGroup>')
    con_r(d, 'R1', '{$R ..\\fuera\\s.res}')
    r = srv.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=600)
    check('R1 (H8) {$R ..\\fuera\\s.res} por el ResourcePath de dcc: negado (BUILD-028) y la marca no va al exe '
          '(ROJO: va)', mc.abre(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and not marca_en(d), (r[:300], marca_en(d)))

    open(os.path.join(BASE, 'x.ico'), 'wb').write(ico_con(MARCA))
    d, p = proyecto('R2', '<PropertyGroup><BRCC_OutputDir>..</BRCC_OutputDir>'
                    '<Icon_MainIcon>..\\x.ico</Icon_MainIcon></PropertyGroup>'
                    '<PropertyGroup Condition="Exists(\'no_existe\')"><BRCC_OutputDir>deco</BRCC_OutputDir>'
                    '</PropertyGroup>')
    os.makedirs(os.path.join(d, 'deco'))
    open(os.path.join(d, 'x.ico'), 'wb').write(ico_con(b'inocente'))
    r = srv.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=600)
    check('R2 (H7) el icono desde la carpeta del .vrc que aplica msbuild, no la del senuelo: negado (BUILD-050) y la '
          'marca no va al .res (ROJO: va)', mc.abre(r, 'SR_BUILD_LECTURA_FUERA_FMT') and not marca_en(JAIL),
          (r[:300], marca_en(JAIL)))

    d, p = proyecto('C1', '<PropertyGroup><DCC_ResourcePath>sub;$(DCC_ResourcePath)</DCC_ResourcePath></PropertyGroup>')
    os.makedirs(os.path.join(d, 'sub'))
    open(os.path.join(d, 'sub', 'r.res'), 'wb').write(res_con(b'dentro'))
    con_r(d, 'C1', '{$R r.res}')
    r = srv.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=600)
    check('C1 control: un {$R r.res} que dcc encuentra por DCC_ResourcePath dentro de la jaula compila',
          (mc.como_json(r) or {}).get('success') is True, r[:300])

    # R3/R4 (ronda 6): un {$L} relativo que no esta junto al fuente lo busca dcc por su ObjPath (DCC_ObjPath y la
    # biblioteca, CodeGear.Delphi.Targets 49-50): desde el proyecto ..\fuera\secreto.obj cae en la jaula (y no
    # existe); desde DCC_ObjPath=.. cae fuera. dcc lo ABRE: E2045 Bad object file format, citandolo
    open(os.path.join(FUERA, 'secreto.obj'), 'wb').write(MARCA + b' no es un objeto')
    for caso, directiva in (('R3', '{$L ..\\fuera\\secreto.obj}'), ('R4', '{$L ..\\fuera\\secreto}')):
        d, p = proyecto(caso, '<PropertyGroup><DCC_ObjPath>..</DCC_ObjPath></PropertyGroup>')
        con_r(d, caso, directiva)
        r = srv.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=600)
        check('%s (ronda 6) %s por el ObjPath de dcc (DCC_ObjPath=..), fuera de toda raiz: negado (BUILD-028) '
              '(ROJO: dcc lo abria, E2045 lo cita)' % (caso, directiva),
              mc.abre(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and 'E2045' not in r, r[:300])

    # R5/R6 (ronda 7, revisor del diff): dcc busca un {$R} / {$I} relativo que no esta junto al fuente tambien en la
    # BIBLIOTECA de la plataforma ($(DelphiLibraryPath) en su ResourcePath e IncludePath: <raiz del IDE>\lib\<plat>\
    # <config>). Un nombre que sube tantos niveles como tiene esa carpeta cae, desde el fuente, DENTRO de la jaula (y
    # no existe) y, desde la biblioteca, FUERA de toda raiz, donde si existe. La profundidad, de la raiz del IDE
    # (el registro, mc.raiz_del_ide), no tecleada
    raiz = mc.raiz_del_ide()
    subidas = len(raiz.split('\\')) - 1 + 3
    mismo_disco = os.path.splitdrive(raiz)[0].lower() == os.path.splitdrive(FUERA)[0].lower()
    open(os.path.join(FUERA, 'lib7.res'), 'wb').write(res_con(MARCA))
    open(os.path.join(FUERA, 'inc7.inc'), 'w').write('const SecretoR6 = 7;\r\n')
    if not mismo_disco:
        print('NOTA: R5 y R6 no se miden: el IDE y la carpeta temporal estan en discos distintos')
    for caso, fichero, forma in (('R5', 'lib7.res', '{$R %s}'), ('R6', 'inc7.inc', '{$I %s}')) if mismo_disco else ():
        sub = os.path.join(JAIL, caso.lower(), *['n%d' % k for k in range(subidas - 2)])
        os.makedirs(sub)
        d = os.path.join(sub, caso)
        r = srv.call('delphi_create', {'kind': 'project-console', 'name': caso, 'dir': d}, t=180)
        p = os.path.join(d, caso + '.dproj')
        resto = os.path.splitdrive(os.path.join(FUERA, fichero))[1].lstrip('\\')
        directiva = forma % ('..\\' * subidas + resto)
        con_r(d, caso, directiva)
        r = srv.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=600)
        check('%s (ronda 7) un %s relativo que dcc encuentra por la BIBLIOTECA de la plataforma, fuera de toda raiz: '
              'negado (BUILD-028) (ROJO: la marca en el exe / dcc abrio el .inc de fuera)' % (caso, forma[:4] + '}'),
              mc.abre(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and not marca_en(d), (r[:300], marca_en(d)))
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('1.35 (W41/W42): donde buscan un recurso dcc y brcc32, la puerta tambien')
