# -*- coding: utf-8 -*-
r"""Textos que mentian o callaban lo util (V27 y V28 de la 1.23: Fable y Opus sobre la 1.22.2).

Cada caso, medido en produccion antes de arreglarlo (24-oct-2026):

  T1  delphi_adb devices device=x: ADB-005 (la puerta juzga todo device dado) dice que se quite
  T2  delphi_styles view de un .bin.style: STYLE-003 ya no dice "this server cannot READ it"
      (es una cabecera FMX_STYLE y un flujo TPF0, que el servidor lee en un .dfm)
  T3  delphi_search pattern=*.pas;*.dfm busca en los dos (decia WS-005: una sola mascara),
      como delphi_list: UN lector del pattern
  T4  ...y un trozo que no es mascara se niega en los dos (list lo tomaba sin mirar), y las
      llaves de una expansion, WS-006 en los dos; un nombre que Windows da por bueno -
      parentesis, comilla - vale (lo juzga la RTL, como GetFiles; V17: rojo contra r1222bj)
  T5  add-searchpath %2E%2E\<carpeta que existe>: se anade (CFG-018 decia que no existia: se
      juzgaba sin desescapar, y msbuild lee ..)
  T6  ...lo desescapado pasa por la jaula: %2E%2E hacia fuera de las raices se niega por ella
  T7  ...y un %3B (un ';' que parte la lista de msbuild) se niega por sus caracteres
  T8  set FMX TextSettings.Font.Style: storedIn con el StyleExt que escribe el IDE (decia
      DSGN-165 "no se guarda")
  T9  delphi_diagnostics de un .inc: LSP-051 al momento (se quedaba en "in-progress": medido
      seis minutos con tres lineas)
  T10 set Name renombra los manejadores que el IDE nombro por el componente (Button1Click),
      no los de nombre propio ni el codigo que los llama - medido en el IDE con David; DSGN-103
      decia que el IDE no los renombra

  T11 view: el perfil que el IDE tiene para una plataforma (UNO para todos sus proyectos,
      RemoteProfiles\Default_<plataforma>; medido en el IDE con David) sale como ide-default;
      decia none

  T12 delphi_build target=Deploy sin profile= ni <Profile>: el del IDE para la plataforma, juzgado
      (David: "hazlo como el IDE"); paraba con "Missing profile name" tras compilar

Mutante: produccion antes de este bloque (r1222ar): T1-T9 rojos; antes de T10 (r1222as): T10;
antes de T11 (r1222at): T11; antes de T12 (r1222au): T12.

Uso:  python tests/python/test_textos_1230.py [exe]
"""
import glob, os, time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('textos1230')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
os.makedirs(JAIL)
os.makedirs(FUERA)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)


def escribe(p, datos):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'wb').write(datos)
    return p


