# -*- coding: utf-8 -*-
"""1.32.0: delphi_designer insert pone componentes NO visuales (un dataset, un timer) y, en todo insert, las
unidades que piden los editores de seleccion de su clase, como el IDE al soltarlo.

Informe de campo (6-dic-2026, David): el disenador no pegaba los no visuales - los de FireDAC, TFDMemTable,
TFDQuery, TClientDataSet... -, la norma de la casa mandaba avisar con delphi_report y meterlos a mano con
delphi_edit. Medido en los Samples guardados por el IDE: un no visual va en el form mismo (128 de 128 forms VCL), con
su Left/Top (su DesignInfo), y el escritor lo escribe detras de los controles (124 de 128). Y al soltar uno, el IDE
pone en el uses lo que piden sus editores de seleccion (RequiresUnits): TFDMemTable, siete unidades de FireDAC en 23
de 23 forms. El juez es el propio editor: el ayudante del IDE lo pregunta con un disenador minimo cuyo Root es el form
(el de FireDAC lo necesita: sin el, acceso a nil, medido).

  N1 VCL insert TFDMemTable: en el form, detras de los controles, con Left/Top en un sitio libre (ROJO contra 1.31.x:
     DSGN-079)
  N2 ...su bloque como lo escribe el IDE (sus FetchOptions/UpdateOptions de un TFDMemTable nuevo)
  N3 ...su campo, y en el uses su unidad y las que pide su editor (FireDAC.Stan.Intf, FireDAC.DApt.Intf...)
  N4 TClientDataSet (Datasnap.DBClient) y TTimer (con props=) en el sitio libre siguiente, cada uno el suyo
  N5 un CONTROL tambien recibe lo que pide su editor: TDBGrid, Data.DB (ROJO contra 1.31.x)
  N6 parent= un panel para un no visual: DSGN-208, nada escrito
  N7 el proyecto VCL compila
  N8 FMX: TFDMemTable y TTimer en el form, con las unidades de FireDAC, y el proyecto compila
  N9 control: un TButton no recibe nada de mas ni nota (el editor de LiveBindings contesta, y sin enlaces nada)
  N10 TMainMenu: el form pasa a tener Menu = MainMenu1, como al soltarlo en el IDE (TCustomForm.Notification), y la
      respuesta lo dice en othersWritten; un segundo TMainMenu no se lo quita (ROJO contra el ayudante sin el aviso)
  N11 TFDConnection: su editor contesta entero con el IDesigner completo - FireDAC.VCLUI.Wait y FireDAC.DApt, sin nota
      (ROJO contra el disenador minimo de 47 metodos: DSGN-209); el TFDQuery, rehecho por su constructor, toma la
      conexion del form como en el IDE (Connection = FDConnection1)
  N12 un componente que vive DENTRO de otro (HasParent de su clase: TStringField, TMenuItem): DSGN-210 (una
      accion o un enlace de LiveBindings solo lo dicen dentro de su lista: sueltos, su clase los deja en la raiz)
  N13 un data module, la raiz de un disenador: DSGN-079
  N14 props Left/Top: el sitio lo da el agente, y la nota (DSGN-212) y nonVisual lo dicen
  N15 data module (TFDQuery, TDataSource; un control no, DSGN-080) y frame (TActionList); el proyecto compila
  N16 FMX: el orden del IDE (sus hijos, un TTimer, delante de los componentes sin padre, un TFDMemTable)
  N17 FMX: TFDConnection pide FireDAC.FMXUI.Wait (el framework por DesignerExtention/ActiveClassGroup),
      TBindingsList contesta sin nota, un TMainMenu FMX no toca el form (ni el Top de la raiz, que el juez
      escribia distinto en cada proceso), un TCube (3D) no se inserta; el proyecto compila
  N18 un uses en ramas {$IFDEF}: lo que piden los editores va a unitsNote (DSGN-213), el insert se escribe
  N19 FMX recien creado (solo clases estandar), TListView: las tres unidades de su editor (el ayudante carga
      los paquetes para preguntar)
  N20 un frame del proyecto: sin nota de editores
  N21 props Left/Top: el no visual se rehace igual (Menu del form, Connection del TFDQuery) en su sitio
  N22 una propiedad que va en el texto (una cadena): se rehace igual y la conserva (--textprops)
  N23 un data module neutro: FireDAC.ConsoleUI.Wait (--classgroup)

Uso:  python tests/test_insert_no_visual_1320.py [ruta-a-DelphiLspMcp.exe]
"""
import glob
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('insert_no_visual_1320')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='insert-no-visual-1320', t=300)


