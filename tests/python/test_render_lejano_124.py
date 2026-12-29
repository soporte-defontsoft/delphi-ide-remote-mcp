# -*- coding: utf-8 -*-
"""V120b de la 1.24: un ancestro o un frame en OTRA carpeta del proyecto salia a medias
(RENDER-010 y DSGN-143 en el juez, sustituido el frame): el ayudante solo ve los forms de
la carpeta del suyo. Ahora, si dice que le falto una clase y el proyecto la tiene, el
servidor le lleva ese form, juzgado como un hermano.

  L1 un form heredado de un ancestro de otra carpeta se dibuja entero
  L2 un frame inline de otra carpeta tambien
  L3 el juez del orden lo juzga y escribe (era DSGN-143)
  L4 el literal de un ancestro lejano se juzga como el de un hermano
  L5 lo que el form trae de otra carpeta no se escribe nunca en ella
  L6 ...con READ= en la ruta real: si volviera con la de la carpeta del form, el set de L3
     no encontraria lo leido y se negaria (CambioEnLoLeido)
  L7 sin proyecto que lo liste, sigue a medias y lo dice
  L8 con otro proyecto al lado, solo manda el que lista la unidad: su copia de otro no se trae
  L9 un ancestro fuera de lo que la sesion lee no entra, y no sale nada suyo
  L10 una copia sola junto al form, con el original en otra carpeta: se dibuja el original
  L11 el frame que nombra el ancestro lo decide el uses del ancestro, no el del form pedido
  L12 un frame lejano que se contiene a si mismo ya no tumba al ayudante (1.25.1): RENDER-026 y el resto dibujado
  L13 lo que se trae hace fallar al ayudante: el form a medias que ya salio, y lo dice (DSGN-181). De
      andamio, la segunda vuelta del ayudante suspendida hasta su plazo: el ciclo de L12 ya no la tumba
  L14 (1.27) una cadena de CUATRO ancestros, cada uno en su carpeta: el form entero. Era una vuelta del
      ayudante por eslabon con tope de tres, y salia a medias (los ejemplos de FireDAC y de Skia4Delphi)

ROJO contra un build sin el arreglo: L1, L2, L3 y L4; L14 contra la 1.26 (tope de tres vueltas).

Uso:  python tests/python/test_render_lejano_124.py [ruta-a-DelphiLspMcp.exe]
"""
import json
import os
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

SIN_ANCESTRO = 'SN_RENDER_ANCESTRO_SIN_FICHERO_FMT'
BASE = mc.carpeta('render_lejano_124')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
os.makedirs(JAIL)
os.makedirs(FUERA)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)


def escribe(raiz, rel, texto):
    ruta = os.path.join(raiz, rel)
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    open(ruta, 'wb').write(texto.replace('\n', '\r\n').encode('ascii'))
    return ruta


def unidad(nombre, clase, padre, usos, campos=''):
    return ('unit %s;\n\ninterface\n\nuses\n  %s;\n\ntype\n  %s = class(%s)\n%s  end;\n\n'
            'implementation\n\n{$R *.dfm}\n\nend.\n' % (nombre, usos, clase, padre, campos))


def dpr(nombre, entradas):
    usos = ',\n  '.join(entradas)
    return 'program %s;\n\nuses\n  Vcl.Forms,\n  %s;\n\nbegin\nend.\n' % (nombre, usos)


USOS = 'System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls'
BOTON = "  object %s: TButton\n    Left = %d\n    Top = 8\n    Width = 75\n    Height = 25\n    Caption = '%s'\n    TabOrder = %d\n  end\n"

# ---- el proyecto: forms\ hereda de base\ y lleva un frame de frames\
APP = os.path.join(JAIL, 'app')
escribe(APP, 'App.dpr', dpr('App', ["UHija in 'forms\\UHija.pas' {FormHija}", "UBase in 'base\\UBase.pas' {FormBase}",
                                    "UFr in 'frames\\UFr.pas' {Frame1: TFrame}", "UMalo in 'base\\UMalo.pas' {FormMalo}",
                                    "UHijaMala in 'forms\\UHijaMala.pas' {FormHijaMala}"]))
