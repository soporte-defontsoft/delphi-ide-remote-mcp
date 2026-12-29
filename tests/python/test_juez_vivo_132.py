"""1.32.0: el juez vivo de las ediciones (P3 del cierre) y el AV de una referencia a un sustituto.

P3: un juicio de edicion (set, insert, delete...) lanzaba un ayudante por juicio; en un form FMX de 180 KB
tardaba 2,9 s y el form, 0,7. Ahora el ayudante corre con --serve: prepara el proceso UNA vez y atiende una
peticion por linea de su entrada (un array JSON con los argumentos de siempre), cada respuesta acabada en
END=<codigo>; el servidor guarda hasta cuatro vivos y reusa el libre de su caja y su clase (virgen o con
paquetes).

El AV (medido el 7-dic-2026 en dos fichas FMX de campo): un componente de una clase sin registrar se lee como un
sustituto (un rectangulo, un panel), y la RTL le asigna a la propiedad que lo nombra sin mirar su clase
(System.Classes, TPropFixup.ResolveReference: SetOrdProp). El DataSet de un TDataSource con el sustituto
ejecutaba basura: el form no se dibujaba ni se editaba, y cada juez vivo de esos forms se reciclaba. Ahora una
referencia a un sustituto se queda en nil, como en el IDE (que no crea el componente: Ignore), y se dice como no
aplicada (UNAPPLIED=), que el servidor conserva del fichero.

  P0 el ayudante con --serve: una peticion, una linea que no es una peticion (END=2) y EOF (sale con 0)
     (ROJO contra la 1.31: no conoce --serve)
  A1 FMX: preview de un form cuyo TDataSource nombra a un componente de una clase sin registrar: se dibuja
     (ROJO contra la 1.31: AV del ayudante, DSGN-061)
  A2 FMX (guarda, regla 7: la 1.31 ya lo hacia) set en esa fuente de datos: se escribe y su DataSet se queda
  A3 VCL: lo mismo (preview; ROJO contra la 1.31 tambien: AV), A4 VCL: lo mismo (set, guarda)
  J1 dos set seguidos en el mismo form: UN ayudante vivo, el mismo (ROJO contra la 1.31: ninguno vive)
  J2 el juez vivo muere estando libre (lo matamos, por su pid medido): el siguiente set se escribe con uno nuevo
  J3 el registro: los juicios del form van al juez vivo, con la peticion contada, y todos con codigo 0
  L1 (P1 de la 1.32.0) un insert en un form con su frame en OTRA carpeta del proyecto cuesta UN render mas que el
     mismo insert en un form sin frame (solo el primer juicio de la llamada lo busca); costaba el doble: cada juicio
     corria un ayudante sin el frame y otro con el (medido el 7-dic-2026: 24 vueltas en un insert de 4 items). Y con
     el frame AL LADO, lo mismo desde la 1.35 (D4: los forms de su carpeta van a demanda, como los de otra)

No se mide aqui (y se dice): RECYCLE= (una excepcion del procesador; el AV que lo daba es el que arregla A1), el
plazo de un juez vivo, el vigia de los ociosos (5 min) y dos juicios a la vez.
"""
import json
import os
import signal
import subprocess
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('juez_vivo_132')
JAIL = os.path.join(BASE, 'jail')
FMX = os.path.join(JAIL, 'fmx')
VCL = os.path.join(JAIL, 'vcl')
SRV = os.path.join(JAIL, 'serve')
for c in (FMX, VCL, SRV):
    os.makedirs(c)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)

CLASE_QUE_NO_EXISTE = 'TDatasetQueNoExiste'


def escribe(ruta, texto, bom=False):
    with open(ruta, 'w', encoding='utf-8-sig' if bom else 'utf-8', newline='\r\n') as f:
        f.write(texto)


