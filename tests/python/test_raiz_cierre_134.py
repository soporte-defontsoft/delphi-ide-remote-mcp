# -*- coding: utf-8 -*-
"""Cierre de la 1.34 (revisores del 15-dic-2026, antes del ritual): el renombrado de la RAIZ de un form (C4)
visto por los revisores del diff y de las descripciones. Cada caso, ROJO contra el build anterior al arreglo
(el desplegado el 14-dic, exe 79903EC2) o cerrado por medida.

  T1 un proyecto Demo\\ dentro de la carpeta de otro, los dos con UMain/TFormMain: renombrar la raiz del de
     fuera reescribia la cabecera del form del de DENTRO (otro proyecto: otro simbolo). MEDIDO en vivo el
     15-dic (test-mcp-server\\Vivo134\\T1). Ahora un designer ajeno entra solo si su unidad es de un proyecto
     que lista la nuestra o el motor confirmo cambios en ella, y su raiz nunca
  D1 un data module SIN variable global: los 'DM.Popup1' de otro form se quedaban (solo se buscaban por el
     rename de la variable)
  D2 'PopupParent = FormMain' en otro form (el form por su Name, o un enumerado que se escribe igual): se
     aplicaba y quedaba roto (aviso en designerKept). Ahora no aplicable (RENAME-033), nada escrito
  D3 el .dpr con una entrada COMENTADA de la misma unidad antes de la real, y una ruta con comilla doblada
     ('David''s'): el {Name} del .dpr y el <Form> del .dproj se quedaban viejos
  D4 otra clase con un campo del tipo del form ANTES de la variable: VariableDeLaClase tomaba el campo y la
     variable global no se renombraba
  D6 el apply de un nombre ilegal: la respuesta sin applied=false
  D7 solo las mayusculas (FormMain -> FORMMAIN): dos negativas enganosas; ahora RENAME-015 sola
  T7 set prop=Name con el valor entre comillas ('Ajeno2'): RENAME-013 ("no es un identificador"); un
     componente lo toma (NombreDeValor)
  T14 rename_symbol a una clase sin T: RENAME-025 y ademas RENAME-019 ("usa esta tool sobre la clase")

Uso:  python tests/python/test_raiz_cierre_134.py [ruta-a-DelphiLspMcp.exe]
"""
import hashlib
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('raiz_cierre_134')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None,
                   con_render=True)  # insertar un no visual (TPopupMenu) lo juzga el ayudante
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
BOM = b'\xef\xbb\xbf'


def cambia(p, patron, nuevo):
    """Una sustitucion (regex) en un fuente del fixture, con su BOM si lo tenia."""
    b = open(p, 'rb').read()
    bom = b.startswith(BOM)
    s = (b[3:] if bom else b).decode('utf-8')
    s2, n = re.subn(patron, nuevo, s, count=1)
    assert n == 1, (p, patron, s[:600])
    open(p, 'wb').write((BOM if bom else b'') + s2.encode('utf-8'))


def huellas(raiz):
    out = {}
    for d, dirs, fs in os.walk(raiz):
        dirs[:] = [x for x in dirs if x not in (mc.PAPELERA, 'Win32', 'Win64', '__history', '__recovery')]
        for f in fs:
            if f.endswith(('.pas', '.dpr', '.dfm', '.fmx', '.dproj')):
                p = os.path.join(d, f)
                out[p] = hashlib.sha256(open(p, 'rb').read()).hexdigest()
    return out


def posicion(p, linea):
    for i, l in enumerate(mc.lee(p).split('\r\n')):
        if l.strip() == linea:
            return i, len(l) - len(l.lstrip())
    raise AssertionError('no esta %r en %s' % (linea, p))


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='raiz-cierre-134', t=300)
call = srv.call
J = mc.como_json


def crea(kind, name, **kw):
    r = call('delphi_create', dict(kind=kind, name=name, **kw))
    assert not mc.fallo(r), r
    return r


def raiz(dfm, viejo, nuevo):
    return call('delphi_designer', {'command': 'set', 'path': dfm, 'component': viejo, 'prop': 'Name',
                                    'value': nuevo})