escribe(APP, 'base\\UBase.pas', unidad('UBase', 'TFormBase', 'TForm', USOS, '    ButtonBase: TButton;\n'))
escribe(APP, 'base\\UBase.dfm', "object FormBase: TFormBase\n  Left = 0\n  Top = 0\n  Caption = 'Base'\n  ClientHeight = 200\n  ClientWidth = 400\n"
        + BOTON % ('ButtonBase', 8, 'Base', 0) + 'end\n')
escribe(APP, 'frames\\UFr.pas', unidad('UFr', 'TFrame1', 'TFrame', USOS, '    LabelF: TLabel;\n'))
escribe(APP, 'frames\\UFr.dfm', "object Frame1: TFrame1\n  Left = 0\n  Top = 0\n  Width = 200\n  Height = 60\n"
        "  object LabelF: TLabel\n    Left = 8\n    Top = 8\n    Width = 50\n    Height = 15\n    Caption = 'Marco'\n  end\nend\n")
escribe(APP, 'forms\\UHija.pas', unidad('UHija', 'TFormHija', 'TFormBase', USOS + ', UBase, UFr',
                                        '    ButtonA: TButton;\n    ButtonB: TButton;\n    Frame11: TFrame1;\n'))
HIJA = escribe(APP, 'forms\\UHija.dfm', "inherited FormHija: TFormHija\n  Caption = 'Hija'\n"
               + BOTON % ('ButtonA', 90, 'A', 1) + BOTON % ('ButtonB', 170, 'B', 2)
               + "  inline Frame11: TFrame1\n    Left = 8\n    Top = 60\n    TabOrder = 3\n  end\nend\n")
# un ancestro lejano con un literal bajo Windows, y su hija
SIS = os.path.join(os.environ['WINDIR'], 'win.ini')
escribe(APP, 'base\\UMalo.pas', unidad('UMalo', 'TFormMalo', 'TForm', USOS))
escribe(APP, 'base\\UMalo.dfm', "object FormMalo: TFormMalo\n  Left = 0\n  Top = 0\n  Caption = '%s'\n  ClientHeight = 200\n  ClientWidth = 400\nend\n" % SIS)
escribe(APP, 'forms\\UHijaMala.pas', unidad('UHijaMala', 'TFormHijaMala', 'TFormMalo', USOS + ', UMalo'))
HIJAMALA = escribe(APP, 'forms\\UHijaMala.dfm', "inherited FormHijaMala: TFormHijaMala\n  Caption = 'HM'\nend\n")

# ---- L10: en forms\ una copia de lo de base\, que se queda sola
COPIA = os.path.join(JAIL, 'copia')
escribe(COPIA, 'App2.dpr', dpr('App2', ["UHijaC in 'forms\\UHijaC.pas' {FormHijaC}", "UBaseC in 'base\\UBaseC.pas' {FormBaseC}"]))
escribe(COPIA, 'base\\UBaseC.pas', unidad('UBaseC', 'TFormBaseC', 'TForm', USOS, '    ButtonBase: TButton;\n'))
escribe(COPIA, 'base\\UBaseC.dfm', "object FormBaseC: TFormBaseC\n  Left = 0\n  Top = 0\n  Caption = 'B'\n  ClientHeight = 200\n  ClientWidth = 400\n"
        + BOTON % ('ButtonBase', 111, 'Original', 0) + 'end\n')