# un form con un boton, un componente de una clase que ningun paquete registra y una fuente de datos que lo nombra
escribe(os.path.join(FMX, 'UAvF.fmx'),
        "object FormAvF: TFormAvF\n  Left = 0\n  Top = 0\n  Caption = 'AvF'\n  ClientHeight = 200\n"
        "  ClientWidth = 300\n  FormFactor.Width = 320\n  FormFactor.Height = 480\n  FormFactor.Devices = [Desktop]\n"
        "  DesignerMasterStyle = 0\n  object Boton: TButton\n    Position.X = 10.000000000000000000\n"
        "    Position.Y = 10.000000000000000000\n    TabOrder = 0\n    Text = 'Uno'\n"
        "    TextSettings.Trimming = None\n  end\n  object Datos: %s\n    Left = 40\n    Top = 80\n  end\n"
        "  object Fuente: TDataSource\n    DataSet = Datos\n    Left = 120\n    Top = 80\n  end\nend\n"
        % CLASE_QUE_NO_EXISTE)
escribe(os.path.join(FMX, 'UAvF.pas'),
        "unit UAvF;\n\ninterface\n\nuses\n  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls,\n"
        "  FMX.Controls.Presentation, Data.DB;\n\ntype\n  TFormAvF = class(TForm)\n    Boton: TButton;\n"
        "    Fuente: TDataSource;\n  end;\n\nvar\n  FormAvF: TFormAvF;\n\nimplementation\n\n{$R *.fmx}\n\nend.\n",
        bom=True)
escribe(os.path.join(VCL, 'UAvV.dfm'),
        "object FormAvV: TFormAvV\n  Left = 0\n  Top = 0\n  Caption = 'AvV'\n  ClientHeight = 200\n"
        "  ClientWidth = 300\n  TextHeight = 15\n  object Boton: TButton\n    Left = 10\n    Top = 10\n"
        "    Width = 75\n    Height = 25\n    Caption = 'Uno'\n    TabOrder = 0\n  end\n  object Datos: %s\n"
        "    Left = 40\n    Top = 80\n  end\n  object Fuente: TDataSource\n    DataSet = Datos\n    Left = 120\n"
        "    Top = 80\n  end\nend\n" % CLASE_QUE_NO_EXISTE)
escribe(os.path.join(VCL, 'UAvV.pas'),
        "unit UAvV;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Data.DB;\n\n"
        "type\n  TFormAvV = class(TForm)\n    Boton: TButton;\n    Fuente: TDataSource;\n  end;\n\nvar\n"
        "  FormAvV: TFormAvV;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n", bom=True)
# el del protocolo: un form VCL sin nada que no sea estandar
SDFM = os.path.join(SRV, 'UServe.dfm')
escribe(SDFM,
        "object FormServe: TFormServe\n  Left = 0\n  Top = 0\n  Caption = 'Serve'\n  ClientHeight = 200\n"
        "  ClientWidth = 300\n  TextHeight = 15\n  object Button1: TButton\n    Left = 10\n    Top = 10\n"
        "    Width = 75\n    Height = 25\n    Caption = 'Uno'\n    TabOrder = 0\n  end\nend\n")
escribe(os.path.join(SRV, 'UServe.pas'),
        "unit UServe;\n\ninterface\n\nuses\n  Vcl.Forms, Vcl.StdCtrls;\n\ntype\n  TFormServe = class(TForm)\n"
        "    Button1: TButton;\n  end;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n")
FAVF = os.path.join(FMX, 'UAvF.fmx')
FAVV = os.path.join(VCL, 'UAvV.dfm')


