# -*- coding: utf-8 -*-
"""CFG-042 anunciaba " [CFG-043] + Application.CreateForm" sin escribirlo (Hermes,
informe 1938c sobre la 1.19.2; medido el 15-oct): un form VCL en un proyecto de
CONSOLA entra en la uses y en el .dproj, pero no hay Application.Run ni otro
CreateForm donde colgarlo; CFG-046 lo decia en la linea siguiente y el .dpr no lo
tenia. El mensaje miraba si el form NECESITA CreateForm, no si InsertCreateForm lo
escribio (P9 lo arreglo solo para los paquetes; esto es su gemelo). Ahora CFG-043
sale solo cuando el CreateForm esta en el .dpr.

  F1 create form-vcl en un proyecto de consola: sin CFG-043, con CFG-046, y el .dpr
     sin CreateForm (ROJO en produccion)
  F2 add-unit de un form existente en otro proyecto de consola: lo mismo (ROJO)
  C1 control: form-vcl en un proyecto VCL: CFG-043 y el CreateForm en el .dpr
  V1 un form cuya unidad NO declara su variable global (revisor de la 1.38): add-unit no escribe el CreateForm, lo
     dice (CFG-180) y el proyecto compila (ROJO: lo escribia con el Name del designer y dcc daba E2003)
  V2 ...y si la variable se llama de otra forma, el CreateForm lleva la que hay

Uso:  python tests/python/test_createform_consola_1193.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('createform_consola_1193')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='createform-consola', t=180)


def crea(**kw):
    return s.call('delphi_create', kw, t=180)


def dpr(carpeta, nombre):
    return open(os.path.join(JAIL, carpeta, nombre + '.dpr'), encoding='utf-8-sig').read()


try:
    crea(kind='project-console', name='PCons1', dir=os.path.join(JAIL, 'cons1'))
    r = crea(kind='form-vcl', name='UFrmCons', project=os.path.join(JAIL, 'cons1', 'PCons1.dproj'))
    d = dpr('cons1', 'PCons1')
    check('F1 create form-vcl en un proyecto de consola: sin CFG-043, con CFG-046, y el .dpr sin CreateForm',
          not mc.fallo(r) and mc.es(r, 'SN_UNIT_ADDED_FORM_FMT') and not mc.es(r, 'SN_UNIT_CREATEFORM') and mc.es(r, 'SN_UNIT_NO_RUN_ANCHOR')
          and 'CreateForm' not in d and 'UFrmCons' in d, (r[:700], d[:400]))

    crea(kind='project-console', name='PCons2', dir=os.path.join(JAIL, 'cons2'))
    r = s.call('delphi_config', {'command': 'add-unit',
                                 'project': os.path.join(JAIL, 'cons2', 'PCons2.dproj'),
                                 'path': os.path.join(JAIL, 'cons1', 'UFrmCons.pas')}, t=180)
    d = dpr('cons2', 'PCons2')
    check('F2 add-unit de un form existente en otro proyecto de consola: sin CFG-043, el .dpr sin CreateForm',
          not mc.fallo(r) and mc.es(r, 'SN_UNIT_ADDED_FORM_FMT') and not mc.es(r, 'SN_UNIT_CREATEFORM') and mc.es(r, 'SN_UNIT_NO_RUN_ANCHOR')
          and 'CreateForm' not in d and 'UFrmCons' in d, (r[:700], d[:400]))

    crea(kind='project-vcl', name='PVcl', dir=os.path.join(JAIL, 'vcl'))
    r = crea(kind='form-vcl', name='UFrmVcl', project=os.path.join(JAIL, 'vcl', 'PVcl.dproj'))
    d = dpr('vcl', 'PVcl')
    check('C1 control: form-vcl en un proyecto VCL: CFG-043 y el CreateForm en el .dpr',
          not mc.fallo(r) and mc.es(r, 'SN_UNIT_CREATEFORM') and 'Application.CreateForm(TFormUFrmVcl' in d,
          (r[:700], d[:600]))

    # V1, V2: la variable global del form, quitada o con otro nombre
    VCL = os.path.join(JAIL, 'vcl')
    PVCL = os.path.join(VCL, 'PVcl.dproj')

    def con_variable(nombre, quita, pon):
        """Un form nuevo del proyecto, fuera de el y con su linea de variable cambiada: (su .pas, la linea)."""
        r = crea(kind='form-vcl', name=nombre, project=PVCL)
        assert not mc.fallo(r), r
        r = s.call('delphi_config', {'command': 'remove-unit', 'project': PVCL, 'path': os.path.join(VCL, nombre + '.pas')}, t=180)
        assert not mc.fallo(r), r
        p = os.path.join(VCL, nombre + '.pas')
        t = open(p, encoding='utf-8-sig').read()
        linea = '  Form%s: TForm%s;' % (nombre, nombre)
        assert quita in t and linea in t, t
        mc.escribe_bytes(p, t.replace(quita, pon).replace('\n', '\r\n').encode('utf-8-sig'))
        return p

    def construye():
        return mc.como_json(s.call('delphi_build', {'project': PVCL, 'platform': 'Win64'}, t=300) or '') or {}
    p = con_variable('USinVar', 'var\n  FormUSinVar: TFormUSinVar;\n\n', '')
    r = s.call('delphi_config', {'command': 'add-unit', 'project': PVCL, 'path': p}, t=180)
    d = dpr('vcl', 'PVcl')
    check('V1 add-unit de un form sin su variable global: sin CreateForm, y lo dice (CFG-180)',
          not mc.fallo(r) and mc.es(r, 'SN_UNIT_SIN_VARIABLE_FMT') and not mc.es(r, 'SN_UNIT_CREATEFORM')
          and 'USinVar' in d and 'CreateForm(TFormUSinVar' not in d, (r[:500], d[:600]))
    j = construye()
    check('V1 ...y el proyecto compila (ROJO: E2003 por el CreateForm con el Name del designer)', j.get('success') is True,
          str(j.get('errors'))[:400])
    p = con_variable('UOtraVar', '  FormUOtraVar: TFormUOtraVar;', '  LaMia: TFormUOtraVar;')
    r = s.call('delphi_config', {'command': 'add-unit', 'project': PVCL, 'path': p}, t=180)
    d = dpr('vcl', 'PVcl')
    check('V2 la variable con otro nombre: el CreateForm lleva la que la unidad declara',
          not mc.fallo(r) and mc.es(r, 'SN_UNIT_CREATEFORM') and 'Application.CreateForm(TFormUOtraVar, LaMia);' in d, (r[:500], d[:700]))
    j = construye()
    check('V2 ...y compila', j.get('success') is True, str(j.get('errors'))[:400])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('CFG-043 solo cuando el CreateForm se escribe 1.19.3 (Hermes 1938c)')
