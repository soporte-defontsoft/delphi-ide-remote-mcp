# -*- coding: utf-8 -*-
"""Los paquetes con que compila un proyecto llegan al motor (-LU), 1.38, 24-dic-2026.

David: "no hemos conseguido el 100%, por que?". En los paquetes de diseno de los ejemplos del IDE, delphi_diagnostics daba
hasta 75 errores que dcc no da ("F2063 Could not compile used unit 'ToolsAPI'"), y definition, references y hover callaban
en los cuerpos de sus unidades. No era el motor: no le dabamos los requires del .dpk. Medido a pelo: sin la opcion calla
aunque se espere 12 s, y con ella contesta a la primera. La hermana de test_motor_salida_1231 (-NU).

  P1 los ajustes fabricados de un paquete llevan en -LU los requires de su .dpk (ROJA contra la 1.37.0)
  P2 diagnostics de una unidad que usa DesignIntf (solo viene en designide): sin errores (ROJA: F2063 y E2003)
  P3 ...y el compilador lo confirma: el paquete compila
  P4 definition dentro del cuerpo, en la PRIMERA llamada de un servidor recien arrancado
  P5 control: un error de verdad en esa unidad se sigue diciendo
  P6 control: los ajustes de un programa que no usa paquetes en ejecucion no llevan la opcion
  P7 los de uno que si (UsePackages), los suyos, y solo nombres: un trozo que no lo es no llega a la linea del motor
  P8 cada nivel del nombre de una unidad con puntos se declara en su cabecera
  U1 symbols de una unidad que ningun proyecto compila contesta (ROJA: -32603, y a la segunda el motor se caia): recibe
     los ajustes de una sin proyecto. Que nadie la compila se dice igual (LSP-021)
  U2 ...y definition de algo de la RTL desde ella (ROJA)
  U3 la posicion justo detras de un nombre es ese nombre (ROJA: salia el primero de la linea)
  U4 control: diagnostics de ella se niega como siempre
  U5 rename de algo de su interface: desde la 1.38 se renombra en su carpeta y lo DICE (RENAME-040 es un aviso; se
     negaba): solo se mira su carpeta, y quien lo use desde
     otra no se ve (RENAME-040)
  U7 references lo dice (LSP-064), aunque no quede nada sin verificar
  U8 lo que aconsejan: la unidad en el search path de un proyecto, y el rename cambia el uso de otra carpeta y compila
  U6 ...y el de una variable de una rutina, que no sale de ella, se aplica (ROJA: LSP-003)

Uso:  python tests/python/test_paquetes_del_motor_138.py [ruta-a-DelphiLspMcp.exe]
"""
import json, os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('paquetes_del_motor_138')
JAIL = os.path.join(BASE, 'jail')
APPDATA = os.path.join(BASE, 'appdata')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
D = os.path.join(JAIL, 'dis')
DPROJ = os.path.join(D, 'Disenio.dproj')
UNIDAD = os.path.join(D, 'UEditores.pas')
FUENTE = """unit UEditores;

interface

uses
  System.Classes, DesignIntf, DesignEditors;

type
  TNombreProperty = class(TStringProperty)
  public
    function GetAttributes: TPropertyAttributes; override;
  end;

procedure Register;

implementation

function TNombreProperty.GetAttributes: TPropertyAttributes;
begin
  Result := inherited GetAttributes + [paValueList];
end;

procedure Register;
begin
  RegisterPropertyEditor(TypeInfo(string), TComponent, 'Name', TNombreProperty);
end;

end.
"""
LS = FUENTE.split('\n')
# dos sobrecargas que solo difieren en TArray<string>: sin NINGUNOS ajustes el motor revienta con ella (-32603)
SUELTA = """unit USola;

interface

uses
  System.SysUtils, System.Classes;

function Une(const A: TArray<string>): string; overload;
function Une(const A: string): string; overload;
function Cuenta: Integer;

implementation

function Cuenta: Integer;
begin
  Result := 1;
end;

function Une(const A: TArray<string>): string;
begin
  Result := string.Join(',', A);
end;

function Une(const A: string): string;
begin
  var L := TStringList.Create;
  L.Text := A;
  Result := Une(L.ToStringArray) + IntToStr(L.Count);
end;

end.
"""


def servidor():
    return mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'LOCALAPPDATA': APPDATA}), nombre='paquetes', t=300)


def escribe(texto):
    with open(UNIDAD, 'w', newline='\r\n', encoding='ascii') as fh:
        fh.write(texto)


def paquetes_de(principal):
    f = mc.ajustes_fabricados(principal, APPDATA)
    m = re.search(r'(?:^|\s)-LU(\S*)', json.load(open(f, encoding='utf-8-sig'))['settings']['dccOptions']) if f else None
    return m.group(1).lower().split(';') if m else None