# L1: el mismo proyecto dos veces, con el frame en otra carpeta (lej) y al lado del form (cerca)
def proyecto(raiz, forms, frames):
    os.makedirs(os.path.join(raiz, forms), exist_ok=True)
    os.makedirs(os.path.join(raiz, frames), exist_ok=True)
    uf = os.path.join(forms, 'UHija.pas') if forms else 'UHija.pas'
    um = os.path.join(frames, 'UMarcoL.pas') if frames else 'UMarcoL.pas'
    escribe(os.path.join(raiz, 'App.dpr'),
            "program App;\n\nuses\n  Vcl.Forms,\n  UHija in '%s' {FormHija},\n  UMarcoL in '%s' {MarcoL: TFrame};\n\n"
            "{$R *.res}\n\nbegin\n  Application.Initialize;\n  Application.CreateForm(TFormHija, FormHija);\n"
            "  Application.Run;\nend.\n" % (uf, um))
    escribe(os.path.join(raiz, frames, 'UMarcoL.pas'),
            "unit UMarcoL;\n\ninterface\n\nuses\n  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls;\n\ntype\n"
            "  TMarcoL = class(TFrame)\n    BotonM: TButton;\n  end;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n")
    escribe(os.path.join(raiz, frames, 'UMarcoL.dfm'),
            "object MarcoL: TMarcoL\n  Left = 0\n  Top = 0\n  Width = 200\n  Height = 60\n  TabOrder = 0\n"
            "  object BotonM: TButton\n    Left = 8\n    Top = 8\n    Width = 75\n    Height = 25\n    Caption = 'M'\n"
            "    TabOrder = 0\n  end\nend\n")
    escribe(os.path.join(raiz, forms, 'UHija.pas'),
            "unit UHija;\n\ninterface\n\nuses\n  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, UMarcoL;\n\n"
            "type\n  TFormHija = class(TForm)\n    MarcoL1: TMarcoL;\n    Boton: TButton;\n  end;\n\nvar\n"
            "  FormHija: TFormHija;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n")
    dfm = os.path.join(raiz, forms, 'UHija.dfm')
    escribe(dfm,
            "object FormHija: TFormHija\n  Left = 0\n  Top = 0\n  Caption = 'Hija'\n  ClientHeight = 200\n"
            "  ClientWidth = 400\n  TextHeight = 15\n  inline MarcoL1: TMarcoL\n    Left = 0\n    Top = 0\n"
            "    Width = 200\n    Height = 60\n    TabOrder = 0\n  end\n  object Boton: TButton\n    Left = 10\n"
            "    Top = 100\n    Width = 75\n    Height = 25\n    Caption = 'Uno'\n    TabOrder = 1\n  end\nend\n")
    return dfm


HIJA_LEJ = proyecto(os.path.join(JAIL, 'lej'), 'forms', 'frames')
HIJA_CERCA = proyecto(os.path.join(JAIL, 'cerca'), '', '')
# ...y la base: el mismo form sin frame, solo en su carpeta (lo que cuestan los juicios del insert sin buscar nada)
os.makedirs(os.path.join(JAIL, 'solo'))
escribe(os.path.join(JAIL, 'solo', 'UHija.pas'),
        "unit UHija;\n\ninterface\n\nuses\n  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls;\n\ntype\n"
        "  TFormHija = class(TForm)\n    Boton: TButton;\n  end;\n\nvar\n  FormHija: TFormHija;\n\nimplementation\n\n"
        "{$R *.dfm}\n\nend.\n")
HIJA_SOLA = os.path.join(JAIL, 'solo', 'UHija.dfm')
escribe(HIJA_SOLA,
        "object FormHija: TFormHija\n  Left = 0\n  Top = 0\n  Caption = 'Hija'\n  ClientHeight = 200\n"
        "  ClientWidth = 400\n  TextHeight = 15\n  object Boton: TButton\n    Left = 10\n    Top = 100\n    Width = 75\n"
        "    Height = 25\n    Caption = 'Uno'\n    TabOrder = 0\n  end\nend\n")


def renders_de(nombre):
    """Las lineas de render del registro del servidor de esta bateria que nombran ese form, cuando el registro ya no
    crece (mc.pasadas_del_ayudante): con un sleep fijo, una linea tardia caia en la cuenta de al lado."""
    mc.pasadas_del_ayudante(os.path.join(BASE, 'srv'))
    n = 0
    for raiz, _, fich in os.walk(os.path.join(BASE, 'srv', 'logs')):
        for f in fich:
            if f.lower().endswith('.log'):
                n += sum(1 for l in mc.lee(os.path.join(raiz, f)).splitlines()
                         if 'Renderer ' in l and (' on %s:' % nombre) in l)
    return n