escribe(COPIA, 'forms\\UBaseC - copia.pas', unidad('UBaseC', 'TFormBaseC', 'TForm', USOS, '    ButtonBase: TButton;\n'))
escribe(COPIA, 'forms\\UBaseC - copia.dfm', "object FormBaseC: TFormBaseC\n  Left = 0\n  Top = 0\n  Caption = 'C'\n  ClientHeight = 200\n  ClientWidth = 400\n"
        + BOTON % ('ButtonBase', 222, 'Copia', 0) + 'end\n')
escribe(COPIA, 'forms\\UHijaC.pas', unidad('UHijaC', 'TFormHijaC', 'TFormBaseC', USOS + ', UBaseC'))
HIJAC = escribe(COPIA, 'forms\\UHijaC.dfm', "inherited FormHijaC: TFormHijaC\n  Caption = 'HC'\nend\n")

# ---- L11: el frame lo nombra el ancestro; en la carpeta, el suyo y una copia
CADENA = os.path.join(JAIL, 'cadena')
MARCO = "object %s: TMarcoN\n  Left = 0\n  Top = 0\n  Width = 200\n  Height = 60\n  object LabelF: TLabel\n    Left = %d\n    Top = 8\n    Width = 50\n    Height = 15\n    Caption = 'M'\n  end\nend\n"
escribe(CADENA, 'UMarcoN.pas', unidad('UMarcoN', 'TMarcoN', 'TFrame', USOS, '    LabelF: TLabel;\n'))
escribe(CADENA, 'UMarcoN.dfm', MARCO % ('MarcoN', 33))
escribe(CADENA, 'UMarcoN - copia.pas', unidad('UMarcoN', 'TMarcoN', 'TFrame', USOS, '    LabelF: TLabel;\n'))
escribe(CADENA, 'UMarcoN - copia.dfm', MARCO % ('MarcoN', 44))
escribe(CADENA, 'UBaseN.pas', unidad('UBaseN', 'TFormBaseN', 'TForm', USOS + ', UMarcoN', '    MarcoN1: TMarcoN;\n'))
escribe(CADENA, 'UBaseN.dfm', "object FormBaseN: TFormBaseN\n  Left = 0\n  Top = 0\n  Caption = 'B'\n  ClientHeight = 200\n  ClientWidth = 400\n"
        "  inline MarcoN1: TMarcoN\n    Left = 0\n    Top = 0\n    TabOrder = 0\n  end\nend\n")
escribe(CADENA, 'UHijaN.pas', unidad('UHijaN', 'TFormHijaN', 'TFormBaseN', USOS + ', UBaseN'))
HIJAN = escribe(CADENA, 'UHijaN.dfm', "inherited FormHijaN: TFormHijaN\n  Caption = 'HN'\nend\n")

# ---- L12: el form dibuja a medias y el frame lejano, que se contiene a si mismo, tumba al ayudante
ROTO = os.path.join(JAIL, 'roto')
escribe(ROTO, 'Ro.dpr', dpr('Ro', ["UHijaR in 'forms\\UHijaR.pas' {FormHijaR}", "UMalF in 'frames\\UMalF.pas' {MalF: TFrame}"]))
escribe(ROTO, 'frames\\UMalF.pas', unidad('UMalF', 'TMalF', 'TFrame', USOS))
escribe(ROTO, 'frames\\UMalF.dfm', "object MalF: TMalF\n  Left = 0\n  Top = 0\n  Width = 200\n  Height = 60\n  inline Yo: TMalF\n    Left = 0\n    Top = 0\n    TabOrder = 0\n  end\nend\n")
escribe(ROTO, 'forms\\UHijaR.pas', unidad('UHijaR', 'TFormHijaR', 'TForm', USOS + ', UMalF', '    MalF1: TMalF;\n'))
HIJAR = escribe(ROTO, 'forms\\UHijaR.dfm', "object FormHijaR: TFormHijaR\n  Left = 0\n  Top = 0\n  Caption = 'R'\n  ClientHeight = 200\n  ClientWidth = 400\n"
                "  inline MalF1: TMalF\n    Left = 0\n    Top = 0\n    TabOrder = 0\n  end\nend\n")