antes_atomos = mc.atomos_rtl_nombres()
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='textos1230', t=900)
try:
    # --- T1 ------------------------------------------------------------------------
    r = srv.call('delphi_adb', {'command': 'devices', 'device': 'emulator-5554'})
    check('T1 adb devices device=x: ADB-005 dice que, si la orden no usa uno, se quite',
          # lo que lo dice, del catalogo: la cola de ADB-005 tras el dispositivo (su ultima frase incluida)
          mc.abre(r, 'SR_ADB_ALLOWLIST_FMT') and mc.trozo_de_formato('SR_ADB_ALLOWLIST_FMT', -1) in r, r[:400])

    # --- T2 ------------------------------------------------------------------------
    BIN = escribe(os.path.join(JAIL, 'sty', 'Prueba.bin.style'),
                  b'FMX_STYLE 2.0TPF0\x0fTStyleContainer\x00\x00\x00')
    r = srv.call('delphi_styles', {'command': 'view', 'path': BIN})
    check('T2 styles view de un .bin.style: STYLE-003 sin "cannot READ" (el servidor lee un TPF0)',
          # lo que dice tras el nombre, entero y del catalogo (que el TEXT .style es el que se lee)
          mc.abre(r, 'SR_STYLES_BINARY_FMT') and 'cannot READ' not in r
          and mc.trozo_de_formato('SR_STYLES_BINARY_FMT', 1) in r, r[:400])

    # --- T3, T4 --------------------------------------------------------------------
    BUS = os.path.join(JAIL, 'busca')
    escribe(os.path.join(BUS, 'UUno.pas'), b'unit UUno;\r\n// MARCA_T3\r\ninterface\r\nimplementation\r\nend.\r\n')
    escribe(os.path.join(BUS, 'UUno.dfm'), b"object F: TF\r\n  Caption = 'MARCA_T3'\r\nend\r\n")
    escribe(os.path.join(BUS, 'Otro.txt'), b'MARCA_T3\r\n')
    r = srv.call('delphi_search', {'query': 'MARCA_T3', 'path': BUS, 'pattern': '*.pas;*.dfm'})
    j = mc.como_json(r)
    check('T3 search pattern=*.pas;*.dfm: busca en los dos (y no en el .txt), como list',
          not mc.fallo(r) and j.get('total') == 2 and 'UUno.pas' in r and 'UUno.dfm' in r
          and 'Otro.txt' not in r, r[:400])
    r = srv.call('delphi_search', {'query': 'MARCA_T3', 'path': BUS, 'pattern': '*.pas;..\\*.txt'})
    r2 = srv.call('delphi_list', {'root': BUS, 'pattern': '*.pas;..\\*.txt'})
    check('T4 un trozo que no es una mascara (..\\*.txt): WS-005 en search Y en list',
          mc.abre(r, 'SR_WS_PATTERN_DEBE_SER_MASCARA_FMT') and mc.abre(r2, 'SR_WS_PATTERN_DEBE_SER_MASCARA_FMT'),
          (r[:200], r2[:200]))
    r = srv.call('delphi_search', {'query': 'MARCA_T3', 'path': BUS, 'pattern': '*.{pas,dfm}'})
    r2 = srv.call('delphi_list', {'root': BUS, 'pattern': '*.{pas,dfm}'})
    check('T4 ...y las llaves de una expansion, WS-006 en los dos',
          mc.abre(r, 'SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT')
          and mc.abre(r2, 'SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT'), (r[:200], r2[:200]))
    # un espacio en el nombre no abre ninguna ruta, y list lo tomaba (no se le quita)
    escribe(os.path.join(BUS, 'My Unit1.pas'), b'unit MyUnit1;\r\n// MARCA_T3\r\ninterface\r\nimplementation\r\nend.\r\n')
    r = srv.call('delphi_search', {'query': 'MARCA_T3', 'path': BUS, 'pattern': 'My Unit*.pas'})
    r2 = srv.call('delphi_list', {'root': BUS, 'pattern': 'My Unit*.pas'})
    check('T4 ...una mascara con espacio (My Unit*.pas) vale en los dos',
          mc.como_json(r).get('total') == 1 and mc.como_json(r2).get('total') == 1, (r[:200], r2[:200]))
    # el juez de una mascara es el de quien la usa, TDirectory.GetFiles (V17 de la
    # 1.23): la gramatica de la casa negaba nombres que Windows da por buenos
    escribe(os.path.join(BUS, 'Unit1 (copia).pas'), b'unit Unit1;\r\n// MARCA_T3\r\ninterface\r\nimplementation\r\nend.\r\n')
    escribe(os.path.join(BUS, "O'Brien.pas"), b'unit OBrien;\r\n// MARCA_T3\r\ninterface\r\nimplementation\r\nend.\r\n')
    r = srv.call('delphi_search', {'query': 'MARCA_T3', 'path': BUS, 'pattern': "Unit1 (copia)*.pas;O'Brien*.pas"})
    r2 = srv.call('delphi_list', {'root': BUS, 'pattern': "Unit1 (copia)*.pas;O'Brien*.pas"})
    check("T4 ...y una con parentesis o comilla (Unit1 (copia)*.pas;O'Brien*.pas), en los dos",
          mc.como_json(r).get('total') == 2 and mc.como_json(r2).get('total') == 2, (r[:200], r2[:200]))

    # --- T5, T6, T7 ----------------------------------------------------------------
    PDIR = os.path.join(JAIL, 'proy')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Sp', 'dir': PDIR})
    DPROJ = os.path.join(PDIR, 'Sp.dproj')
    os.makedirs(os.path.join(JAIL, 'lib1'))
    r = srv.call('delphi_config', {'command': 'add-searchpath', 'project': DPROJ, 'path': '%2E%2E\\lib1'})
    dp = open(DPROJ, 'rb').read().decode('utf-8-sig')
    check('T5 add-searchpath %2E%2E\\lib1 (lib1 existe junto al proyecto): se anade, como lo leera msbuild',
          mc.abre(r, 'SN_CONFIG_PATH_ADDED_FMT') and '%2E%2E\\lib1' in dp, r[:400])
    a = open(DPROJ, 'rb').read()
    r = srv.call('delphi_config', {'command': 'add-searchpath', 'project': DPROJ,
                                   'path': '%2E%2E\\%2E%2E\\fuera'})
    check('T6 ...%2E%2E\\%2E%2E\\fuera (FUERA de las raices, y existe): la jaula lo niega, nada escrito',
          # por la JAULA, la que dice el nombre (SR_JAIL_FMT): cualquier negativa menos MISSING
          # pasaba tambien con la de sus caracteres (revisor de baterias de la 1.27)
          mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT') and not mc.abre(r, 'SR_CONFIG_PATH_MISSING_FMT')
          and open(DPROJ, 'rb').read() == a, r[:400])
    r = srv.call('delphi_config', {'command': 'add-searchpath', 'project': DPROJ, 'path': 'lib1%3B..\\..\\fuera'})
    check('T7 ...un %3B (el ";" que parte la lista de msbuild): negado por sus caracteres, nada escrito',
          mc.abre(r, 'SR_CONFIG_PATH_CHARS') and open(DPROJ, 'rb').read() == a, r[:400])

    # --- T8 ------------------------------------------------------------------------
    FDIR = os.path.join(JAIL, 'fmx')
    srv.call('delphi_create', {'kind': 'project-fmx', 'name': 'Fx', 'dir': FDIR})
    fmx = [f for f in glob.glob(os.path.join(FDIR, '*.fmx'))]
    FMX = fmx[0] if fmx else os.path.join(FDIR, 'no-hay.fmx')
    mc.espera_info(srv.call, {'command': 'info', 'classname': 'TLabel', 'framework': 'fmx'})
    # su respuesta va en el detalle de T8: sin ella, un insert que fallo dejaba solo el DSGN-078 del set
    # (ciclo c9b del 5-nov: roja una vez, 65 s, y verde sola en 4 s)
    ri = srv.call('delphi_designer', {'command': 'insert', 'path': FMX, 'classname': 'TLabel',
                                      'component': 'Label9'}, t=300)
    r = srv.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Label9',
                                     'prop': 'TextSettings.Font.Style', 'value': '[fsBold]'}, t=300)
    t = open(FMX, 'rb').read().decode('utf-8-sig')
    check('T8 FMX TextSettings.Font.Style=[fsBold]: storedIn con el StyleExt que escribe el IDE, no notStored',
          not mc.fallo(r) and 'notStored' not in r and 'StyleExt' in mc.como_json(r).get('storedIn', '')
          and 'TextSettings.Font.StyleExt' in t, (r[:500], fmx, 'insert: ' + ri[:600]))

    # --- T9 ------------------------------------------------------------------------
    INC = escribe(os.path.join(PDIR, 'Defs.inc'), b'const\r\n  CINC = 1;\r\n')
    r = srv.call('delphi_diagnostics', {'path': INC})
    check('T9 diagnostics de un .inc junto a su .dproj: LSP-051 al momento (no "in-progress")',
          mc.abre(r, 'SR_LSP_LINT_INCLUDE_FMT'), r[:300])
    # T9b lo que el lint de una unidad NO ve: el error de dentro de un include suyo (revisor de la 1.38: 0 errores a
    # secas, y LSP-051 mandaba a lintar la unidad). Lo dice (LSP-066), con el que trae codigo; el de solo directivas, no
    escribe(os.path.join(PDIR, 'cuerpo.inc'), b'  Result := Totale + 1;\r\n')
    escribe(os.path.join(PDIR, 'solo.inc'), b'{$DEFINE ALGO}\r\n')
    UI9 = escribe(os.path.join(PDIR, 'UInc9.pas'),
                  b'unit UInc9;\r\n\r\ninterface\r\n\r\n{$I solo.inc}\r\n\r\nfunction Suma(A: Integer): Integer;\r\n\r\n'
                  b'implementation\r\n\r\nfunction Suma(A: Integer): Integer;\r\nvar\r\n  Total: Integer;\r\nbegin\r\n'
                  b'  Total := A;\r\n  {$I cuerpo.inc}\r\nend;\r\n\r\nend.\r\n')
    for _ in range(20):
        r = srv.call('delphi_diagnostics', {'path': UI9}, t=120) or ''
        if 'in progress' not in r and not mc.es(r, 'SN_LSP_HINT_HOVER_USAGES'):
            break
        time.sleep(3)
    nota = (mc.como_json(r) or {}).get('includesNote') or ''
    check('T9b diagnostics de una unidad cuyo include no compila: dice que lo de dentro de un include no esta '
          '(LSP-066), con el que trae codigo y sin el de solo directivas',
          mc.es(nota, 'SN_DIAG_INCLUDES_FMT') and 'cuerpo.inc' in nota and 'solo.inc' not in nota, r[:400])

    # --- T10 -----------------------------------------------------------------------
    # medido en el IDE con David (24-oct-2026), Button1 -> BtnOk en el Object Inspector:
    # Button1Click paso a BtnOkClick (declaracion, cabecera, OnClick del .dfm), Entrando
    # se quedo, y la llamada Button1Click(nil) de FormCreate tambien (no compila)
    MDIR = os.path.join(JAIL, 'manejador')
    escribe(os.path.join(MDIR, 'UManejador.pas'), (
        'unit UManejador;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;\r\n\r\n'
        'type\r\n  TFormManejador = class(TForm)\r\n    Button1: TButton;\r\n'
        '    procedure Button1Click(Sender: TObject);\r\n    procedure Entrando(Sender: TObject);\r\n'
        '    procedure FormCreate(Sender: TObject);\r\n  end;\r\n\r\nvar\r\n  FormManejador: TFormManejador;\r\n\r\n'
        'implementation\r\n\r\n{$R *.dfm}\r\n\r\nprocedure TFormManejador.Button1Click(Sender: TObject);\r\nbegin\r\n'
        "  Caption := 'hola';\r\nend;\r\n\r\nprocedure TFormManejador.Entrando(Sender: TObject);\r\nbegin\r\n"
        "  Caption := 'entra';\r\nend;\r\n\r\nprocedure TFormManejador.FormCreate(Sender: TObject);\r\nbegin\r\n"
        '  Button1Click(nil);\r\nend;\r\n\r\nend.\r\n').encode('ascii'))
    MDFM = escribe(os.path.join(MDIR, 'UManejador.dfm'), (
        "object FormManejador: TFormManejador\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'M'\r\n"
        "  ClientHeight = 200\r\n  ClientWidth = 300\r\n  OnCreate = FormCreate\r\n  object Button1: TButton\r\n"
        "    Left = 8\r\n    Top = 8\r\n    Width = 75\r\n    Height = 25\r\n    Caption = 'Button1'\r\n"
        "    TabOrder = 0\r\n    OnClick = Button1Click\r\n    OnEnter = Entrando\r\n  end\r\nend\r\n").encode('ascii'))
    r = srv.call('delphi_designer', {'command': 'set', 'path': MDFM, 'component': 'Button1', 'prop': 'Name',
                                     'value': 'BtnOk'}, t=300)
    pas = open(os.path.join(MDIR, 'UManejador.pas'), 'rb').read().decode('ascii')
    dfm = open(MDFM, 'rb').read().decode('ascii')
    j = mc.como_json(r)
    check('T10 set Name Button1 -> BtnOk renombra Button1Click como el IDE: declaracion, cabecera y OnClick',
          not mc.fallo(r) and 'procedure BtnOkClick(Sender: TObject);' in pas
          and 'procedure TFormManejador.BtnOkClick(Sender: TObject);' in pas
          and 'OnClick = BtnOkClick' in dfm and 'Button1Click -> BtnOkClick' in str(j.get('methodsRenamed')),
          (r[:500], pas[-400:]))
    check('T10 ...Entrando (nombre propio) se queda, y la llamada del codigo tambien, dicha en usesInCode',
          'OnEnter = Entrando' in dfm and 'procedure Entrando(Sender: TObject);' in pas
          and '  Button1Click(nil);' in pas and 'Button1Click(nil)' in str(j.get('usesInCode')),
          (j.get('usesInCode'), j.get('methodsWithOldName')))

    # --- T11 -----------------------------------------------------------------------
    # medido en el IDE con David (24-oct-2026): el perfil de una plataforma en el Project
    # Manager no se guarda en el proyecto; es UNO por plataforma para todos los proyectos,
    # RemoteProfiles\Default_<plataforma>. view decia profileSource none; el juez del valor,
    # el mismo registro que ve este servidor (el mismo contexto que esta bateria)
    import winreg
    # la version, la de la instalacion que usa el servidor (delphi_installs), no '37.0' a mano: con
    # otra activa se leia el perfil de otro IDE (revisor de baterias de la 1.27)
    VER = mc.instalacion_activa(srv.call).get('version', '')
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r'Software\Embarcadero\BDS\%s\RemoteProfiles' % VER) as k:
            del_ide = winreg.QueryValueEx(k, 'Default_Linux64')[0]
    except OSError:
        del_ide = ''
    # el FMX de T8, con Linux64 (sin <Profile>: add-platform sin profile=)
    FXP = os.path.join(FDIR, 'Fx.dproj')
    srv.call('delphi_config', {'command': 'add-platform', 'project': FXP, 'platform': 'Linux64'})
    r = srv.call('delphi_config', {'command': 'view', 'project': FXP, 'section': 'platforms'})
    lin = next((p for p in mc.como_json(r).get('platforms', []) if p.get('name') == 'Linux64'), {})
    check('T11 view: Linux64 sin <Profile> en el proyecto dice el perfil que el IDE tiene para la plataforma '
          '(ide-default, %s)' % (del_ide or 'ninguno en este registro'),
          (lin.get('profileSource') == 'ide-default' and lin.get('profile') == del_ide) if del_ide
          else lin.get('profileSource') == 'none', (lin, del_ide, r[:300]))

    # --- T12 -----------------------------------------------------------------------
    # David: "hazlo como el IDE" - sin profile= ni <Profile>, el deploy usa el perfil que el
    # IDE tiene para la plataforma y lo pasa por los MISMOS jueces: aqui su host no esta en
    # RemoteHosts y la puerta lo niega antes de compilar. Paraba con "Missing profile name"
    # (tras compilar)
    if del_ide:
        r = srv.call('delphi_build', {'project': FXP, 'platform': 'Linux64', 'target': 'Deploy'}, t=900)
        check('T12 Deploy de Linux64 sin perfil: toma el del IDE (%s) y lo juzga (su host, negado aqui), '
              'no "Missing profile name"' % del_ide,
              mc.rechazado(r) and 'Missing profile name' not in r and 'RemoteHosts' in r
              and (mc.catalogo()['SF_BUILD_PERFIL_DEL_IDE_FMT'] % (del_ide, 'Linux64')).strip() in r, r[:600])
    else:
        # el salto se VE, no pasa callado (revisor de baterias de la 1.27)
        print('NOTA: T12 no medido: el IDE de esta maquina no tiene perfil por defecto para Linux64')
finally:
    srv.cierra()
    print('atomos RTL nuevos de procesos muertos:', mc.atomos_rtl_dejados(antes_atomos))
    try:
        mc.fin('bateria de los textos que mentian (V27, V28)')
    finally:
        mc.borra(BASE)