def bloque(fichero, nombre):
    lineas = mc.lee(fichero).splitlines()
    for i, l in enumerate(lineas):
        if l.strip().startswith('object ' + nombre + ':'):
            sangria = len(l) - len(l.lstrip())
            res = [l.strip()]
            for m in lineas[i + 1:]:
                res.append(m.strip())
                if m.strip() == 'end' and len(m) - len(m.lstrip()) == sangria:
                    break
            return res
    return []


# ---------------------------------------------------------------- P0: el protocolo del ayudante, a mano
# Fuera del contenedor y sin el servidor: solo el protocolo (el servidor lo usa dentro de su contenedor)
AYUDANTE = os.path.join(os.path.dirname(EXE), 'DelphiFormRenderVcl.exe')
p = subprocess.Popen([AYUDANTE, '--serve'], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                     stderr=subprocess.DEVNULL)


def respuesta():
    lineas = []
    while True:
        l = p.stdout.readline().decode('utf-8', 'replace').rstrip('\r\n')
        if not l and p.poll() is not None:
            break
        lineas.append(l)
        if l.startswith('END='):
            break
    return lineas


r1, r2, rc = [], [], None
try:
    # un ayudante que no conoce --serve sale al leer sus argumentos: escribirle es un tubo roto, un rojo de P0
    # y no una bateria caida
    p.stdin.write((json.dumps(['--path', SDFM, '--writeback', 'on', '--timeout', '60000']) + '\n').encode('utf-8'))
    p.stdin.flush()
    r1 = respuesta()
    p.stdin.write(b'esto no es una peticion\n')
    p.stdin.flush()
    r2 = respuesta()
    p.stdin.close()
    rc = p.wait(60)
except OSError as e:
    r2 = r2 + ['<<%s>>' % e]
    try:
        p.stdin.close()
    except OSError:
        pass
finally:
    if p.poll() is None:
        mc.mata_y_recoge(p)
check('P0 el ayudante con --serve: una peticion acaba en END=0 con el form escrito, una linea que no es una '
      'peticion en END=2, y sin entrada sale con 0 (ROJO contra la 1.31: no conoce --serve)',
      r1[-1:] == ['END=0'] and any(l.startswith('WRITTEN=') and 'Button1' in l for l in r1)
      and r2[-1:] == ['END=2'] and rc == 0, (r1[-5:], r2[-3:], p.returncode))