# ---- L13: el mismo reparto con un frame sano, y la segunda vuelta del ayudante que no acaba
SUSP = os.path.join(JAIL, 'susp')
escribe(SUSP, 'Su.dpr', dpr('Su', ["UHijaS in 'forms\\UHijaS.pas' {FormHijaS}", "UBienF in 'frames\\UBienF.pas' {BienF: TFrame}"]))
escribe(SUSP, 'frames\\UBienF.pas', unidad('UBienF', 'TBienF', 'TFrame', USOS))
escribe(SUSP, 'frames\\UBienF.dfm', "object BienF: TBienF\n  Left = 0\n  Top = 0\n  Width = 200\n  Height = 60\nend\n")
escribe(SUSP, 'forms\\UHijaS.pas', unidad('UHijaS', 'TFormHijaS', 'TForm', USOS + ', UBienF', '    BienF1: TBienF;\n'))
HIJA_SUSP = escribe(SUSP, 'forms\\UHijaS.dfm', "object FormHijaS: TFormHijaS\n  Left = 0\n  Top = 0\n  Caption = 'S'\n  ClientHeight = 200\n  ClientWidth = 400\n"
                "  inline BienF1: TBienF\n    Left = 0\n    Top = 0\n    TabOrder = 0\n  end\nend\n")

# ---- L14: cuatro ancestros, cada uno en su carpeta, y la hija en la suya
CUATRO = os.path.join(JAIL, 'cuatro')
escribe(CUATRO, 'C4.dpr', dpr('C4', ["UHija4 in 'hija\\UHija4.pas' {FormHija4}"] +
                               ["UA%d in 'a%d\\UA%d.pas' {FormA%d}" % (k, k, k, k) for k in range(1, 5)]))
escribe(CUATRO, 'a1\\UA1.pas', unidad('UA1', 'TFormA1', 'TForm', USOS, '    Button1: TButton;\n'))
escribe(CUATRO, 'a1\\UA1.dfm', "object FormA1: TFormA1\n  Left = 0\n  Top = 0\n  Caption = 'A1'\n  ClientHeight = 200\n  ClientWidth = 500\n"
        + BOTON % ('Button1', 8, '1', 0) + 'end\n')
for k in range(2, 5):
    escribe(CUATRO, 'a%d\\UA%d.pas' % (k, k), unidad('UA%d' % k, 'TFormA%d' % k, 'TFormA%d' % (k - 1),
                                                  USOS + ', UA%d' % (k - 1), '    Button%d: TButton;\n' % k))
    escribe(CUATRO, 'a%d\\UA%d.dfm' % (k, k), "inherited FormA%d: TFormA%d\n  Caption = 'A%d'\n" % (k, k, k)
            + BOTON % ('Button%d' % k, 8 + 80 * (k - 1), str(k), k - 1) + 'end\n')
escribe(CUATRO, 'hija\\UHija4.pas', unidad('UHija4', 'TFormHija4', 'TFormA4', USOS + ', UA4', '    ButtonH: TButton;\n'))
HIJA4 = escribe(CUATRO, 'hija\\UHija4.dfm', "inherited FormHija4: TFormHija4\n  Caption = 'H4'\n"
                + BOTON % ('ButtonH', 330, 'H', 4) + 'end\n')

# ---- sin proyecto
SOLA = os.path.join(JAIL, 'sola')
escribe(SOLA, 'base\\UBaseS.pas', unidad('UBaseS', 'TFormBaseS', 'TForm', USOS, '    ButtonBase: TButton;\n'))
escribe(SOLA, 'base\\UBaseS.dfm', "object FormBaseS: TFormBaseS\n  Left = 0\n  Top = 0\n  Caption = 'B'\n  ClientHeight = 200\n  ClientWidth = 400\n"
        + BOTON % ('ButtonBase', 8, 'Base', 0) + 'end\n')
