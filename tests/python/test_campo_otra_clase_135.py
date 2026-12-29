"""1.35: check-binding juzga la CLASE del campo publicado de cada componente.

Medido con David en el IDE el 17-dic-2026: cambiada a mano la clase de un componente en el .fmx
(TRectangle -> TCalloutRectangle), al escribir el form el IDE pide "Field FormMain.Rectangle3 should
be of type FMX.Objects.TCalloutRectangle but is declared as TRectangle. Correct the declaration?",
tambien con un campo de una antepasada. Al cargar, TComponent.SetReference pone el objeto en el campo
sin mirar su tipo (Field^ := Self, System.Classes): compila y carga, y con una clase de otra linea el
codigo lee la memoria de otra clase. Hasta hoy check-binding decia "Form and class MATCH" y el README
lo declaraba como no resuelto. Un agente que cambia la clase con delphi_edit (el camino para otra
linea: set prop=ClassName la niega con DSGN-268) no lo veia.

  F0 (guarda) el form recien hecho: clean, ninguna en fieldsOfAnotherClass
  F1 delphi_edit de un TButton a TBitBtn (otra linea) en el .dfm: su aviso tras escribir, check-binding
     la lista con el texto de otra clase, la unidad que el uses no tiene (Vcl.Buttons, adduses) y clean
     false, lint tambien (ROJO contra 9f869f66: clean)
  F2 delphi_edit de un TEdit a TSearchBox (desciende): el texto de la antepasada con Vcl.WinXCtrls,
     clean false (ROJO)
  F3 (guarda) lo que dicen, al pie de la letra: declarados como lo pide el IDE (uno con su unidad
     delante, Vcl.WinXCtrls.TSearchBox) y adduses de sus unidades en el interface: clean otra vez y el
     proyecto COMPILA (el consejo esta entero: el IDE no limpia los uses y la clase nueva puede ser de
     otra unidad; David, 17-dic-2026)
  F5 la unidad de su clase solo en el uses de la IMPLEMENTACION: el aviso dice moverla (el texto de insert,
     SF_DESIGNER_USES_EN_IMPL_FMT), no adduses al interface, que no la pondria (ROJO contra 78a0b9d2: miraba
     los dos uses y no la nombraba; B14 de la 1.35)
  F4 FMX, el caso medido en el IDE: TRectangle -> TCalloutRectangle a mano, el de la antepasada y sin
     adduses (FMX.Objects ya esta: solo la pide si falta); y a TPanel, el de otra clase, con FMX.StdCtrls
     si el uses no la tiene (ROJO)
"""
import atexit
import glob
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('campo_otra_clase_135')
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
FMX = os.path.join(JAIL, 'fmx')
os.makedirs(VCL)
os.makedirs(FMX)
atexit.register(mc.borra, BASE)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='campo-otra-clase-135', t=300)
OTRA = mc.patron_de_formato('SF_DSGN_CAMPO_DE_OTRA_CLASE_FMT')
ANTEPASADA = mc.patron_de_formato('SF_DSGN_CAMPO_DE_ANTEPASADA_FMT')


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def binding(f):
    j = mc.como_json(d(command='check-binding', path=f)) or {}
    return j, j.get('fieldsOfAnotherClass') or []


