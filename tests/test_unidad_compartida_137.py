"""1.37.0: una unidad que compilan varios proyectos, preguntada por David el 22-dic-2026 ("miramos solo si estan
dentro de los .dpr o mas cosas?"). references y rename_symbol solo buscaban a los que la alcanzan por su ruta de
busqueda: de dos que la LISTAN (lo que escribe el IDE al anadirla) se veia uno, y el rename rompia al otro diciendo
applicable. Rojo contra la 1.36.2.

  R1 references desde la unidad: los tres proyectos (dos la listan, uno la alcanza por search path)
  R2 ...y desde un uso, los mismos
  R3 ...y el uso que un proyecto tiene en una carpeta suya de fuera de la del .dproj (guarda: la 1.36.2 lo ve si es el\n     proyecto que elige)
  R4 rename_symbol allroots=true: los tres siguen compilando
  S1 rename_symbol, sin mas: SOLO nuestro proyecto (David, 22-dic-2026: "nos centramos en nuestro proyecto"): el del
     fichero desde el que se pide cambia y compila, los demas ni un byte, y se dice (project, RENAME-035)
  S2 ...y uno AJENO metido en nuestra carpeta, con el nombre en una cadena de codigo, no lo niega: se nombra (otherProjects)
  S3 el Name de un form, solo en el nuestro: otro que lista el mismo form no se toca, y uno con OTRO form del mismo
     nombre tampoco (va por la ruta)
  S4 rename de la clase de ese form pedido desde el otro proyecto: RENAME-036, sin tocar nada
  R5 control: un proyecto con OTRA unidad del mismo nombre no se toca
  R6 una raiz de OTRA unidad de disco, tambien LOCAL, no se mira y se dice (skippedRoots, LSP-057); con allroots=true, si
     (David, 22-dic-2026: "no buscar en unidades distintas a la del proyecto, sean de red o no"). NOTA con un solo disco
  R7 guarda: con la raiz declarada por su forma corta (8.3), cada fichero se mira una vez (visto dos, era homonimo de si
     mismo y el rename se negaba: RENAME-017)

Usage:  python tests/test_unidad_compartida_137.py [path-to-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('unidad_compartida_137'))
J = os.path.join(BASE, 'jail')
os.makedirs(os.path.join(J, 'Comun'))
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J}), nombre='compartida-137', t=600)

COMUN = ('unit UComun;\r\n\r\ninterface\r\n\r\nfunction Suma(A, B: Integer): Integer;\r\n\r\nimplementation\r\n\r\n'
         'function Suma(A, B: Integer): Integer;\r\nbegin\r\n  Result := A + B;\r\nend;\r\n\r\nend.\r\n')
U = os.path.join(J, 'Comun', 'UComun.pas')
mc.escribe_bytes(U, COMUN.encode())
P, USO = {}, {}


def cfg(**k):
    return s.call('delphi_config', k, t=300)


def proyecto(n, comun, carpeta=None):
    """Un proyecto de consola que usa Suma: comun = la unidad que lista, '' = la alcanza por search path."""
    d = os.path.join(J, n)
    s.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': d}, t=180)
    P[n] = os.path.join(d, n + '.dproj')
    if comun:
        cfg(command='add-unit', project=P[n], path=comun)
    else:
        cfg(command='add-searchpath', project=P[n], path='..\\Comun')
    USO[n] = os.path.join(carpeta or d, 'UUsa%s.pas' % n)
    os.makedirs(os.path.dirname(USO[n]), exist_ok=True)
    mc.escribe_bytes(USO[n], ('unit UUsa%s;\r\ninterface\r\nfunction F: Integer;\r\nimplementation\r\nuses UComun;\r\n'
                              'function F: Integer;\r\nbegin\r\n  Result := Suma(1, 2);\r\nend;\r\nend.\r\n' % n).encode())
    cfg(command='add-unit', project=P[n], path=USO[n])


def compilan():
    return {n: (mc.como_json(s.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=600)) or {}).get('success')
            for n, p in P.items()}


def refs(f, linea, col):
    for _ in range(6):
        r = s.call('delphi_references', {'path': f, 'line': linea, 'character': col}, t=600)
        if not mc.es(r, 'SR_LSP_ENGINE_STOPPED'):
            break
    return r


def vistos(r):
    return sorted(n for n in USO if os.path.basename(USO[n]) in r)


try:
    proyecto('PListaA', U)
    proyecto('PListaB', U)
    proyecto('PRuta', '')
    proyecto('PFuera', U, os.path.join(J, 'FuentesDeFuera'))
    otra = os.path.join(J, 'Ajena', 'UComun.pas')
    os.makedirs(os.path.dirname(otra))
    mc.escribe_bytes(otra, COMUN.encode())
    proyecto('PAjena', otra)
    TODOS = ['PFuera', 'PListaA', 'PListaB', 'PRuta']
    antes = compilan()
    check('(preparacion) los cinco compilan', all(antes.values()), antes)
    r = refs(U, 4, 9)
    j = mc.como_json(r) or {}
    conf = str(j.get('confirmed'))
    check('R1 references desde la unidad: los que la listan y el que la alcanza (ROJO: PListaB no)',
          all(n in vistos(conf) for n in ('PListaA', 'PListaB', 'PRuta')), (vistos(conf), r[:500]))
    check('R3 ...y el uso de una carpeta de fuera de la de su .dproj', 'PFuera' in vistos(conf), vistos(conf))
    r = refs(USO['PRuta'], 7, 13)
    conf2 = str((mc.como_json(r) or {}).get('confirmed'))
    check('R2 ...y desde un uso, los mismos (ROJO)', vistos(conf2) == TODOS, (vistos(conf2), r[:500]))

    def fuentes():
        return {os.path.relpath(os.path.join(c, f), J): mc.bytes_de(os.path.join(c, f)) for c, _, fs in os.walk(J)
                for f in fs if f.lower().endswith(('.pas', '.dpr', '.dproj', '.dfm')) and mc.PAPELERA not in c}

    def cambiados(antes):
        return sorted(k for k, v in fuentes().items() if antes.get(k) != v)

    # S1: desde el uso de PListaB
    foto = fuentes()
    r = s.call('delphi_rename_symbol', {'path': USO['PListaB'], 'line': 7, 'character': 13, 'newname': 'Total',
                                        'mode': 'apply'}, t=900)
    j = mc.como_json(r) or {}
    check('S1 rename desde PListaB: cambian su uso y la unidad, y nada mas',
          j.get('applied') is True and cambiados(foto) == ['Comun\\UComun.pas', 'PListaB\\UUsaPListaB.pas'], (cambiados(foto), r[-600:]))
    check('S1 ...lo dice: project, y RENAME-035',
          'PListaB.dproj' in j.get('project', '') and mc.es(j.get('otherProjectsNote', ''), 'SN_RENAME_SOLO_SU_PROYECTO'), r[-600:])
    c = compilan()
    check('S1 ...el nuestro compila', c['PListaB'] is True, c)
    r = s.call('delphi_rename_symbol', {'path': USO['PListaB'], 'line': 7, 'character': 13, 'newname': 'Suma',
                                        'mode': 'apply'}, t=900)
    check('S1 ...y de vuelta, todo como estaba', cambiados(foto) == [], (cambiados(foto), r[-400:]))

    # S2: un proyecto ajeno DENTRO de la carpeta de PListaB, con 'Suma' de cadena que nombra
    dentro = os.path.join(J, 'PListaB', 'Dentro')
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Dentro', 'dir': dentro}, t=180)
    f = os.path.join(dentro, 'UDentro.pas')
    mc.escribe_bytes(f, ("unit UDentro;\r\ninterface\r\nfunction G: string;\r\nfunction Suma(A: Integer): Integer;\r\nimplementation\r\n"
                         "function G: string;\r\nbegin\r\n  Result := 'Suma';\r\nend;\r\nfunction Suma(A: Integer): Integer;\r\n"
                         'begin\r\n  Result := A;\r\nend;\r\nend.\r\n').encode())
    cfg(command='add-unit', project=os.path.join(dentro, 'Dentro.dproj'), path=f)
    r = s.call('delphi_rename_symbol', {'path': USO['PListaB'], 'line': 7, 'character': 13, 'newname': 'Total'}, t=900)
    j = mc.como_json(r) or {}
    check('S2 uno ajeno dentro de nuestra carpeta no niega el rename, y se nombra (ROJO: RENAME-020)',
          j.get('applicable') is True and 'Dentro.dproj' in str(j.get('otherProjects')), (j.get('blockers'), j.get('otherProjects')))
    mc.borra(dentro)  # con allroots=true si contaria, y su cadena lo niega (RENAME-020)

    r = s.call('delphi_rename_symbol', {'path': U, 'line': 4, 'character': 9, 'newname': 'Total', 'mode': 'apply',
                                        'allroots': True}, t=900)
    despues = compilan()
    check('R4 rename apply allroots=true: aplicado, y los cinco siguen compilando (ROJO: PListaB, E2003)',
          (mc.como_json(r) or {}).get('applied') is True and all(despues.values()), (despues, r[-900:]))
    check('R5 control: la otra UComun y su uso, sin tocar',
          'Suma' in mc.lee(otra) and 'Suma(1, 2)' in mc.lee(USO['PAjena']) and 'Total(1, 2)' in mc.lee(USO['PRuta']), r[:400])

    # S3 y S4: Uno y Dos, cada uno SU UVenta; Tres lista la de Uno
    F = {}
    for n in ('Uno', 'Dos', 'Tres'):
        d = os.path.join(J, n)
        s.call('delphi_create', {'kind': 'project-vcl', 'name': n, 'dir': d}, t=180)
        F[n] = os.path.join(d, n + '.dproj')
    for n in ('Uno', 'Dos'):
        s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UVenta', 'dir': os.path.join(J, n), 'formname': 'Venta', 'project': F[n]})
    venta = os.path.join(J, 'Uno', 'UVenta.pas')
    cfg(command='add-unit', project=F['Tres'], path=venta)
    f = os.path.join(J, 'Tres', 'UAbre.pas')
    mc.escribe_bytes(f, b'unit UAbre;\r\ninterface\r\nprocedure Abre;\r\nimplementation\r\nuses UVenta;\r\nprocedure Abre;\r\nbegin\r\n'
                     b'  TVenta.Create(nil).Show;\r\nend;\r\nend.\r\n')
    cfg(command='add-unit', project=F['Tres'], path=f)
    foto = fuentes()
    r = s.call('delphi_rename_symbol', {'path': f, 'line': 7, 'character': 3, 'newname': 'TFactura', 'mode': 'apply'}, t=900)
    check('S4 la clase de un form que sirve OTRO proyecto: RENAME-036 y nada cambia',
          mc.es(r, 'SR_RENAME_RAIZ_DE_OTRO_FMT') and cambiados(foto) == [], (cambiados(foto), r[:500]))
    r = s.call('delphi_designer', {'command': 'set', 'path': venta[:-4] + '.dfm', 'component': 'Venta', 'prop': 'Name',
                                   'value': 'Factura'}, t=300)
    check('S3 el Name del form de Uno: solo Uno, ni Tres (lo lista) ni Dos (otro form igual), y se dice (ROJO: Tres tambien)',
          (mc.como_json(r) or {}).get('applied') is True and
          cambiados(foto) == ['Uno\\UVenta.dfm', 'Uno\\UVenta.pas', 'Uno\\Uno.dpr', 'Uno\\Uno.dproj'] and
          mc.es(r, 'SN_RENAME_SOLO_SU_PROYECTO'), (cambiados(foto), r[-700:]))
finally:
    s.cierra()

# R7
CORTA = mc.carpeta('unidad_compartida_137_corta')
if '~' not in CORTA:
    print('NOTA: R7 no se mide: el temporal de esta maquina no tiene forma corta')
else:
    s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv7')), mc.entorno({'DELPHI_MCP_ROOTS': CORTA}),
                 nombre='compartida-137-corta', t=600)
    try:
        d = os.path.join(CORTA, 'P')
        s.call('delphi_create', {'kind': 'project-console', 'name': 'P', 'dir': d}, t=180)
        s.call('delphi_create', {'kind': 'unit', 'name': 'UComun', 'dir': d, 'project': os.path.join(d, 'P.dpr'),
                                 'content': COMUN})
        r = s.call('delphi_rename_symbol', {'path': os.path.join(d, 'UComun.pas'), 'line': 4, 'character': 9,
                                            'newname': 'Total'}, t=600)
        j = mc.como_json(r) or {}
        check('R7 raiz en su forma corta: el rename es aplicable, con los dos usos una vez',
              j.get('applicable') is True and j.get('occurrences') == 2, r[-700:])
    finally:
        s.cierra()
mc.borra(CORTA)

# R6: la otra raiz, en el disco de este repo si no es el del temporal
otro_disco = os.path.splitdrive(os.path.abspath(mc.REPO))[0]
OTRO = os.path.join(otro_disco + os.sep, 'mcp-otra-unidad-%d' % os.getpid())
try:
    if otro_disco.lower() == os.path.splitdrive(BASE)[0].lower():
        raise OSError('el repo y el temporal estan en el mismo disco')
    os.makedirs(OTRO)
except OSError as e:
    print('NOTA: R6 no se mide: %s' % e)
else:
    s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv6')), mc.entorno({'DELPHI_MCP_ROOTS': J + ';' + OTRO}),
                 nombre='compartida-137-discos', t=600)
    try:
        d = os.path.join(OTRO, 'PLejos')
        s.call('delphi_create', {'kind': 'project-console', 'name': 'PLejos', 'dir': d}, t=180)
        cfg(command='add-searchpath', project=os.path.join(d, 'PLejos.dproj'), path=os.path.dirname(U))
        j = mc.como_json(refs(U, 4, 9)) or {}
        check('R6 una raiz de otro disco local: no se mira y se dice (ROJO: se miraba)',
              'PLejos' not in str(j.get('scope')) and 'mcp-otra-unidad' in str(j.get('skippedRoots')) and
              mc.es(j.get('skippedRootsNote', ''), 'SN_REFS_RAICES_DE_RED_FMT'), (j.get('scope'), j.get('skippedRoots')))
        r = s.call('delphi_references', {'path': U, 'line': 4, 'character': 9, 'allroots': True}, t=600)
        j = mc.como_json(r) or {}
        check('R6 ...con allroots=true, si', 'PLejos' in str(j.get('scope')) and 'skippedRoots' not in j, r[:400])
    finally:
        s.cierra()
        mc.borra(OTRO)

mc.borra(BASE)
mc.fin('1.37.0: una unidad que compilan varios proyectos')