escribe(SOLA, 'forms\\UHijaS.pas', unidad('UHijaS', 'TFormHijaS', 'TFormBaseS', USOS + ', UBaseS'))
HIJAS = escribe(SOLA, 'forms\\UHijaS.dfm', "inherited FormHijaS: TFormHijaS\n  Caption = 'HS'\nend\n")

# ---- el ancestro de un proyecto vive fuera de las raices
PF = os.path.join(JAIL, 'pfuera')
escribe(FUERA, 'UBaseF.pas', unidad('UBaseF', 'TFormBaseF', 'TForm', USOS, '    ButtonBase: TButton;\n'))
escribe(FUERA, 'UBaseF.dfm', "object FormBaseF: TFormBaseF\n  Left = 0\n  Top = 0\n  Caption = 'B'\n  ClientHeight = 200\n  ClientWidth = 400\n"
        + BOTON % ('ButtonBase', 8, 'Base', 0) + 'end\n')
escribe(PF, 'Pf.dpr', dpr('Pf', ["UHijaF in 'forms\\UHijaF.pas' {FormHijaF}", "UBaseF in '%s' {FormBaseF}" % os.path.join(FUERA, 'UBaseF.pas')]))
escribe(PF, 'forms\\UHijaF.pas', unidad('UHijaF', 'TFormHijaF', 'TFormBaseF', USOS + ', UBaseF'))
HIJAF = escribe(PF, 'forms\\UHijaF.dfm', "inherited FormHijaF: TFormHijaF\n  Caption = 'HF'\nend\n")

# ---- otro proyecto al lado, con SU TFormBase: no lista UHija y no decide
OTRO = os.path.join(JAIL, 'otro')
escribe(OTRO, 'Otro.dpr', dpr('Otro', ["UBase in 'base\\UBase.pas' {FormBase}"]))
escribe(OTRO, 'base\\UBase.pas', unidad('UBase', 'TFormBase', 'TForm', USOS, '    ButtonBase: TButton;\n'))
escribe(OTRO, 'base\\UBase.dfm', "object FormBase: TFormBase\n  Left = 0\n  Top = 0\n  Caption = 'Otro'\n  ClientHeight = 200\n  ClientWidth = 400\n"
        + BOTON % ('ButtonBase', 300, 'Otro', 0) + 'end\n')

BASE_BYTES = open(os.path.join(APP, 'base', 'UBase.dfm'), 'rb').read()
FR_BYTES = open(os.path.join(APP, 'frames', 'UFr.dfm'), 'rb').read()


def J(r):
    try:
        return json.loads(r)
    except ValueError:
        return {}