def cambia_clase(f, nombre, vieja, nueva):
    return s.call('delphi_edit', {'path': f, 'old': 'object %s: %s' % (nombre, vieja),
                                  'new': 'object %s: %s' % (nombre, nueva)}, t=300)


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Cv', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    P = F[:-4] + '.pas'
    r = d(command='insert', path=F, items=[{'classname': 'TButton', 'component': 'Boton'},
                                           {'classname': 'TEdit', 'component': 'Entrada', 'props': 'Top=60'}])
    check('fixture: un boton y un edit', not mc.fallo(r) and 'object Entrada: TEdit' in mc.lee(F), r[:300])

    # F0 (guarda)
    j, l = binding(F)
    check('F0 (guarda) el form recien hecho: clean y ninguna de otra clase', j.get('clean') is True and not l,
          str(j)[:400])

    # F1
    r = cambia_clase(F, 'Boton', 'TButton', 'TBitBtn')
    j, l = binding(F)
    lint = d(command='lint', path=F)
    check('F1 delphi_edit de TButton a TBitBtn (otra linea): su aviso tras escribir, check-binding la lista con el '
          'texto de otra clase y clean false, lint tambien (ROJO contra 9f869f66: clean)',
          not mc.fallo(r) and re.search(OTRA, r) and 'Boton' in r and j.get('clean') is False and len(l) == 1
          and re.search(OTRA, l[0]) and l[0].startswith('Boton: TBitBtn') and 'adduses=Vcl.Buttons' in l[0]
          and re.search(OTRA, lint),
          (r[:600], l, lint[:400]))

    # F2
    r = cambia_clase(F, 'Entrada', 'TEdit', 'TSearchBox')
    j, l = binding(F)
    de = [x for x in l if x.startswith('Entrada')]
    check('F2 delphi_edit de TEdit a TSearchBox (desciende): el texto de la antepasada, clean false (ROJO)',
          not mc.fallo(r) and j.get('clean') is False and len(de) == 1 and re.search(ANTEPASADA, de[0])
          and not re.search(OTRA, de[0]) and 'adduses=Vcl.WinXCtrls' in de[0], (r[:400], l))

    # F3 (guarda)
    r = s.call('delphi_edit', {'path': P, 'edits': [
        {'old': 'Boton: TButton;', 'new': 'Boton: TBitBtn;'},
        {'old': 'Entrada: TEdit;', 'new': 'Entrada: Vcl.WinXCtrls.TSearchBox;'}]}, t=300)
    ru = s.call('delphi_edit', {'path': P, 'adduses': 'Vcl.Buttons;Vcl.WinXCtrls', 'section': 'interface'}, t=300)
    j, l = binding(F)
    rb = mc.como_json(s.call('delphi_build', {'project': os.path.join(VCL, 'Cv.dproj'), 'platform': 'Win64',
                                             'config': 'Debug'}, t=600)) or {}
    check('F3 (guarda) lo que dicen, al pie de la letra (campos y adduses en el interface): clean otra vez y el '
          'proyecto compila', not mc.fallo(r) and not mc.fallo(ru) and j.get('clean') is True and not l
          and rb.get('success') is True, (r[:300], ru[:300], str(j)[:300], str(rb)[:400]))

    # F5
    rq = s.call('delphi_edit', {'path': P, 'removeuses': 'Vcl.Buttons', 'section': 'interface'}, t=300)
    ra = s.call('delphi_edit', {'path': P, 'adduses': 'Vcl.Buttons', 'section': 'implementation'}, t=300)
    rc = s.call('delphi_edit', {'path': P, 'old': 'Boton: TBitBtn;', 'new': 'Boton: TButton;'}, t=300)
    j, l = binding(F)
    de = [x for x in l if x.startswith('Boton')]
    check('F5 la unidad solo en el uses de la implementacion: el aviso dice moverla (el texto de insert), no '
          'adduses al interface (ROJO contra 78a0b9d2: no la nombraba)',
          not mc.fallo(rq) and not mc.fallo(ra) and not mc.fallo(rc) and len(de) == 1
          and re.search(mc.patron_de_formato('SF_DESIGNER_USES_EN_IMPL_FMT'), de[0]) and 'Vcl.Buttons' in de[0]
          and 'adduses=Vcl.Buttons' not in de[0], (rq[:200], ra[:200], rc[:200], l))

    # F4 (FMX)
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Cf', 'dir': FMX})
    G = (glob.glob(os.path.join(FMX, '*.fmx')) or [''])[0]
    r = d(command='insert', path=G, items=[{'classname': 'TRectangle', 'component': 'Rectangle3'}])
    check('fixture F4: un TRectangle', not mc.fallo(r) and 'object Rectangle3: TRectangle' in mc.lee(G), r[:300])
    r = cambia_clase(G, 'Rectangle3', 'TRectangle', 'TCalloutRectangle')
    j, l = binding(G)
    check('F4 FMX, el caso medido en el IDE (TRectangle -> TCalloutRectangle a mano): el texto de la antepasada '
          'y sin adduses: FMX.Objects ya esta (ROJO)', not mc.fallo(r) and j.get('clean') is False and len(l) == 1
          and re.search(ANTEPASADA, l[0]) and 'adduses' not in l[0], (r[:300], l))
    r = cambia_clase(G, 'Rectangle3', 'TCalloutRectangle', 'TPanel')
    j, l = binding(G)
    falta = re.search(r'\bFMX\.StdCtrls\b', mc.lee(G[:-4] + '.pas')) is None
    check('F4 ...y a TPanel: el de otra clase, con FMX.StdCtrls si el uses no la tiene (ROJO)', not mc.fallo(r)
          and j.get('clean') is False and len(l) == 1 and re.search(OTRA, l[0]) and 'TRectangle' in l[0]
          and ('adduses=FMX.StdCtrls' in l[0]) == falta, (r[:300], l, falta))
finally:
    s.cierra()

mc.fin('1.35: check-binding juzga la clase del campo de cada componente')
