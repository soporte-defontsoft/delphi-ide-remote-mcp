"""1.37.0: lo NUESTRO que un rename encuentra por el search path, sin que nadie lo liste (revisor de la r3, 22-dic-2026;
cada caso, medido antes de tocar). O cambia y compila, o se niega diciendo donde: nunca aplicado y el proyecto roto.

  T1 un uso en una carpeta de SOLO LECTURA: references lo ensena, y el preview ya dice que ese fichero no se escribe
     (RENAME-028). ROJO en la r3 y en la 1.36.2: aplicado, sin nombrarla, E2003
  T2 el override de una hija a traves de una unidad intermedia que no escribe el nombre: cambia. ROJO: aplicado, E2137
  T3 una cadena con el nombre en una unidad que no nombra la del simbolo: ni lo niega ni cambia, es una mencion.
     ROJO en la r3 (RENAME-020)
  T4 un uso en un .inc de una carpeta del search path: se niega (el motor no lo confirma). ROJO: aplicado, E2003
  T5 la raiz de un modulo de datos, con un form que nadie lista atado a el (DataSource = DM.DS1): cambia tambien.
     ROJO: se quedaba en DM.DS1, sin decirlo
  T6 saber que compila el proyecto cuesta decimas. ROJO en la r4 (1,6 s en cada rename y cada references de un proyecto
     de tres unidades, 0,2 en la 1.36.2): por cada carpeta de la Library del IDE se comparaban las ~60, en el disco. Lo
     vio la comparacion de tiempos de la puerta, ninguna bateria: todas median que acertara. Se mide con references:
     desde la 1.38 un preview compila el proyecto (0,5 s del compilador), y con el tope de 1 s salia roja al azar

Usage:  python tests/python/test_rename_search_path_137.py [path-to-DelphiLspMcp.exe]
"""
import os
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('rename_search_path_137'))
J = os.path.join(BASE, 'jail')
FIJO = os.path.join(J, 'Fijo')
os.makedirs(FIJO)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True, con_conversor=True),
             mc.entorno({'DELPHI_MCP_ROOTS': J, 'DELPHI_MCP_READONLY_PATHS': FIJO}), nombre='rename-busca-137', t=600)

SUMA = ('unit %s;\ninterface\nfunction Suma(A, B: Integer): Integer;\nimplementation\n'
        'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\nend.\n')


def escribe(ruta, texto):
    p = os.path.join(J, ruta)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    mc.escribe_bytes(p, texto.replace('\n', '\r\n').encode())
    return p


def funcion(ruta, usa, expresion, nombre='G', tipo='Integer'):
    n = os.path.splitext(os.path.basename(ruta))[0]
    return escribe(ruta, 'unit %s;\ninterface\nfunction %s: %s;\nimplementation\n%sfunction %s: %s;\nbegin\n  Result := %s;\nend;\nend.\n'
                   % (n, nombre, tipo, usa and 'uses %s;\n' % usa, nombre, tipo, expresion))


def proyecto(n, dpr, *busca):
    s.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': os.path.join(J, n)}, t=180)
    f = escribe(os.path.join(n, n + '.dpr'), 'program %s;\n{$APPTYPE CONSOLE}\n%s' % (n, dpr))
    proy = os.path.join(J, n, n + '.dproj')
    for b in busca:
        s.call('delphi_config', {'command': 'add-searchpath', 'project': proy, 'path': '..\\' + b}, t=300)
    return proy, f


def compila(proy):
    return (mc.como_json(s.call('delphi_build', {'project': proy, 'platform': 'Win64'}, t=600)) or {}).get('success')


def renombra(que, proy, f, linea, col, nuevo):
    antes = compila(proy)
    r = s.call('delphi_rename_symbol', {'path': f, 'line': linea, 'character': col, 'newname': nuevo, 'mode': 'apply'}, t=900)
    j = mc.como_json(r) or {}
    ya = compila(proy)
    check('%s: nunca aplicado y roto' % que, antes is True and ya is True, (antes, j.get('applied'), ya, r[-700:]))
    return j, r