s = servidor()
try:
    r = s.call('delphi_create', {'kind': 'project-package', 'name': 'Disenio', 'dir': D})
    a = s.call('delphi_config', {'command': 'set-active', 'project': DPROJ, 'platform': 'Win32'})
    q = s.call('delphi_config', {'command': 'add-requires', 'project': DPROJ, 'requires': 'designide'})
    escribe(FUENTE)
    u = s.call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'path': UNIDAD})
    dpk = open(os.path.join(D, 'Disenio.dpk'), encoding='utf-8-sig').read()
    check('fixture: un paquete de diseno en Win32, con designide en su requires y la unidad', 'designide' in dpk and 'UEditores' in dpk,
          (r[:160], a[:160], q[:160], u[:160]))
finally:
    s.cierra()

s = servidor()
try:
    l = next(i for i, x in enumerate(LS) if 'RegisterPropertyEditor' in x)
    r = s.call('delphi_definition', {'path': UNIDAD, 'line': l, 'character': LS[l].index('TNombreProperty')})
    j = mc.como_json(r) or {}
    check('P4 definition en un cuerpo, la primera llamada de todas', j.get('line0') == next(i for i, x in enumerate(LS) if 'class(TString' in x)
          and j.get('name') == 'TNombreProperty', r[:400])
    p = paquetes_de(os.path.join(D, 'Disenio.dpk'))
    check('P1 los ajustes del motor llevan los requires del paquete', p is not None and {'rtl', 'designide'} <= set(p), p)
    r = s.call('delphi_diagnostics', {'path': UNIDAD})
    j = mc.como_json(r) or {}
    check('P2 diagnostics de una unidad que usa DesignIntf: sin errores', j.get('ok') is True and j.get('errors') == 0, r[:500])
    r = s.call('delphi_build', {'project': DPROJ, 'platform': 'Win32', 'config': 'Debug'})
    check('P3 ...y el compilador lo confirma', (mc.como_json(r) or {}).get('success') is True, r[:500])
    escribe(FUENTE.replace('[paValueList]', '[paNoExiste]'))
    r = s.call('delphi_diagnostics', {'path': UNIDAD})
    j = mc.como_json(r) or {}
    check('P5 control: un error de verdad se dice', (j.get('errors') or 0) > 0 and 'paNoExiste' in r and 'F2063' not in r, r[:500])

    D2 = os.path.join(JAIL, 'prog')
    P2 = os.path.join(D2, 'Prog.dproj')
    r = s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Prog', 'dir': D2})
    forma = [x for x in os.listdir(D2) if x.lower().endswith('.pas')][0]
    s.call('delphi_diagnostics', {'path': os.path.join(D2, forma)})
    check('P6 control: un programa sin paquetes en ejecucion, sin la opcion',
          mc.ajustes_fabricados(os.path.join(D2, 'Prog.dpr'), APPDATA) and paquetes_de(os.path.join(D2, 'Prog.dpr')) is None,
          paquetes_de(os.path.join(D2, 'Prog.dpr')))
    x = open(P2, encoding='utf-8-sig').read()
    n = x.replace('<DCC_ExeOutput>', '<UsePackages>true</UsePackages><DCC_UsePackage>rtl;vcl;mal -UC:\\Windows;vclimg</DCC_UsePackage>'
                  '<DCC_ExeOutput>', 1)
    check('fixture: UsePackages en el .dproj', n != x)
    with open(P2, 'w', encoding='utf-8-sig', newline='') as fh:
        fh.write(n)
    s.call('delphi_diagnostics', {'path': os.path.join(D2, forma)})
    p = paquetes_de(os.path.join(D2, 'Prog.dpr'))
    check('P7 los de uno que los usa, y solo nombres', p == ['rtl', 'vcl', 'vclimg'], p)

    # el nombre de una unidad con puntos, en su cabecera: hover conoce el primer nivel si hay otra que lo lleva, y
    # definition decia "aun indexa" (LSP-025)
    with open(P2, 'w', encoding='utf-8-sig', newline='') as fh:
        fh.write(x)
    for n in ('Mi.Uno', 'Mi.Dos'):
        with open(os.path.join(D2, n + '.pas'), 'w', newline='\r\n', encoding='ascii') as fh:
            fh.write('unit %s;\n\ninterface\n\nconst\n  C = 1;\n\nimplementation\n\nend.\n' % n)
        s.call('delphi_config', {'command': 'add-unit', 'project': P2, 'path': os.path.join(D2, n + '.pas')})
    da = []
    for c in (6, 9):
        j = mc.como_json(s.call('delphi_definition', {'path': os.path.join(D2, 'Mi.Dos.pas'), 'line': 0, 'character': c}))
        da.append((j.get('name'), j.get('line0'), j.get('character0')))
    check('P8 cada nivel del nombre de una unidad con puntos, en su cabecera', da == [('Mi', 0, 5), ('Dos', 0, 8)], da)

    # ...y una unidad que ningun proyecto compila
    D3 = os.path.join(BASE, 'suelta')
    os.makedirs(D3)
    U3 = os.path.join(D3, 'USola.pas')
    with open(U3, 'w', newline='\r\n', encoding='ascii') as fh:
        fh.write(SUELTA)
finally:
    s.cierra()