def ins(path, cls, **kw):
    r = s.call('delphi_designer', dict({'command': 'insert', 'path': path, 'classname': cls}, **kw), t=300)
    return r, (mc.como_json(r) or {})


def bloque(fichero, nombre):
    """Las lineas del bloque de nombre (su cabecera, lo de dentro y su end)."""
    lineas = mc.lee(fichero).splitlines()
    for i, l in enumerate(lineas):
        if l.strip().startswith('object ' + nombre + ':'):
            sangria = len(l) - len(l.lstrip())
            res = [l]
            for m in lineas[i + 1:]:
                res.append(m)
                if m.strip() == 'end' and len(m) - len(m.lstrip()) == sangria:
                    break
            return res
    return []


def sitio(fichero, nombre):
    b = [x.strip() for x in bloque(fichero, nombre)]
    left = next((x.split('= ')[1] for x in b if x.startswith('Left = ')), None)
    top = next((x.split('= ')[1] for x in b if x.startswith('Top = ')), None)
    return left, top


try:
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Nv', 'dir': os.path.join(JAIL, 'vcl')})
    DPROJ = (glob.glob(os.path.join(JAIL, 'vcl', '*.dproj')) or [''])[0]
    W = os.path.join(JAIL, 'vcl', 'UMain.dfm')
    P = os.path.join(JAIL, 'vcl', 'UMain.pas')
    r, j = ins(W, 'TPanel', component='Panel1')
    check('fixture: un proyecto VCL con un panel', not mc.fallo(r) and bloque(W, 'Panel1'), r[:300])

    r, j = ins(W, 'TFDMemTable')
    b = bloque(W, 'FDMemTable1')
    lineas = mc.lee(W).splitlines()
    check('N1 VCL insert TFDMemTable: en el form (nivel 1), detras del panel, con Left/Top en un sitio libre '
          '(el panel esta en 10,10) (ROJO contra 1.31.x: DSGN-079)',
          not mc.fallo(r) and j.get('inserted') == 'FDMemTable1' and b and b[0] == '  object FDMemTable1: TFDMemTable'
          and lineas.index(b[0]) > lineas.index('  object Panel1: TPanel') and sitio(W, 'FDMemTable1') == ('66', '10'),
          (r[:300], b))
    check('N2 ...su bloque como lo escribe el IDE para uno nuevo (FetchOptions, UpdateOptions)',
          any(x.strip().startswith('FetchOptions.') for x in b) and any(x.strip().startswith('UpdateOptions.') for x in b), b)
    pas = mc.lee(P)
    usos = j.get('usesAdded') or ''
    check('N3 ...su campo, y en el uses su unidad y las que pide su editor de seleccion (en usesAdded tambien)',
          'FDMemTable1: TFDMemTable;' in pas and all(u in pas and u in usos for u in (
              'FireDAC.Comp.Client', 'FireDAC.Stan.Intf', 'FireDAC.Stan.Option', 'FireDAC.DApt.Intf'))
          and 'unitsNote' not in j, (usos, j.get('unitsNote')))

    r1, j1 = ins(W, 'TClientDataSet')
    r2, j2 = ins(W, 'TTimer', props='Interval=500')
    check('N4 TClientDataSet (Datasnap.DBClient) y TTimer (Interval=500) en los sitios libres siguientes',
          not mc.fallo(r1) and 'Datasnap.DBClient' in (j1.get('usesAdded') or '') and not mc.fallo(r2)
          and sitio(W, 'ClientDataSet1') == ('122', '10') and sitio(W, 'Timer1') == ('178', '10')
          and '    Interval = 500' in bloque(W, 'Timer1'), (r1[:200], r2[:200], sitio(W, 'Timer1')))

    r, j = ins(W, 'TDBGrid')
    # (1.35, W12: Data.DB ya la puso N4, la de la cadena del TClientDataSet -su TDataSet-, que el IDE pone al guardar
    # el form; lo que pide el editor de un control con Data.DB aun fuera lo mide V9 de test_designer_edit)
    check('N5 un CONTROL tambien recibe lo que pide su editor: TDBGrid, Data.DB en el uses, ya puesta por la cadena '
          'del TClientDataSet de N4 (ROJO contra 1.31.x)',
          not mc.fallo(r) and 'Data.DB' in mc.lee(P) and 'Vcl.DBGrids' in (j.get('usesAdded') or ''), r[:600])

    antes = mc.lee(W)
    r, j = ins(W, 'TFDQuery', parent='Panel1')
    check('N6 parent= un panel para un no visual: DSGN-208, nada escrito',
          mc.abre(r, 'SR_DESIGNER_NO_VISUAL_EN_EL_FORM_FMT') and mc.lee(W) == antes, r[:300])

    r = s.call('delphi_build', {'project': DPROJ, 'platform': 'Win32'}, t=900)
    check('N7 el proyecto VCL compila', (mc.como_json(r) or {}).get('success') is True, r[:400])

    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Nf', 'dir': os.path.join(JAIL, 'fmx')})
    DPF = (glob.glob(os.path.join(JAIL, 'fmx', '*.dproj')) or [''])[0]
    WF = os.path.join(JAIL, 'fmx', 'UMain.fmx')
    r1, j1 = ins(WF, 'TFDMemTable')
    r2, j2 = ins(WF, 'TTimer')
    rb = s.call('delphi_build', {'project': DPF, 'platform': 'Win32'}, t=900)
    check('N8 FMX: TFDMemTable (con las unidades de FireDAC) y TTimer en el form, y el proyecto compila',
          not mc.fallo(r1) and 'FireDAC.Stan.Intf' in (j1.get('usesAdded') or '') and not mc.fallo(r2)
          and bloque(WF, 'FDMemTable1')[:1] == ['  object FDMemTable1: TFDMemTable']
          and bloque(WF, 'Timer1')[:1] == ['  object Timer1: TTimer']
          and (mc.como_json(rb) or {}).get('success') is True, (r1[:200], r2[:200], rb[:300]))

    r, j = ins(W, 'TButton')
    check('N9 control: un TButton no recibe nada de mas ni nota (el editor de LiveBindings contesta: sin enlaces, nada), '
          'y nada en otros (el juicio CON carga los paquetes y el SIN no: lo de los paquetes no es del gesto)',
          not mc.fallo(r) and set((j.get('usesAdded') or '').replace(' ', '').split(',')) <= {'', 'Vcl.StdCtrls'}
          and 'unitsNote' not in j and not j.get('othersWritten') and not j.get('othersRemoved'), r[:400])

    def raiz(fichero):
        """Las lineas de propiedades del form mismo (hasta su primer hijo)."""
        res = []
        for l in mc.lee(fichero).splitlines()[1:]:
            if l.strip().startswith(('object ', 'inline ', 'inherited ')) or l == 'end':
                break
            res.append(l.strip())
        return res

    r, j = ins(W, 'TMainMenu')
    r2, j2 = ins(W, 'TMainMenu')
    check('N10 TMainMenu: el form pasa a tener Menu = MainMenu1, como al soltarlo en el IDE '
          '(TCustomForm.Notification), y othersWritten lo dice; el segundo no se lo quita',
          not mc.fallo(r) and 'Menu = MainMenu1' in raiz(W)
          and j.get('othersWritten') == ['FormMain: Menu = MainMenu1']
          and not mc.fallo(r2) and 'Menu = MainMenu1' in raiz(W) and not j2.get('othersWritten'),
          (r[:300], raiz(W), r2[:200]))

    r, j = ins(W, 'TFDConnection')
    r2, j2 = ins(W, 'TFDQuery')
    usos = set(x.strip() for x in ((j.get('usesAdded') or '') + ',' + (j2.get('usesAdded') or '')).split(','))
    check('N11 TFDConnection y TFDQuery: su editor contesta entero (IDesigner completo): FireDAC.VCLUI.Wait y '
          'FireDAC.DApt, sin nota (ROJO contra el disenador de 47 metodos: DSGN-209); y el TFDQuery, rehecho por su '
          'constructor como lo crea el IDE, toma la conexion del form (Connection = FDConnection1)',
          not mc.fallo(r) and not mc.fallo(r2) and {'FireDAC.VCLUI.Wait', 'FireDAC.DApt'} <= usos
          and 'unitsNote' not in j and 'unitsNote' not in j2
          and '    Connection = FDConnection1' in bloque(W, 'FDQuery1'),
          (sorted(usos), j.get('unitsNote'), j2.get('unitsNote'), bloque(W, 'FDQuery1')))

    antes = mc.lee(W)
    ra, ja = ins(W, 'TStringField')
    rb, jb = ins(W, 'TMenuItem')
    check('N12 un componente que vive DENTRO de otro (su clase: HasParent) no va al form: TStringField y TMenuItem, '
          'DSGN-210 y nada escrito',
          mc.abre(ra, 'SR_DESIGNER_NO_VISUAL_DENTRO_FMT') and mc.abre(rb, 'SR_DESIGNER_NO_VISUAL_DENTRO_FMT')
          and mc.lee(W) == antes, (ra[:300], rb[:300]))

    antes = mc.lee(W)
    rd, jd = ins(W, 'TDataModule')
    check('N13 un data module (la raiz de un disenador) no se inserta: DSGN-079, nada escrito',
          mc.abre(rd, 'SR_DESIGNER_INSERT_NO_VISUAL_FMT') and mc.lee(W) == antes, rd[:300])

    r, j = ins(W, 'TTimer', component='TimerSitio', props='Left=300;Top=200')
    check('N14 props Left/Top: el sitio lo da el agente, la nota lo dice (DSGN-212) y la respuesta dice nonVisual',
          not mc.fallo(r) and sitio(W, 'TimerSitio') == ('300', '200') and j.get('nonVisual') is True
          and mc.abre(j.get('note') or '', 'SN_DESIGNER_INSERT_NO_VISUAL_FMT') and '300,200' in (j.get('note') or ''),
          (r[:300], j.get('note')))

    s.call('delphi_create', {'kind': 'datamodule', 'name': 'UDatos', 'project': DPROJ})
    D = os.path.join(JAIL, 'vcl', 'UDatos.dfm')
    r1, j1 = ins(D, 'TFDQuery')
    r2, j2 = ins(D, 'TDataSource', props='DataSet=FDQuery1')
    r3, j3 = ins(D, 'TButton')
    r5, j5 = ins(D, 'TMainMenu')
    s.call('delphi_create', {'kind': 'frame-vcl', 'name': 'UMarco', 'project': DPROJ})
    FR = os.path.join(JAIL, 'vcl', 'UMarco.dfm')
    r4, j4 = ins(FR, 'TActionList')
    rb = s.call('delphi_build', {'project': DPROJ, 'platform': 'Win32'}, t=900)
    check('N15 data module (TFDQuery y TDataSource en su raiz; un control no: DSGN-080; un TMainMenu sin Menu en '
          'su raiz: el ayudante lo lee en una form oculta y eso no es de un TDataModule) y frame (TActionList en su '
          'raiz), y el proyecto compila con todo lo de arriba',
          not mc.fallo(r1) and not mc.fallo(r2) and bloque(D, 'FDQuery1')[:1] == ['  object FDQuery1: TFDQuery']
          and '    DataSet = FDQuery1' in bloque(D, 'DataSource1') and mc.abre(r3, 'SR_DESIGNER_PADRE_VCL_FMT')
          and not mc.fallo(r5) and not j5.get('othersWritten') and 'Menu = MainMenu1' not in raiz(D)
          and not mc.fallo(r4) and bloque(FR, 'ActionList1')[:1] == ['  object ActionList1: TActionList']
          and (mc.como_json(rb) or {}).get('success') is True, (r1[:200], r2[:200], r3[:200], r4[:200], rb[:400]))

    lf = mc.lee(WF).splitlines()
    check('N16 FMX, el orden del IDE: el form escribe primero sus hijos (un TTimer de FMX tiene la form por '
          'Parent) y luego los componentes sin padre (TFDMemTable): el TTimer, insertado despues, va delante',
          '  object Timer1: TTimer' in lf and '  object FDMemTable1: TFDMemTable' in lf
          and lf.index('  object Timer1: TTimer') < lf.index('  object FDMemTable1: TFDMemTable'), lf[:40])

    r1, j1 = ins(WF, 'TFDConnection')
    r2, j2 = ins(WF, 'TBindingsList')
    r3, j3 = ins(WF, 'TMainMenu')
    r4, j4 = ins(WF, 'TCube')
    rb = s.call('delphi_build', {'project': DPF, 'platform': 'Win32'}, t=900)
    check('N17 FMX: TFDConnection pide FireDAC.FMXUI.Wait (el framework por su disenador), TBindingsList contesta '
          'sin nota, un TMainMenu no toca el form (ni su Top: la form del juez era otra en cada proceso), un TCube '
          '(3D) no se inserta (DSGN-215, con la salida a mano), y el proyecto compila',
          not mc.fallo(r1) and 'FireDAC.FMXUI.Wait' in (j1.get('usesAdded') or '') and 'unitsNote' not in j1
          and not mc.fallo(r2) and 'unitsNote' not in j2
          and {'Data.Bind.EngExt', 'Fmx.Bind.DBEngExt'} <= set(x.strip() for x in (j2.get('usesAdded') or '').split(','))
          and not mc.fallo(r3) and not j3.get('othersWritten')
          and mc.abre(r4, 'SR_DESIGNER_INSERT_3D_FMT') and 'by hand' in r4
          and (mc.como_json(rb) or {}).get('success') is True,
          (j1.get('usesAdded'), j1.get('unitsNote'), j2.get('unitsNote'), j3.get('othersWritten'), r4[:200], rb[:300]))

    # un uses de la interfaz partido en ramas {$IFDEF}: no se reescribe (ClausulaQueNoSeReescribe)
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Nr', 'dir': os.path.join(JAIL, 'ramas')})
    PR = os.path.join(JAIL, 'ramas', 'UMain.pas')
    WR = os.path.join(JAIL, 'ramas', 'UMain.dfm')
    txt = mc.lee(PR)
    m = re.search(r'uses\s+(.*?);', txt, re.S)
    lista = ' '.join(m.group(1).split()) + ', Vcl.DBGrids' if m else ''
    nuevo = txt[:m.start()] + 'uses\r\n{$IFDEF DEBUG}\r\n  ' + lista + ';\r\n{$ELSE}\r\n  ' + lista + \
        ';\r\n{$ENDIF}' + txt[m.end():] if m else txt
    with open(PR, 'w', encoding='utf-8-sig', newline='') as fh:
        fh.write(nuevo)
    r, j = ins(WR, 'TDBGrid')
    check('N18 un uses en ramas donde ya esta la unidad de la clase: el insert se escribe igual y lo que pide '
          'su editor (Data.DB) va en unitsNote (DSGN-213); antes lo negaba entero',
          m is not None and not mc.fallo(r) and bloque(WR, 'DBGrid1')
          and mc.id_de('SN_DESIGNER_UNIDADES_DE_EDITORES_FUERA_FMT') in (j.get('unitsNote') or '')
          and 'Data.DB' in (j.get('unitsNote') or ''),
          (r[:400], j.get('unitsNote')))

    # un form FMX recien creado, solo con clases estandar: sin una clase que falte, el ayudante no cargaba
    # paquetes y los editores no estaban (revisor de la 1.32.0)
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Nl', 'dir': os.path.join(JAIL, 'lista')})
    DPL = (glob.glob(os.path.join(JAIL, 'lista', '*.dproj')) or [''])[0]
    WL = os.path.join(JAIL, 'lista', 'UMain.fmx')
    r, j = ins(WL, 'TListView')
    usos = set(x.strip() for x in (j.get('usesAdded') or '').split(','))
    rb = s.call('delphi_build', {'project': DPL, 'platform': 'Win32'}, t=900)
    check('N19 FMX recien creado, TListView (clase estandar): su editor pide FMX.ListView.Types, .Appearances y '
          '.Adapters.Base, como el IDE, sin nota; y compila (ROJO contra el ayudante que no cargaba paquetes)',
          not mc.fallo(r) and {'FMX.ListView.Types', 'FMX.ListView.Appearances', 'FMX.ListView.Adapters.Base'} <= usos
          and 'unitsNote' not in j and (mc.como_json(rb) or {}).get('success') is True,
          (r[:300], sorted(usos), j.get('unitsNote'), rb[:300]))

    # Left/Top dados: de un no visual son su DesignInfo (por codigo, sin publicar): van en el texto y el
    # ayudante lo rehace igual (suelto por --set fallaba y no se rehacia: sin Menu ni Connection)
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Nm', 'dir': os.path.join(JAIL, 'menu')})
    WM = os.path.join(JAIL, 'menu', 'UMain.dfm')
    r1, j1 = ins(WM, 'TMainMenu', props='Left=400;Top=300')
    r2, j2 = ins(WM, 'TFDConnection', props='Left=400;Top=360')
    r3, j3 = ins(WM, 'TFDQuery', props='Left=460;Top=360')
    check('N21 con props Left/Top el no visual se rehace igual: el TMainMenu pone el Menu del form y el TFDQuery '
          'toma la conexion, cada uno en su sitio (ROJO contra el Left suelto por --set)',
          not mc.fallo(r1) and 'Menu = MainMenu1' in raiz(WM) and sitio(WM, 'MainMenu1') == ('400', '300')
          # (un form de clases estandar: el CON carga los paquetes y el SIN no; en otros, solo el Menu)
          and j1.get('othersWritten') == ['FormMain: Menu = MainMenu1'] and not j1.get('othersRemoved')
          and not mc.fallo(r2) and not mc.fallo(r3) and '    Connection = FDConnection1' in bloque(WM, 'FDQuery1')
          and sitio(WM, 'FDQuery1') == ('460', '360'),
          (r1[:200], raiz(WM), bloque(WM, 'FDQuery1'), r3[:200]))

    # una propiedad que viaja en el TEXTO (una cadena no va suelta por --set): el rehecho la copia del leido
    r4, j4 = ins(WM, 'TFDQuery', component='ConTexto', props='UpdateOptions.UpdateTableName=Clientes')
    b4 = [x.strip() for x in bloque(WM, 'ConTexto')]
    check('N22 una propiedad que va en el texto (UpdateOptions.UpdateTableName, una cadena): el TFDQuery se rehace '
          'igual (Connection = FDConnection1) y la conserva (ROJO contra el rehecho sin --textprops: no se rehacia)',
          not mc.fallo(r4) and 'Connection = FDConnection1' in b4
          and "UpdateOptions.UpdateTableName = 'Clientes'" in b4, (r4[:300], b4))

    # un data module NEUTRO ({%CLASSGROUP 'System.Classes.TPersistent'}): el servidor lo dice al ayudante
    # (--classgroup, la constante) y el editor de FireDAC pide la espera de consola, no la de la VCL (medido)
    s.call('delphi_create', {'kind': 'datamodule', 'name': 'UNeutro', 'project': DPROJ})
    PN = os.path.join(JAIL, 'vcl', 'UNeutro.pas')
    DN = os.path.join(JAIL, 'vcl', 'UNeutro.dfm')
    tn = mc.lee(PN)
    tn2 = re.sub(r"\{%CLASSGROUP '[^']*'\}", "{%CLASSGROUP 'System.Classes.TPersistent'}", tn)
    with open(PN, 'w', encoding='utf-8-sig', newline='') as fh:
        fh.write(tn2)
    rn, jn = ins(DN, 'TFDConnection')
    usos = set(x.strip() for x in (jn.get('usesAdded') or '').split(','))
    check('N23 data module neutro: el editor de FireDAC pide FireDAC.ConsoleUI.Wait y no la de la VCL (el grupo de '
          'clases de su %CLASSGROUP, que el servidor pasa como la constante)',
          tn2 != tn and not mc.fallo(rn) and 'FireDAC.ConsoleUI.Wait' in usos and 'FireDAC.VCLUI.Wait' not in usos,
          (rn[:300], sorted(usos)))

    r, j = ins(W, 'TFrameUMarco')
    check('N20 un frame del proyecto: insertado sin nota de editores (su bloque inline no lo juzga el juez de '
          'propiedades: DSGN-214 decia que no contesto)',
          not mc.fallo(r) and 'unitsNote' not in j, (r[:300], j.get('unitsNote')))
finally:
    s.cierra()
    mc.borra(BASE)
mc.fin('1.32.0: insert pone los no visuales y las unidades que piden sus editores')