try:
    # T1
    escribe('NucleoUno\\UBase.pas', SUMA % 'UBase')
    uso = funcion('Fijo\\UExtra.pas', 'UBase', 'Suma(1, 2)')
    proy, dpr = proyecto('AppUno', 'uses UBase, UExtra;\nbegin\n  Writeln(Suma(3, 4) + G);\nend.\n', 'NucleoUno', 'Fijo')
    for _ in range(6):
        r = s.call('delphi_references', {'path': dpr, 'line': 4, 'character': 11}, t=600)
        if not mc.es(r, 'SR_LSP_ENGINE_STOPPED'):
            break
    check('T1 references: el uso en una carpeta de solo lectura (ROJO: ni una palabra)',
          'UExtra.pas' in str((mc.como_json(r) or {}).get('confirmed')), r[:600])
    r = s.call('delphi_rename_symbol', {'path': dpr, 'line': 4, 'character': 11, 'newname': 'Mas'}, t=900)
    j = mc.como_json(r) or {}
    check('T1 ...el PREVIEW ya dice que no, y que fichero (RENAME-028)',
          j.get('applicable') is False and mc.es(str(j.get('blockers')), 'SR_RENAME_RAIZ_NO_ESCRIBE_FMT') and
          'UExtra.pas' in str(j.get('blockers')), r[-700:])
    j, r = renombra('T1 un uso en una carpeta de solo lectura (ROJO: E2003)', proy, dpr, 4, 11, 'Mas')
    check('T1 ...y no se escribe nada', j.get('applied') is False and 'Suma(1, 2)' in mc.lee(uso) and 'Suma(3, 4)' in mc.lee(dpr), r[-500:])

    # T2
    escribe('NucleoDos\\UBasc.pas', 'unit UBasc;\ninterface\ntype\n  TBase = class\n    procedure Pinta; virtual;\n  end;\nimplementation\n'
            'procedure TBase.Pinta;\nbegin\nend;\nend.\n')
    medio = escribe('Negocio\\UMedio.pas', 'unit UMedio;\ninterface\nuses UBasc;\ntype\n  TMedio = class(TBase)\n    X: Integer;\n  end;\n'
                    'implementation\nend.\n')
    hija = escribe('Negocio\\UHija.pas', 'unit UHija;\ninterface\nuses UMedio;\ntype\n  THija = class(TMedio)\n    procedure Pinta; override;\n'
                   '  end;\nimplementation\nprocedure THija.Pinta;\nbegin\nend;\nend.\n')
    proy, dpr = proyecto('AppDos', 'uses UBasc, UHija;\nvar\n  B: TBase;\nbegin\n  B := THija.Create;\n  B.Pinta;\nend.\n', 'NucleoDos', 'Negocio')
    foto = mc.bytes_de(medio)
    j, r = renombra('T2 un override a traves de una unidad que no escribe el nombre (ROJO: E2137)', proy, dpr, 7, 5, 'Dibuja')
    check('T2 ...cambia en la hija, y la intermedia ni un byte',
          j.get('applied') is True and mc.lee(hija).count('Dibuja') == 2 and 'Pinta' not in mc.lee(hija) and mc.bytes_de(medio) == foto, r[-700:])

    # T3
    escribe('NucleoTres\\UBasTres.pas', SUMA % 'UBasTres')
    suelta = funcion('Prosa\\USuelta.pas', '', "'Suma'", 'T', 'string')
    proy, dpr = proyecto('AppTres', 'uses UBasTres, USuelta;\nbegin\n  Writeln(Suma(3, 4), T);\nend.\n', 'NucleoTres', 'Prosa')
    j, r = renombra('T3 una cadena de una unidad que no tiene que ver', proy, dpr, 4, 11, 'Mas')
    check('T3 ...no lo niega (ROJO: RENAME-020), se queda, y se dice que es una mencion (RENAME-007)',
          j.get('applied') is True and "'Suma'" in mc.lee(suelta) and j.get('mentionsCount', 0) >= 1 and
          mc.es(str(j.get('warnings')), 'SN_RENAME_MENTIONS_FMT'), r[-900:])

    # T4
    escribe('NucleoCuatro\\UBasCuatro.pas', SUMA % 'UBasCuatro')
    escribe('Trozos\\UTrozo.inc', 'function Usa: Integer;\nbegin\n  Result := Suma(3, 1);\nend;\n')
    proy, dpr = proyecto('AppCuatro', 'uses UBasCuatro;\n{$I UTrozo.inc}\nbegin\n  Writeln(Suma(3, 4) + Usa);\nend.\n', 'NucleoCuatro', 'Trozos')
    j, r = renombra('T4 un uso en un .inc de una carpeta del search path (ROJO: E2003)', proy, dpr, 5, 11, 'Mas')
    check('T4 ...negado, con el fichero en "unverified"', j.get('applied') is False and 'UTrozo.inc' in str(j.get('unverified')), r[-700:])

    # T5
    d = os.path.join(J, 'AppCinco')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'AppCinco', 'dir': d}, t=180)
    proy = os.path.join(d, 'AppCinco.dproj')
    escribe('AppCinco\\UDM.pas', 'unit UDM;\ninterface\nuses System.Classes, Data.DB;\ntype\n  TDM = class(TDataModule)\n    DS1: TDataSource;\n'
            '  end;\nvar\n  DM: TDM;\nimplementation\n{$R *.dfm}\nend.\n')
    dm = escribe('AppCinco\\UDM.dfm', 'object DM: TDM\n  Height = 150\n  Width = 215\n  object DS1: TDataSource\n    Left = 8\n    Top = 8\n  end\nend\n')
    s.call('delphi_config', {'command': 'add-unit', 'project': proy, 'path': os.path.join(d, 'UDM.pas')}, t=300)
    escribe('Vistas\\UVista.pas', 'unit UVista;\ninterface\nuses System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.DBCtrls, UDM;\ntype\n'
            '  TVista = class(TForm)\n    DBEdit1: TDBEdit;\n  end;\nvar\n  Vista: TVista;\nimplementation\n{$R *.dfm}\nend.\n')
    vista = escribe('Vistas\\UVista.dfm', 'object Vista: TVista\n  Left = 0\n  Top = 0\n  object DBEdit1: TDBEdit\n    Left = 8\n    Top = 8\n'
                    '    Width = 121\n    Height = 21\n    DataSource = DM.DS1\n    TabOrder = 0\n  end\nend\n')
    s.call('delphi_config', {'command': 'add-searchpath', 'project': proy, 'path': '..\\Vistas'}, t=300)
    x = os.path.join(d, 'AppCinco.dpr')
    mc.escribe_bytes(x, mc.lee(x).replace('uses\r\n', 'uses\r\n  UVista,\r\n', 1).encode())
    antes = compila(proy)
    r = s.call('delphi_designer', {'command': 'set', 'path': dm, 'component': 'DM', 'prop': 'Name', 'value': 'Datos'}, t=300)
    j = mc.como_json(r) or {}
    check('T5 el Name de un modulo de datos: el form del search path que lo nombra cambia tambien (ROJO: DM.DS1, sin decirlo)',
          antes is True and j.get('applied') is True and 'DataSource = Datos.DS1' in mc.lee(vista) and 'UVista.dfm' in r and
          compila(proy) is True, (antes, r[:700]))

    # T6 (el mejor de cuatro: la carga de la maquina suma, nunca resta)
    proy, dpr = proyecto('AppSeis', 'uses UBase;\nbegin\n  Writeln(Suma(3, 4));\nend.\n', 'NucleoUno')
    tardo = []  # (segundos, si acerto) de cada uno: solo cuenta el tiempo de uno que contesto bien (M07, auditoria de la 1.37)
    for _ in range(4):
        t0 = time.time()
        r = s.call('delphi_references', {'path': dpr, 'line': 4, 'character': 11}, t=600)
        tardo.append((round(time.time() - t0, 2), 'AppSeis.dpr' in str((mc.como_json(r) or {}).get('confirmed'))))
    check('T6 references en caliente, por debajo de 1 s (ROJO en la r4: 1,6 el mejor; ahora, 0,4)',
          min((x for x, bien in tardo if bien), default=99) < 1.0, (tardo, r[-400:]))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.37.0: lo nuestro que un rename encuentra por el search path')