s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': D3, 'LOCALAPPDATA': APPDATA}), nombre='suelta', t=300)
try:
    LS3 = SUELTA.split('\n')
    r = s.call('delphi_symbols', {'path': U3})
    check('U1 symbols de una unidad sin proyecto, y que nadie la compila se dice',
          r.count('Une') >= 4 and not mc.es(r, 'SR_LSP_ERROR_FMT') and mc.es(r, 'SN_LSP_NO_SETTINGS_WARNING'), r[:400])
    l = next(i for i, x in enumerate(LS3) if 'IntToStr' in x)
    # (detras del JSON va la nota de que nadie la compila)
    r = s.call('delphi_definition', {'path': U3, 'line': l, 'character': LS3[l].index('IntToStr') + 2})
    j = mc.como_json(r.split(' [LSP-021]')[0])
    check('U2 definition de algo de la RTL desde ella', j.get('name') == 'IntToStr' and str(j.get('path', '')).lower().endswith('sysutils.pas'), r[:400])
    c = LS3[l].index('L.Count')
    r = s.call('delphi_definition', {'path': U3, 'line': l, 'character': c + 1})
    j = mc.como_json(r.split(' [LSP-021]')[0])
    lv = next(i for i, x in enumerate(LS3) if 'var L' in x)
    check('U3 justo detras de un nombre es ese nombre, no el primero de la linea', (j.get('name'), j.get('line0'), j.get('character0')) == ('L', lv, LS3[lv].index('L')), r[:400])
    r = s.call('delphi_diagnostics', {'path': U3})
    check('U4 control: diagnostics de ella se niega como siempre (LSP-035)', mc.es(r, 'SR_LSP_LINT_SIN_AJUSTES_FMT'), r[:300])
    # quien use desde otra carpeta lo que declara no se ve: solo lo local de una rutina
    g = next(i for i, x in enumerate(LS3) if x.startswith('function Cuenta'))
    r = s.call('delphi_rename_symbol', {'path': U3, 'line': g, 'character': 10, 'newname': 'Suma'})
    j = mc.como_json(r) or {}
    check('U5 rename de algo de su interface: un fichero suelto se renombra, y dice que solo se ha mirado su carpeta '
          '(RENAME-040, un aviso; hasta la 1.37 se negaba)', j.get('applicable') is True and
          mc.es(str(j.get('warnings')), 'SN_RENAME_SIN_PROYECTO_FMT') and not j.get('blockers'), r[:700])
    r = s.call('delphi_references', {'path': U3, 'line': g, 'character': 10})
    j = mc.como_json(r)
    check('U7 references dice que solo ha mirado su carpeta, aunque no quede nada sin verificar', j.get('unverified') == [] and
          mc.es(j.get('noProjectNote', ''), 'SN_REFS_SIN_PROYECTO'), r[:700])
    r = s.call('delphi_rename_symbol', {'path': U3, 'line': lv, 'character': LS3[lv].index('L'), 'newname': 'Lineas', 'mode': 'apply'})
    check('U6 ...y el de una variable de una rutina se aplica', (mc.como_json(r) or {}).get('applied') is True and
          open(U3, encoding='ascii').read().count('Lineas') == 4, r[:600])

    # lo que aconsejan RENAME-040 y LSP-064: en su proyecto, el uso de la otra carpeta cambia y compila
    P4 = os.path.join(D3, 'prg', 'Lleva.dproj')
    U4 = os.path.join(D3, 'otra', 'UUsa.pas')
    os.makedirs(os.path.dirname(U4))
    with open(U4, 'w', newline='\r\n', encoding='ascii') as fh:
        fh.write('unit UUsa;\n\ninterface\n\nfunction Dos: Integer;\n\nimplementation\n\nuses\n  USola;\n\n'
                 'function Dos: Integer;\nbegin\n  Result := Cuenta + 1;\nend;\n\nend.\n')
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Lleva', 'dir': os.path.dirname(P4)})
    s.call('delphi_config', {'command': 'add-unit', 'project': P4, 'path': U4})
    a = s.call('delphi_config', {'command': 'add-searchpath', 'project': P4, 'path': '..'})
    check('fixture: un proyecto que lista UUsa y busca en la carpeta de USola', 'UUsa' in open(os.path.join(D3, 'prg', 'Lleva.dpr'), encoding='utf-8-sig').read()
          and '..' in str(re.findall(r'<DCC_UnitSearchPath>([^<]*)', open(P4, encoding='utf-8-sig').read())), a[:300])
    r = s.call('delphi_rename_symbol', {'path': U3, 'line': g, 'character': 10, 'newname': 'Suma', 'mode': 'apply'})
    b = s.call('delphi_build', {'project': P4})
    check('U8 con ella en el search path de un proyecto se aplica, con el uso de la otra carpeta, y compila', (mc.como_json(r) or {}).get('applied') is True and
          'Result := Suma + 1' in open(U4, encoding='ascii').read() and (mc.como_json(b) or {}).get('success') is True, (r[:500], b[:300]))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('los paquetes del motor 1.38')