s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='juez-vivo-132', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    # ------------------------------------------------------------ A: la referencia a un sustituto
    for etiqueta, form, ext in (('FMX', FAVF, '.png'), ('VCL', FAVV, '.png')):
        r = d(command='preview', path=form, out=form[:-4] + ext)
        j = mc.como_json(r) or {}
        check('fixture %s: el unico sustituido es %s (la fuente de datos es la de verdad: sin ella no hay AV que '
              'medir)' % (etiqueta, CLASE_QUE_NO_EXISTE), j.get('substituted') == [CLASE_QUE_NO_EXISTE], r[:400])
        png = form[:-4] + ext
        check('%s %s preview de un form cuyo TDataSource nombra a un componente de una clase sin registrar: se '
              'dibuja, el png en out= (ROJO contra la 1.31: AV del ayudante, DSGN-061)'
              % ('A1' if etiqueta == 'FMX' else 'A3', etiqueta),
              not mc.fallo(r) and os.path.isfile(png) and os.path.getsize(png) > 0, r[:400])
        r = d(command='set', path=form, component='Fuente', prop='Enabled', value='False')
        blo = bloque(form, 'Fuente')
        check('%s %s (guarda) set en esa fuente de datos: se escribe y su DataSet = Datos se queda (el ayudante no '
              'la aplica y el servidor la conserva)' % ('A2' if etiqueta == 'FMX' else 'A4', etiqueta),
              not mc.fallo(r) and 'Enabled = False' in blo and 'DataSet = Datos' in blo, (r[:400], blo))
    # ------------------------------------------------------------ J: el juez vivo
    vivos = mc.hijos_de(s.p.pid, 'DelphiFormRenderFmx.exe')
    r = d(command='set', path=FAVF, component='Fuente', prop='Enabled', value='True')
    vivos2 = mc.hijos_de(s.p.pid, 'DelphiFormRenderFmx.exe')
    check('J1 dos set seguidos en el mismo form FMX: un solo ayudante vivo, el mismo (ROJO contra la 1.31: ninguno '
          'sigue vivo tras su juicio)', not mc.fallo(r) and len(vivos) == 1 and vivos2 == vivos, (vivos, vivos2, r[:300]))
    # J2: muere estando libre. Su pid, medido (hijo de NUESTRO servidor); el hilo principal antes, para sus atomos
    nuevo = []
    if len(vivos2) == 1:
        pid = vivos2[0]
        tid = mc.hilo_principal(pid)
        os.kill(pid, signal.SIGTERM)
        for _ in range(30):
            if pid not in mc.hijos_de(s.p.pid, 'DelphiFormRenderFmx.exe'):
                break
            time.sleep(0.5)
        mc.atomos_rtl_recoge(pid, tid)
        r = d(command='set', path=FAVF, component='Fuente', prop='Enabled', value='False')
        nuevo = mc.hijos_de(s.p.pid, 'DelphiFormRenderFmx.exe')
        check('J2 el juez vivo muere estando libre: el siguiente set se escribe, con otro juez vivo',
              not mc.fallo(r) and 'Enabled = False' in bloque(FAVF, 'Fuente') and len(nuevo) == 1 and nuevo != vivos2,
              (vivos2, nuevo, r[:300]))
    else:
        check('J2 el juez vivo muere estando libre (sin un juez vivo que matar: J1 rojo)', False, vivos2)
    # ------------------------------------------------------------ L1: lo que el form trajo de lejos
    # cada uno su preview antes (la caja de paquetes hecha, y lo que el lector busca de cada uno visto)
    for _f in (HIJA_SOLA, HIJA_CERCA, HIJA_LEJ):
        d(command='preview', path=_f, out=_f[:-4] + '.png')
    cuenta = {}
    # un insert: varios juicios en la misma llamada (el del orden, el de propiedades...)
    for etiqueta, form in (('solo', HIJA_SOLA), ('cerca', HIJA_CERCA), ('lej', HIJA_LEJ)):
        antes = renders_de('UHija.dfm')
        r = d(command='insert', path=form, classname='TButton', component='Nuevo')
        cuenta[etiqueta] = (renders_de('UHija.dfm') - antes, mc.fallo(r), r[:200])
    check('L1 un insert en un form con su frame en otra carpeta, o al lado (D4 de la 1.35), cuesta UN render mas que '
          'en uno sin frame (solo el primer juicio de la llamada lo busca; ROJO contra la candidata del 7-dic: el doble)',
          not cuenta['solo'][1] and not cuenta['cerca'][1] and not cuenta['lej'][1] and cuenta['solo'][0] > 1
          and cuenta['lej'][0] == cuenta['solo'][0] + 1 and cuenta['cerca'][0] == cuenta['solo'][0] + 1, cuenta)
finally:
    s.cierra()

# J3: el registro del servidor, ya cerrado
log = ''
for raiz, _, fich in os.walk(os.path.join(BASE, 'srv', 'logs')):
    for f in fich:
        if f.lower().endswith('.log'):
            log += mc.lee(os.path.join(raiz, f))
vivas = [l for l in log.splitlines() if '(live) on UAvF.fmx' in l]
check('J3 el registro: los juicios del form FMX van al juez vivo con la peticion contada (alguno con request 2 o '
      'mas) y todos con codigo 0 (antes del arreglo del sustituto, codigo 1 y un juez nuevo por juicio)',
      bool(vivas) and any(', request 1.' not in l for l in vivas) and all(', code 0,' in l for l in vivas),
      vivas[-6:])

mc.borra(BASE)
mc.fin('1.32.0: el juez vivo de las ediciones y una referencia a un sustituto')
