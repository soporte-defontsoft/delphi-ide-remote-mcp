# -*- coding: utf-8 -*-
"""1.38: lo que contaron los agentes en sus informes del 25 y el 26-dic-2026, y que cabe en una prueba corta. Los demas,
cada uno con los suyos: la tanda de insert con una clase sin paquete, T17 de test_insert_juntas_138; la propiedad de un
Delphi viejo, W15 de test_build_lista_blanca_1212; los plazos, test_plazo_con_latidos_138.

  D1 delphi_diagnostics de una unidad con 120 errores y un aviso: 50 en la respuesta, la cuenta de todos entera y la nota
     que lo dice (ROJO sin el arreglo: una unidad real contesto 194.000 caracteres)
  D2 ...los errores delante: el aviso, que va en la primera rutina, no quita el sitio a ninguno
  D3 (guarda) con pocos, todos y sin nota
  C1 delphi_build verbosity=verbose con out=: la cola de la respuesta es la corta (ROJO: 36 KB, una linea sola de 23)
  C2 (guarda) sin out=, la de siempre
  B1 una unidad con el BOM dos veces: delphi_read lo dice (ROJO sin el arreglo: audit=clean)
  B2 ...insert y check-binding del form de esa unidad: DSGN-282, que lo nombra, y nada escrito (ROJO: DSGN-077 "la clase no
     esta declarada", y unidades que faltan y estan)
  B3 ...lint no da por buena esa unidad (ROJO: "its .pas matches it")
  B4 ...y se quita con lo que dice el mensaje: la linea 1 por ella misma (ROJO: EDIT-092). Queda como nacio, byte a byte
  B5, B6 ...tambien con la marca en el ancla o con tres, y con ella en medio del fichero (revisor de la 1.38)
  M1 un TMenuItem con parent= su menu: DSGN-210, como meterlo a mano, a la primera (ROJO: DSGN-208 mandaba a insertarlo sin
     parent=, que se niega)
  M2 un TTimer con parent= un panel: DSGN-208 con las dos salidas, y nada escrito
  S1 create kind=unit suelta dice que add-unit vale con un .dpr sin .dproj, y vale

Uso:  python tests/test_informes_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('informes_138')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
TOPE = mc.entero_del_fuente('Server/Mcp.Tools.DelphiExtra.pas', 'TOPE_DIAGNOSTICOS')
BOM = b'\xef\xbb\xbf'
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='informes-138', t=300)


def unidad(nombre, malas):
    """Una unidad con un aviso (una variable sin usar) en su primera rutina y MALAS llamadas a lo que no existe."""
    ls = ['unit %s;' % nombre, '', 'interface', '', 'procedure Todo;', '', 'implementation', '', 'procedure Aviso;', 'var',
          '  SinUsar: Integer;', 'begin', 'end;', '', 'procedure Todo;', 'begin', '  Aviso;']
    ls += ['  NoExiste%d;' % i for i in range(malas)]
    return '\r\n'.join(ls + ['end;', '', 'end.', ''])


def lee(p):
    with open(p, 'rb') as f:
        return f.read()


try:
    for _fw, r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(r), r[:200])
    r = s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': os.path.join(JAIL, 'app')})
    P = os.path.join(JAIL, 'app')
    FORM, PAS = os.path.join(P, 'UMain.dfm'), os.path.join(P, 'UMain.pas')
    check('fixture: el proyecto', not mc.fallo(r) and os.path.isfile(FORM), r[:200])

    # ---- D: el diagnostico
    for n, malas in (('UMuchas', 120), ('UPocas', 3)):
        r = s.call('delphi_create', {'kind': 'unit', 'name': n, 'project': os.path.join(P, 'App.dproj'), 'content': unidad(n, malas)})
        check('fixture: %s' % n, not mc.fallo(r), r[:200])
    j = mc.como_json(s.call('delphi_diagnostics', {'path': os.path.join(P, 'UMuchas.pas')}, t=300)) or {}
    ds = j.get('diagnostics') or []
    total = j.get('errors', 0) + j.get('warnings', 0) + j.get('hints', 0)
    check('D1 120 errores: %d en la respuesta, la cuenta entera y su nota (ROJO sin el arreglo)' % TOPE,
          len(ds) == TOPE and j.get('errors', 0) >= 120 and total > j.get('errors') and
          mc.es(j.get('diagnosticsNote', ''), 'SN_DIAG_CORTADOS_FMT') and str(total) in j.get('diagnosticsNote', ''),
          (len(ds), j.get('errors'), j.get('warnings'), j.get('hints'), j.get('diagnosticsNote')))
    check('D2 ...y son errores todos, en el orden del fichero', all(d.get('severity') == 1 for d in ds) and
          [d.get('line') for d in ds] == sorted(d.get('line') for d in ds), [(d.get('line'), d.get('severity')) for d in ds][:8])
    j = mc.como_json(s.call('delphi_diagnostics', {'path': os.path.join(P, 'UPocas.pas')}, t=300)) or {}
    check('D3 (guarda) con pocos, todos y sin nota', len(j.get('diagnostics') or []) ==
          j.get('errors', 0) + j.get('warnings', 0) + j.get('hints', 0) >= 4 and 'diagnosticsNote' not in j, str(j)[:400])

    # ---- C: el build con out=
    LOG = os.path.join(P, 'build.log')
    for sale, args in ((False, {}), (True, {'out': LOG})):
        r = s.call('delphi_build', dict({'project': os.path.join(P, 'App.dproj'), 'target': 'Build', 'verbosity': 'verbose'}, **args), t=300)
        cola = ((mc.como_json(r) or {}).get('outputTail') or '').split('\n')
        larga = max(map(len, cola))
        if sale:
            check('C1 verbose con out=: la cola corta (25 lineas de unos 300 caracteres como mucho) y el log entero en su fichero',
                  1 < len(cola) <= 25 and larga < 340 and os.path.getsize(LOG) > 20000 and '"logfile"' in r,
                  (len(cola), larga, r[:300]))
        else:
            check('C2 (guarda) verbose sin out=: la cola larga, con sus lineas enteras', len(cola) > 25 and larga > 1000, (len(cola), larga))

    # ---- M: el parent= de uno no visual
    r = s.call('delphi_designer', {'command': 'insert', 'path': FORM, 'items': [
        {'classname': 'TPopupMenu', 'component': 'Menu1'}, {'classname': 'TPanel', 'component': 'Panel1'}]})
    check('fixture: un menu y un panel', not mc.fallo(r), r[:300])
    antes = lee(FORM), lee(PAS)
    r = s.call('delphi_designer', {'command': 'insert', 'path': FORM, 'classname': 'TMenuItem', 'component': 'Item1', 'parent': 'Menu1'})
    check('M1 un TMenuItem con parent= su menu: DSGN-210 a la primera, nada escrito (ROJO sin el arreglo)',
          mc.abre(r, 'SR_DESIGNER_NO_VISUAL_DENTRO_FMT') and (lee(FORM), lee(PAS)) == antes, r[:400])
    r = s.call('delphi_designer', {'command': 'insert', 'path': FORM, 'classname': 'TTimer', 'component': 'Reloj', 'parent': 'Panel1'})
    check('M2 un TTimer con parent= un panel: DSGN-208 con las dos salidas, nada escrito',
          mc.abre(r, 'SR_DESIGNER_NO_VISUAL_EN_EL_FORM_FMT') and 'insert it without parent=' in r and
          'inside Panel1' in r and 'delphi_edit' in r and
          (lee(FORM), lee(PAS)) == antes, r[:600])

    # ---- B: el BOM dos veces
    nacio = lee(PAS)
    with open(PAS, 'wb') as f:
        f.write(BOM + nacio)
    r = s.call('delphi_read', {'path': PAS, 'toline': 2})
    check('B1 delphi_read dice que hay otro BOM (ROJO sin el arreglo: audit=clean)', 'secondBOM=yes' in r, ascii(r[:300]))
    for c in ({'command': 'insert', 'classname': 'TButton'}, {'command': 'check-binding'}):
        r = s.call('delphi_designer', dict(c, path=FORM))
        check('B2 %s: DSGN-282, nada escrito (ROJO sin el arreglo)' % c['command'],
              mc.abre(r, 'SR_DESIGNER_UNIDAD_OTRO_BOM_FMT') and lee(FORM) == antes[0] and lee(PAS) == BOM + nacio, r[:400])
    r = s.call('delphi_designer', {'command': 'lint', 'path': FORM})
    check('B3 lint lo dice (ROJO sin el arreglo: CLEAN)', mc.es(r, 'SR_DESIGNER_UNIDAD_OTRO_BOM_FMT') and
          not mc.es(r, 'SN_DESIGNER_LINT_OK_FMT'), r[:400])
    r = s.call('delphi_edit', {'path': PAS, 'old': 'unit UMain;', 'new': 'unit UMain;'})
    check('B4 la linea 1 por ella misma lo quita: el fichero queda como nacio, byte a byte (ROJO sin el arreglo)',
          not mc.fallo(r) and lee(PAS) == nacio, (r[:300], lee(PAS)[:20]))
    for que, marcas, ancla in (('con la marca en el ancla, copiada de delphi_read', BOM, '\ufeffunit UMain;'),
                               ('con tres marcas', BOM * 2, 'unit UMain;')):
        with open(PAS, 'wb') as f:
            f.write(marcas + nacio)
        r = s.call('delphi_edit', {'path': PAS, 'old': ancla, 'new': 'unit UMain;'})
        check('B5 %s: igual (revisor de la 1.38; ROJO en 7c8eadcc)' % que, not mc.fallo(r) and lee(PAS) == nacio,
              (r[:300], lee(PAS)[:20]))
    # la marca en una linea que no es la primera no hace repetida un ancla que solo esta una vez tal cual
    with open(PAS, 'wb') as f:
        f.write(nacio.replace(b'implementation\r\n', b'implementation\r\n\xef\xbb\xbfconst UnaA = 1;\r\nconst UnaA = 1;\r\n', 1))
    r = s.call('delphi_edit', {'path': PAS, 'old': 'const UnaA = 1;', 'new': 'const UnaB = 1;'})
    check('B6 la marca en medio del fichero: el ancla es la linea que es ella tal cual (ROJO en 7c8eadcc: EDIT-077)',
          not mc.fallo(r) and b'\xef\xbb\xbfconst UnaA = 1;\r\nconst UnaB = 1;' in lee(PAS), r[:300])
    with open(PAS, 'wb') as f:
        f.write(nacio)

    # ---- S: la unidad suelta y el .dpr sin .dproj
    d = os.path.join(JAIL, 'suelto')
    os.makedirs(d)
    with open(os.path.join(d, 'Pruebas.dpr'), 'w', newline='\r\n') as f:
        f.write('program Pruebas;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils;\n\nbegin\nend.\n')
    r = s.call('delphi_create', {'kind': 'unit', 'name': 'USuelta', 'dir': d})
    r2 = s.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(d, 'Pruebas.dpr'), 'path': os.path.join(d, 'USuelta.pas')})
    check('S1 la unidad suelta dice que add-unit vale con un .dpr sin .dproj, y vale',
          mc.abre(r, 'SN_CREATE_UNIT_SUELTA_FMT') and '.dpr that has none' in r and not mc.fallo(r2) and
          b"USuelta in 'USuelta.pas'" in lee(os.path.join(d, 'Pruebas.dpr')), (r[:400], r2[:300]))
finally:
    s.cierra()
    mc.borra(BASE)
mc.fin('informes 1.38')