try:
    tablas = mc.espera_tablas(call)
    check('fixture: las tablas del disenador listas', all(mc.tabla_lista(r) for _, r in tablas),
          [r[:160] for _, r in tablas])

    # ---- T1: el form de OTRO proyecto con la misma clase ----
    T1 = os.path.join(JAIL, 'T1')
    DEMO = os.path.join(T1, 'Demo')
    crea('project-vcl', 'T1Fuera', dir=T1)
    crea('project-vcl', 'T1Demo', dir=DEMO)
    demo = huellas(DEMO)
    r = raiz(os.path.join(T1, 'UMain.dfm'), 'FormMain', 'Principal')
    check('T1 la raiz renombrada, y el form de OTRO proyecto (Demo\\UMain, su TFormMain) intacto (ROJO: su '
          'cabecera pasaba a TPrincipal)',
          J(r).get('applied') is True and mc.lee(os.path.join(T1, 'UMain.dfm')).startswith('object Principal: TPrincipal')
          and huellas(DEMO) == demo, (r[:500], mc.lee(os.path.join(DEMO, 'UMain.dfm'))[:60]))

    # ---- D1: un data module sin variable global; otro form lo nombra por su Name ----
    D1 = os.path.join(JAIL, 'D1')
    crea('project-vcl', 'D1App', dir=D1)
    DP1 = os.path.join(D1, 'D1App.dproj')
    crea('datamodule', 'UDatos', formname='DM', project=DP1)
    crea('form-vcl', 'UForm2', formname='Form2', project=DP1)
    cambia(os.path.join(D1, 'UDatos.pas'), r'var\r\n\s+DM: TDM;\r\n', '')
    r = call('delphi_designer', {'command': 'insert', 'path': os.path.join(D1, 'UDatos.dfm'),
                                 'classname': 'TPopupMenu', 'component': 'Popup1'})
    assert not mc.fallo(r), r
    r = call('delphi_designer', {'command': 'insert', 'path': os.path.join(D1, 'UForm2.dfm'),
                                 'classname': 'TButton', 'component': 'Button1'})
    assert not mc.fallo(r), r
    cambia(os.path.join(D1, 'UForm2.dfm'), r'object Button1: TButton\r\n', 'object Button1: TButton\r\n    PopupMenu = DM.Popup1\r\n')
    r = raiz(os.path.join(D1, 'UDatos.dfm'), 'DM', 'Datos')
    f2 = mc.lee(os.path.join(D1, 'UForm2.dfm'))
    check('D1 sin variable global: el DM.Popup1 de otro form pasa a Datos.Popup1 (ROJO: se quedaba)',
          J(r).get('applied') is True and 'PopupMenu = Datos.Popup1' in f2 and 'DM.Popup1' not in f2,
          (r[:500], [l for l in f2.split('\r\n') if 'Popup' in l]))

    # ---- D2: el form por su Name a secas en otro form ----
    D2 = os.path.join(JAIL, 'D2')
    crea('project-vcl', 'D2App', dir=D2)
    crea('form-vcl', 'UForm2', formname='Form2', project=os.path.join(D2, 'D2App.dproj'))
    cambia(os.path.join(D2, 'UForm2.dfm'), r'object Form2: TForm2\r\n', 'object Form2: TForm2\r\n  PopupParent = FormMain\r\n')
    antes = huellas(D2)
    r = raiz(os.path.join(D2, 'UMain.dfm'), 'FormMain', 'Principal')
    check('D2 PopupParent = FormMain en otro form: no aplicable (RENAME-033, dice donde) y nada escrito (ROJO: '
          'se aplicaba y la referencia quedaba rota)',
          J(r).get('applied') is False and 'SR_RENAME_RAIZ_VALOR_DESNUDO_FMT' in mc.catalogo()
          and mc.es(r, 'SR_RENAME_RAIZ_VALOR_DESNUDO_FMT') and 'UForm2.dfm' in r
          and huellas(D2) == antes, r[:600])

    # ---- D3: el .dpr con una entrada comentada antes, y una ruta con comilla ----
    D3 = os.path.join(JAIL, 'D3')
    crea('project-vcl', 'D3App', dir=D3)
    DPR3 = os.path.join(D3, 'D3App.dpr')
    cambia(DPR3, r'uses\r\n', "uses\r\n  // UMain in 'viejo\\\\UMain.pas' {FormMain},\r\n")
    r = raiz(os.path.join(D3, 'UMain.dfm'), 'FormMain', 'Principal')
    dpr = mc.lee(DPR3)
    check('D3 una entrada comentada antes de la real: el {Name} de la real y el <Form> cambian, el comentario no '
          '(ROJO: se editaba el comentario)',
          J(r).get('applied') is True and "UMain in 'UMain.pas' {Principal}" in dpr and "{FormMain}," in dpr
          and '<Form>Principal</Form>' in mc.lee(os.path.join(D3, 'D3App.dproj')), (r[:400], dpr))
    # (delphi_create no deja una carpeta con comilla; el IDE si: se monta a mano, la entrada como la escribe el IDE)
    crea('form-vcl', 'UOtro', formname='Otro', dir='Sub', project=os.path.join(D3, 'D3App.dproj'))
    os.rename(os.path.join(D3, 'Sub'), os.path.join(D3, "David's"))
    cambia(DPR3, r"'Sub\\UOtro\.pas'", "'David''s\\\\UOtro.pas'")
    cambia(os.path.join(D3, 'D3App.dproj'), r'Include="Sub\\UOtro\.pas"', 'Include="David\'s\\\\UOtro.pas"')
    r = raiz(os.path.join(D3, "David's", 'UOtro.dfm'), 'Otro', 'Ajeno')
    dpr = mc.lee(DPR3)
    check("D3 una ruta con comilla ('David''s'): su {Name} y su <Form> cambian (ROJO: la regex cortaba la ruta)",
          J(r).get('applied') is True and '{Ajeno}' in dpr and '{Otro}' not in dpr
          and '<Form>Ajeno</Form>' in mc.lee(os.path.join(D3, 'D3App.dproj')),
          (r[:400], [l for l in dpr.split('\r\n') if 'UOtro' in l]))

    # ---- D4: un campo del tipo del form en otra clase, antes de la variable ----
    D4 = os.path.join(JAIL, 'D4')
    crea('project-vcl', 'D4App', dir=D4)
    PAS4 = os.path.join(D4, 'UMain.pas')
    cambia(PAS4, r'  end;\r\n\r\nvar', '  end;\r\n\r\n  TWorker = class\r\n    FOwner: TFormMain;\r\n  end;\r\n\r\nvar')
    r = raiz(os.path.join(D4, 'UMain.dfm'), 'FormMain', 'Principal')
    pas = mc.lee(PAS4)
    check('D4 la variable global se renombra aunque otra clase tenga antes un campo de ese tipo (ROJO: tomaba '
          'FOwner)',
          J(r).get('applied') is True and (J(r).get('form') or {}).get('variable') == 'FormMain'
          and 'Principal: TPrincipal;' in pas and 'FOwner: TPrincipal;' in pas, (r[:400], pas))

    # ---- D6: el apply de un nombre ilegal ----
    l0, c0 = posicion(PAS4, 'TPrincipal = class(TForm)')
    r = call('delphi_rename_symbol', {'path': PAS4, 'line': l0, 'character': c0 + 2, 'newname': 'TBegin',
                                      'mode': 'apply'})
    check('D6 apply de TBegin (Begin, reservada): applied=false en la respuesta (ROJO: no venia)',
          J(r).get('applied') is False and mc.es(r, 'SR_RENAME_RESERVED_FMT'), r[:400])

    # ---- D7: solo las mayusculas ----
    antes = huellas(D4)
    r = raiz(os.path.join(D4, 'UMain.dfm'), 'Principal', 'PRINCIPAL')
    check('D7 solo las mayusculas: RENAME-015 sola, nada escrito (ROJO: SAME_NAME y COLLISION)',
          mc.es(r, 'SR_RENAME_SAME_NAME') and not mc.es(r, 'SR_RENAME_COLLISION_FMT') and huellas(D4) == antes, r[:500])

    # ---- T7: el valor entre comillas ----
    r = raiz(os.path.join(D3, "David's", 'UOtro.dfm'), 'Ajeno', "'Ajeno2'")
    check("T7 set prop=Name value='Ajeno2' (entre comillas, como un componente lo toma): renombrado (ROJO: "
          'RENAME-013)',
          J(r).get('applied') is True and (J(r).get('form') or {}).get('newName') == 'Ajeno2', r[:400])

    # ---- T14: la clase sin T ----
    l0, c0 = posicion(PAS4, 'TPrincipal = class(TForm)')
    r = call('delphi_rename_symbol', {'path': PAS4, 'line': l0, 'character': c0 + 2, 'newname': 'Xyz'})
    check('T14 rename_symbol a una clase de form sin T: RENAME-025, sin RENAME-019 detras (ROJO: las dos)',
          mc.es(r, 'SR_RENAME_RAIZ_SIN_T_FMT') and not mc.es(r, 'SR_RENAME_DESIGNER_FMT'), r[:600])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('el renombrado de la raiz, cierre de la 1.34 (T1, D1-D4, D6, D7, T7, T14)')