def orden(ruta):
    return [l.split()[1].rstrip(':') for l in open(ruta, encoding='ascii') if l.startswith('  object ') or l.startswith('  inline ')]


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='render-lejano', t=300)
try:
    def preview(path, nombre):
        return srv.call('delphi_designer', {'command': 'preview', 'path': path, 'out': os.path.join(JAIL, nombre)}, t=240)

    r = preview(HIJA, 'h.png')
    j = J(r)
    # ButtonBase (del ancestro), ButtonA, ButtonB y Frame11
    check('L1 heredado de otra carpeta: el form entero, sin sustituidos ni a medias',
          j.get('components') == 4 and not j.get('substituted') and not mc.es(r, SIN_ANCESTRO), r[:700])
    r = srv.call('delphi_designer', {'command': 'preview', 'path': HIJA, 'component': 'Frame11.LabelF',
                                     'out': os.path.join(JAIL, 'fr.png')}, t=240)
    check('L2 el frame de otra carpeta se lee: su LabelF tiene sitio en el form',
          len(J(r).get('componentRect', '').split(',')) == 4 and not J(r).get('substituted'), r[:900])
    r = srv.call('delphi_designer', {'command': 'preview', 'path': HIJA, 'component': 'ButtonBase',
                                     'out': os.path.join(JAIL, 'bb.png')}, t=240)
    check('L8 con otro proyecto al lado y su TFormBase, manda el que lista la unidad',
          J(r).get('componentRect', '').split(',')[:1] == ['8'], r[:500])

    r = srv.call('delphi_designer', {'command': 'set', 'path': HIJA, 'component': 'ButtonB', 'before': 'ButtonA'}, t=240)
    check('L3 el juez del orden lo juzga y escribe (era DSGN-143); lo leido vuelve con su ruta real',
          not mc.fallo(r) and orden(HIJA) == ['ButtonB', 'ButtonA', 'Frame11'], (orden(HIJA), r[:500]))
    check('L5 nada se escribe en la carpeta del ancestro ni en la del frame',
          open(os.path.join(APP, 'base', 'UBase.dfm'), 'rb').read() == BASE_BYTES and
          open(os.path.join(APP, 'frames', 'UFr.dfm'), 'rb').read() == FR_BYTES and
          sorted(os.listdir(os.path.join(APP, 'frames'))) == ['UFr.dfm', 'UFr.pas'], os.listdir(os.path.join(APP, 'frames')))

    r = preview(HIJAMALA, 'm.png')
    check('L4 el literal de un ancestro lejano se juzga como el de un hermano (DSGN-115)', mc.abre(r, 'SR_DESIGNER_LITERAL_FUERA_FMT'), r[:400])

    r = preview(HIJA4, 'h4.png')
    check('L14 cuatro ancestros en cuatro carpetas: el form entero (los cinco botones), sin sustituidos ni a medias',
          J(r).get('components') == 5 and not J(r).get('substituted') and not mc.es(r, SIN_ANCESTRO), r[:700])

    r = preview(HIJAS, 's.png')
    check('L7 sin proyecto que lo liste, a medias y lo dice (RENDER-010)', mc.es(r, SIN_ANCESTRO) and J(r).get('components') == 0, r[:500])

    r = preview(HIJAF, 'f.png')
    check('L9 un ancestro fuera de lo que la sesion lee no entra: a medias (RENDER-010), sin nombrar su boton',
          mc.es(r, SIN_ANCESTRO) and J(r).get('components') == 0 and 'ButtonBase' not in r, r[:500])

    r = srv.call('delphi_designer', {'command': 'preview', 'path': HIJAC, 'component': 'ButtonBase', 'out': os.path.join(JAIL, 'c.png')}, t=240)
    check('L10 una copia sola en la carpeta y el original en otra: se dibuja el original',
          J(r).get('componentRect', '').split(',')[:1] == ['111'], r[:600])
    r = srv.call('delphi_designer', {'command': 'preview', 'path': HIJAN, 'component': 'MarcoN1.LabelF', 'out': os.path.join(JAIL, 'n.png')}, t=240)
    check('L11 el frame del ancestro lo decide el uses del ancestro: el suyo, sin avisar de la copia',
          J(r).get('componentRect', '').split(',')[:1] == ['33'] and not mc.es(r, 'SN_RENDER_CLASE_EN_VARIOS_FMT'), r[:700])
    r = preview(HIJAR, 'r.png')
    check('L12 un frame lejano que se contiene a si mismo: RENDER-026 con su cadena, y el resto dibujado',
          not mc.fallo(r) and mc.es(r, 'SR_RENDER_FRAME_CICLICO_FMT') and 'UMalF.dfm' in r, r[:700])

    def suspende_la_segunda_vuelta(salida, vivos):
        # las vueltas de ESTE preview son ayudantes que no estaban al empezar: desde el juez vivo (P3 de
        # la 1.32.0) uno de una edicion anterior sigue vivo, libre, y la primera vuelta era el
        primera = 0
        fin = time.time() + 30
        while time.time() < fin:
            p = mc.renderizador_hijo_de(srv.p.pid, excluir=vivos + ([primera] if primera else []))
            if p and not primera:
                primera = p
            elif p:
                salida.append(mc.suspende(p))
                return
            time.sleep(0.002)

    suspendida = []
    vivos = mc.renderizadores_hijos_de(srv.p.pid)
    hilo = threading.Thread(target=suspende_la_segunda_vuelta, args=(suspendida, vivos))
    hilo.start()
    r = preview(HIJA_SUSP, 'susp.png')
    hilo.join()
    check('L13 lo que se trae hace fallar al ayudante: a medias como salio, y lo dice (DSGN-181)',
          bool(suspendida) and suspendida[0] and not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_LEJANO_NO_ENTRO_FMT') and 'UBienF.dfm' in r,
          (suspendida, r[:700]))

    # ---- V77: insert de un frame del proyecto
    UN_FORM = os.path.join(APP, 'forms', 'UOtra.dfm')
    escribe(APP, 'forms\\UOtra.pas', unidad('UOtra', 'TFormOtra', 'TForm', USOS))
    escribe(APP, 'forms\\UOtra.dfm', "object FormOtra: TFormOtra\n  Left = 0\n  Top = 0\n  Caption = 'Otra'\n  ClientHeight = 200\n  ClientWidth = 400\nend\n")
    P_APP = os.path.join(APP, 'App.dpr')
    t = open(P_APP, encoding='ascii', newline='').read().replace("{FormHijaMala};", "{FormHijaMala},\r\n  UOtra in 'forms\\UOtra.pas' {FormOtra};")
    open(P_APP, 'w', encoding='ascii', newline='').write(t)
    r = srv.call('delphi_designer', {'command': 'insert', 'path': UN_FORM, 'classname': 'TFrame1'}, t=240)
    dfm = open(UN_FORM, encoding='ascii').read()
    pas = open(os.path.join(APP, 'forms', 'UOtra.pas'), encoding='ascii').read()
    check('I1 V77 insert de un frame del proyecto: inline con el nombre del IDE, su campo y su unidad en el uses',
          'inline Frame11: TFrame1' in dfm and 'Frame11: TFrame1;' in pas and 'UFr' in pas.split('type')[0], (r[:500], dfm))
    # el juez del orden ve la unidad como queda (su uses nombra UFr) y carga el frame: sin la nota de
    # "ultimo sin juez" (dirigido de Hermes de la 1.24, punto 2: DSGN-145 con DSGN-140 en cada frame)
    check('I1b ...y el juez del orden cargo el frame: sin DSGN-145',
          not mc.es(r, 'SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT') and not mc.es(r, 'SR_DESIGNER_ORDEN_SIN_CLASE_FMT'), r[:700])
    r = srv.call('delphi_designer', {'command': 'preview', 'path': UN_FORM, 'component': 'Frame11.LabelF', 'out': os.path.join(JAIL, 'i.png')}, t=240)
    check('I2 ...y carga: su LabelF tiene sitio, nada sustituido', len(J(r).get('componentRect', '').split(',')) == 4 and not J(r).get('substituted'), r[:500])
    antes = open(UN_FORM, 'rb').read()
    r = srv.call('delphi_designer', {'command': 'insert', 'path': UN_FORM, 'classname': 'TFormBase'}, t=240)
    check('I3 una clase del proyecto que no es un frame no entra (DSGN-015), nada escrito',
          mc.abre(r, 'SR_DESIGNER_CLASS_FMT') and open(UN_FORM, 'rb').read() == antes, r[:300])
    r = srv.call('delphi_designer', {'command': 'insert', 'path': os.path.join(APP, 'frames', 'UFr.dfm'), 'classname': 'TFrame1'}, t=240)
    check('I4 un frame no se mete en si mismo', mc.abre(r, 'SR_DESIGNER_INSERT_FRAME_CICLICO_FMT'), r[:300])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('ancestros y frames en otra carpeta (V120b)')
