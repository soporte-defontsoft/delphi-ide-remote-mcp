# -*- coding: utf-8 -*-
"""Cierre de la 1.34 (revisores del 15-dic-2026): lo arreglado que no es del renombrado de la raiz
(ese, test_raiz_cierre_134). Cada caso, ROJO contra el build desplegado el 14-dic (exe 79903EC2).

  T6  un form recien creado (ASCII, sin BOM desde O1) y un componente con acento: DSGN-111 lo negaba sin
      salida (en la 1.33 nacia con BOM y entraba). Ahora el form pasa a UTF-8 con BOM, como pide DSGN-111, y
      el parser del IDE lo lee
  F1  append a la coleccion de un componente HEREDADO que el hijo no escribe: el hijo se quedaba con el item
      nuevo solo (MEDIDO en vivo, Vivo134\\F1). Ahora DSGN-246 y nada escrito
  F2  append a una propiedad de texto de la RAIZ (Hint): el portero miraba la clase por su nombre en la tabla
      (la del form no esta) y la lista entraba como texto. Ahora DSGN-249
  P2  un .dpr con 'IFoo = interface': UsesEnOrden lo tomaba por una unidad y el rename no veia que su llamada
      cambiaba de destino
  P3  insert=metodo con la cabecera de una clase GENERICA (TGen<T>.Bar): se escribia TGen<T>.TGen<T>.Bar
  P10 delphi_symbols de una property indexada partida en dos lineas: la cortaba en su primer ';'
  P11 un Include 'X:y' en el .dpr: create ancestor= caia (RutaDesde lanzaba)
  F7  tree de un form con un frame en linea: el Edit1 del frame salia 'Edit1' (get y set lo llaman Frame1.Edit1)
  F11 set de un conjunto mal formado ([akLeft,,akTop]): la gramatica propia lo dejaba pasar

Uso:  python tests/python/test_cierre_134.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('cierre_134')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None, con_render=True)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
BOM = b'\xef\xbb\xbf'
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='cierre-134', t=300)
call = srv.call
J = mc.como_json


def crea(kind, name, **kw):
    r = call('delphi_create', dict(kind=kind, name=name, **kw))
    assert not mc.fallo(r), r
    return r


def dsg(**kw):
    return call('delphi_designer', kw)


def escribe(p, texto):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'wb').write(BOM + texto.replace('\n', '\r\n').encode('utf-8'))


def bytes_de(p):
    return open(p, 'rb').read() if os.path.exists(p) else b''


try:
    tablas = mc.espera_tablas(call)
    check('fixture: las tablas del disenador listas', all(mc.tabla_lista(r) for _, r in tablas),
          [r[:160] for _, r in tablas])

    # ---- T6: un nombre con acento en un form recien creado ----
    T6 = os.path.join(JAIL, 'T6')
    crea('project-fmx', 'T6App', dir=T6)
    FMX = os.path.join(T6, 'UMain.fmx')
    check('T6 un form recien creado nace sin BOM (O1)', not bytes_de(FMX).startswith(BOM), bytes_de(FMX)[:8])
    r = dsg(command='insert', path=FMX, classname='TButton', component='Botón')
    check('T6 un componente con acento en un form recien creado (sin BOM): entra (ROJO: DSGN-111 sin salida)',
          J(r).get('inserted') == 'Botón', r[:400])
    check('T6 ...el form pasa a UTF-8 con BOM (lo que pide DSGN-111) y la unidad lleva su campo',
          bytes_de(FMX).startswith(BOM) and 'Botón: TButton;' in mc.lee(os.path.join(T6, 'UMain.pas')),
          bytes_de(FMX)[:8])
    r = dsg(command='lint', path=FMX)
    check('T6 ...y el parser del IDE lo lee (lint)', mc.es(r, 'SN_DESIGNER_LINT_OK_FMT'), r[:400])

    # ...y en la VCL, con la tanda y el cambio de nombre: la copia que se le pregunta al lector del IDE va en la
    # codificacion en que se escribira (regresion de la 1.41.0: DSGN-289 lo negaba)
    T6V = os.path.join(JAIL, 'T6V')
    crea('project-vcl', 'T6VApp', dir=T6V)
    DFM = os.path.join(T6V, 'UMain.dfm')
    r = dsg(command='insert', path=DFM, items=[{'classname': 'TPanel', 'component': 'Año'},
                                               {'classname': 'TButton', 'component': 'Botón', 'parent': 'Año'}])
    check('T6 ...y una tanda en la VCL, uno dentro de otro', J(r).get('inserted') == ['Año', 'Botón'] and
          bytes_de(DFM).startswith(BOM), r[:400])
    r = dsg(command='set', path=DFM, component='Botón', prop='Caption', value='Señal')
    check('T6 ...y sus propiedades despues', J(r).get('ok') is True, r[:400])

    # ---- F1 y F2: append a lo heredado y a la raiz ----
    F1 = os.path.join(JAIL, 'F1')
    crea('project-vcl', 'F1App', dir=F1)
    MAIN = os.path.join(F1, 'UMain.dfm')
    r = dsg(command='insert', path=MAIN, classname='TStatusBar', component='Barra',
            props="Panels=< item Text = 'Uno' end item Text = 'Dos' end >")
    assert not mc.fallo(r), r
    crea('form-vcl', 'UHija', formname='Hija', ancestor='TFormMain', project=os.path.join(F1, 'F1App.dproj'))
    HIJA = os.path.join(F1, 'UHija.dfm')
    antes = bytes_de(HIJA)
    r = dsg(command='set', path=HIJA, component='Barra', prop='Panels', value="< item Text = 'Tres' end >",
            append=True)
    check('F1 append a una coleccion heredada que el hijo no escribe: DSGN-246 y nada escrito (ROJO: el hijo se '
          'quedaba con Tres solo)',
          mc.abre(r, 'SR_DESIGNER_APPEND_HEREDADA_FMT') and bytes_de(HIJA) == antes, (r[:400], mc.lee(HIJA)))
    antes = bytes_de(MAIN)
    r = dsg(command='set', path=MAIN, component='FormMain', prop='Hint', value='< item end >', append=True)
    check('F2 append al Hint de la raiz (una cadena): DSGN-249 y nada escrito (ROJO: la lista entraba como texto)',
          mc.abre(r, 'SR_DESIGNER_APPEND_NO_COLECCION_FMT') and bytes_de(MAIN) == antes, (r[:400], mc.lee(MAIN)[:300]))

    # ---- P2: un .dpr con un tipo interface ----
    P2 = os.path.join(JAIL, 'P2')
    crea('project-console', 'P2App', dir=P2)
    escribe(os.path.join(P2, 'UOtra.pas'),
            'unit UOtra;\n\ninterface\n\nfunction Sumar: Integer;\n\nimplementation\n\n'
            'function Sumar: Integer;\nbegin\n  Result := 1;\nend;\n\nend.\n')
    escribe(os.path.join(P2, 'UCalc.pas'),
            'unit UCalc;\n\ninterface\n\nfunction Resta: Integer;\n\nimplementation\n\n'
            'function Resta: Integer;\nbegin\n  Result := 2;\nend;\n\nend.\n')
    escribe(os.path.join(P2, 'P2App.dpr'),
            "program P2App;\n\n{$APPTYPE CONSOLE}\n\nuses\n  UOtra in 'UOtra.pas',\n  UCalc in 'UCalc.pas';\n\n"
            'type\n  IFoo = interface\n  end;\n\nbegin\n  Writeln(Sumar);\nend.\n')
    PAS = os.path.join(P2, 'UCalc.pas')
    lin = next(i for i, l in enumerate(mc.lee(PAS).split('\r\n')) if l.startswith('function Resta'))
    r = call('delphi_rename_symbol', {'path': PAS, 'line': lin, 'character': 9, 'newname': 'Sumar'})
    check('P2 renombrar UCalc.Resta a Sumar cambia el destino del Sumar del .dpr (con un IFoo = interface): no '
          'aplicable, por eso (RENAME-023) y nombrando el .dpr (ROJO: lo daba aplicable)',
          J(r).get('applicable') is False and mc.es(r, 'SR_RENAME_CAMBIA_DESTINO_FMT')
          and 'P2App.dpr' in str(J(r).get('retargeted')), r[:700])

    # ---- P3: insert=metodo con la cabecera de una clase generica ----
    P3 = os.path.join(JAIL, 'P3')
    GEN = os.path.join(P3, 'UGen.pas')
    escribe(GEN, 'unit UGen;\n\ninterface\n\ntype\n  TGen<T> = class\n  public\n    procedure Foo;\n  end;\n\n'
                 'implementation\n\nprocedure TGen<T>.Foo;\nbegin\nend;\n\nend.\n')
    antes = bytes_de(GEN)
    r = call('delphi_edit', {'path': GEN, 'insert': 'metodo', 'inclass': 'TGen',
                             'code': 'procedure TGen<T>.Bar;\nbegin\nend;'})
    check('P3 insert=metodo con la cabecera cualificada de una clase generica: la negativa de cualificada y nada '
          'escrito (ROJO: TGen<T>.TGen<T>.Bar)',
          mc.es(r, 'SR_EDIT_FIRMA_VIENE_CUALIFICADA_CLASE') and bytes_de(GEN) == antes, (r[:400], mc.lee(GEN)))

    # ---- P10: una property indexada partida en dos lineas ----
    P10 = os.path.join(JAIL, 'P10')
    PROP = os.path.join(P10, 'UProp.pas')
    escribe(PROP, 'unit UProp;\n\ninterface\n\ntype\n  TCosa = class\n  private\n'
                  '    function GetItem(AIndex: Integer; ASub: Integer): string;\n  public\n'
                  '    property Items[AIndex: Integer;\n      ASub: Integer]: string read GetItem;\n  end;\n\n'
                  'implementation\n\nfunction TCosa.GetItem(AIndex: Integer; ASub: Integer): string;\nbegin\n'
                  "  Result := '';\nend;\n\nend.\n")
    # (por el camino de un FICHERO, filter: el digest de una carpeta va por otro y no la cortaba; medido en
    # produccion el 15-dic: decl "property Items[AIndex: Integer;")
    r = call('delphi_symbols', {'path': PROP, 'filter': 'Items'})
    # (en el texto: la respuesta lleva el aviso LSP-021 detras del JSON, sin proyecto)
    check('P10 filter de una property indexada partida en dos lineas: su declaracion entera (ROJO: cortada en '
          'el primer ;)', 'ASub: Integer]: string read GetItem' in r, r[:600])

    # ---- P11: un Include que no es una ruta ----
    P11 = os.path.join(JAIL, 'P11')
    crea('project-vcl', 'P11App', dir=P11)
    DPR = os.path.join(P11, 'P11App.dpr')
    t = mc.lee(DPR)
    open(DPR, 'wb').write(BOM + t.replace('uses\r\n', "uses\r\n  URara in 'X:y.pas',\r\n", 1).encode('utf-8'))
    r = call('delphi_create', {'kind': 'form-vcl', 'name': 'UNieta', 'formname': 'Nieta', 'ancestor': 'TFormMain',
                               'project': os.path.join(P11, 'P11App.dproj')})
    check("P11 un Include 'X:y' en el .dpr no tumba create ancestor= (ROJO: RutaDesde lanzaba)",
          mc.abre(r, 'SK_CREATE_CREADO_FORM_FMT'), r[:400])

    # ---- F7: tree de un frame en linea ----
    F7 = os.path.join(JAIL, 'F7')
    crea('project-vcl', 'F7App', dir=F7)
    crea('frame-vcl', 'UMarco', formname='Marco', project=os.path.join(F7, 'F7App.dproj'))
    r = dsg(command='insert', path=os.path.join(F7, 'UMarco.dfm'), classname='TEdit', component='Edit1')
    assert not mc.fallo(r), r
    r = dsg(command='insert', path=os.path.join(F7, 'UMain.dfm'), classname='TMarco', component='Marco1')
    assert not mc.fallo(r), r
    # (el form escribe del frame solo lo que difiere: con su Text, su Edit1 tiene bloque dentro del inline)
    r = dsg(command='set', path=os.path.join(F7, 'UMain.dfm'), component='Marco1.Edit1', prop='Text', value='x')
    assert not mc.fallo(r), r
    r = dsg(command='tree', path=os.path.join(F7, 'UMain.dfm'))
    nombres = re.findall(r'"name":"([^"]+)"', r)
    check('F7 tree nombra el Edit1 del frame en linea como get y set lo piden: Marco1.Edit1 (ROJO: Edit1)',
          'Marco1.Edit1' in nombres and 'Edit1' not in nombres, nombres)

    # ---- F11: un conjunto mal formado ----
    antes = bytes_de(MAIN)
    r = dsg(command='set', path=MAIN, component='Barra', prop='Anchors', value='[akLeft,,akTop]')
    check('F11 un conjunto mal formado: la gramatica de un valor (el parser del IDE) lo niega antes, nada escrito '
          '(ROJO: pasaba la gramatica propia)',
          mc.abre(r, 'SR_DESIGNER_SET_GRAMATICA_FMT') and bytes_de(MAIN) == antes, r[:400])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('cierre de la 1.34 (T6, F1, F2, P2, P3, P10, P11, F7, F11)')
