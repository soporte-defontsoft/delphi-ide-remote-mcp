"""1.37.0: una unidad que compilan varios proyectos, preguntada por David el 22-dic-2026 ("miramos solo si estan
dentro de los .dpr o mas cosas?"). references y rename_symbol solo buscaban a los que la alcanzan por su ruta de
busqueda: de dos que la LISTAN (lo que escribe el IDE al anadirla) se veia uno, y el rename rompia al otro diciendo
applicable. Rojo contra la 1.36.2.

  R1 references desde la unidad: los tres proyectos (dos la listan, uno la alcanza por search path)
  R2 ...y desde un uso, los mismos
  R3 ...y el uso que un proyecto tiene en una carpeta suya de fuera de la del .dproj (guarda: la 1.36.2 lo ve si es el\n     proyecto que elige)
  R4 rename_symbol con todos en UN project group (desde la 1.38, el alcance de un rename; hasta la 1.37, allroots=true):
     los que la compilan siguen compilando
  S1 rename_symbol, sin mas: SOLO nuestro proyecto (David, 22-dic-2026: "nos centramos en nuestro proyecto"): el del
     fichero desde el que se pide cambia y compila, los demas ni un byte, y se dice (project, RENAME-035)
  S2 ...y uno AJENO metido en nuestra carpeta, con el nombre en una cadena de codigo, no lo niega: se nombra (otherFiles)
  S3 el Name de un form, solo en el nuestro: otro que lista el mismo form no se toca, y uno con OTRO form del mismo
     nombre tampoco (va por la ruta)
  S4 rename de la clase de ese form pedido desde el otro proyecto: RENAME-036, sin tocar nada
  S5 (revisor del 22-dic, rojo contra la segunda candidata) lo NUESTRO entra entero: el uso de un .inc de una unidad que
     listamos, que no es de ningun proyecto; y una unidad sin listar de nuestra carpeta, con dos .dproj en ella. O cambia y
     compila, o el rename se niega: nunca aplicado y el proyecto roto
  S6 aplicado, el aviso manda buscar por el nombre VIEJO (RENAME-037): references ya no los ve por el nuevo
  S7 guarda: el .dproj con su fuente principal en otra carpeta; dcc abre lo que lista desde la del .dproj. Desde la 1.38
     entra entero y lo comprueba el compilador. Se negaba (RENAME-040), y con el fichero suelto renombrandose quedo
     aplicado en su carpeta y el proyecto roto: el juez de FindDproj leia los in desde la carpeta del .dpr (25-dic-2026)
  S8 un uso en OTRA carpeta del search path, que nadie lista: cambia (se quedaba con el nombre viejo, tambien en la 1.36.2);
     un homonimo de al lado que no nombra la unidad no estorba
  S9 un nombre usado en mas de 40 ficheros se renombra (se negaba por "sin confirmar"); references dice los que no pregunto
  S10 un metodo que se llama como el texto de un boton se renombra; uno que un evento nombra, no
  S11 los forms en otra carpeta que el .dproj: uno heredado que ata el metodo (OnClick = X) sin escribirlo en su unidad cuenta
  S12 un miembro usado por una variable de otra unidad, en una del search path que no nombra la del simbolo, cambia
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


def entero_o_nada(que, j, r, f, viejo, nuevo, uso):
    """Un rename: aplicado, con el uso dentro; o una negativa con su motivo y la unidad y el uso como estaban."""
    en_f, en_uso = mc.lee(f), mc.lee(uso)
    if j.get('applied') is True:
        ok = nuevo in en_f and nuevo + '(' in en_uso and viejo + '(' not in en_uso
    else:
        ok = nuevo not in en_f + en_uso and viejo in en_f and viejo + '(' in en_uso and bool(mc.ids(r)) and \
            mc.resultado(r) not in ('INTERNAL', 'NO_ANSWER')
    print('NOTA %s: applied=%s %s' % (que[:2], j.get('applied'), mc.ids(r)[:4]))
    check(que, ok, r[-700:])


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
          'PListaB.dproj' in j.get('project', '') and mc.es(j.get('otherProjectsNote', ''), 'SN_RENAME_SOLO_APLICADO'), r[-600:])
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
          j.get('applicable') is True and 'UDentro.pas' in str(j.get('otherFiles')) and j.get('otherFilesCount') == 1,
          (j.get('blockers'), j.get('otherFiles')))
    mc.borra(dentro)  # en el mismo project group si contaria, y su cadena lo niega (RENAME-020)

    # los cinco, en UN project group: es el alcance de un rename (y solo para este caso: los de despues miden el de
    # un proyecto suelto)
    todos = os.path.join(J, 'Todos.groupproj')
    rg = mc.agrupa(s.call, todos, list(P.values()))
    check('(preparacion) los cinco proyectos, en un project group', not mc.fallo(rg), rg[:300])
    r = s.call('delphi_rename_symbol', {'path': U, 'line': 4, 'character': 9, 'newname': 'Total', 'mode': 'apply'}, t=900)
    despues = compilan()
    check('R4 rename apply con los cinco en un grupo: aplicado, y los cinco siguen compilando (ROJO: PListaB, E2003)',
          (mc.como_json(r) or {}).get('applied') is True and all(despues.values()), (despues, r[-900:]))
    os.remove(todos)
    check('R5 control: la otra UComun y su uso, sin tocar',
          'Suma' in mc.lee(otra) and 'Suma(1, 2)' in mc.lee(USO['PAjena']) and 'Total(1, 2)' in mc.lee(USO['PRuta']), r[:400])

    # S5: el .inc, y los dos proyectos en una carpeta
    def renombra_lo_nuestro(que, proy, f, linea, col, nuevo):
        antes_c = (mc.como_json(s.call('delphi_build', {'project': proy, 'platform': 'Win64'}, t=600)) or {}).get('success')
        r = s.call('delphi_rename_symbol', {'path': f, 'line': linea, 'character': col, 'newname': nuevo, 'mode': 'apply'}, t=900)
        j = mc.como_json(r) or {}
        ya = (mc.como_json(s.call('delphi_build', {'project': proy, 'platform': 'Win64'}, t=600)) or {}).get('success')
        check('S5 %s: nunca aplicado y roto' % que, antes_c is True and ya is True, (antes_c, j.get('applied'), ya, r[-700:]))
        return j, r

    d = os.path.join(J, 'ConInc')
    s.call('delphi_create', {'kind': 'project-console', 'name': 'ConInc', 'dir': d}, t=180)
    os.makedirs(os.path.join(J, 'ComunInc'))
    f = os.path.join(J, 'ComunInc', 'UInc.pas')
    mc.escribe_bytes(f, b'unit UInc;\r\ninterface\r\nfunction Resta(A, B: Integer): Integer;\r\nfunction Usa: Integer;\r\nimplementation\r\n'
                     b'function Resta(A, B: Integer): Integer;\r\nbegin\r\n  Result := A - B;\r\nend;\r\n{$I UInc.inc}\r\nend.\r\n')
    mc.escribe_bytes(os.path.join(J, 'ComunInc', 'UInc.inc'),
                     b'function Usa: Integer;\r\nbegin\r\n  Result := Resta(3, 1);\r\nend;\r\n')
    cfg(command='add-unit', project=os.path.join(d, 'ConInc.dproj'), path=f)
    j, r = renombra_lo_nuestro('el .inc de una unidad que listamos', os.path.join(d, 'ConInc.dproj'), f, 2, 10, 'Menos')
    entero_o_nada('S5 ...o entra entero, con el uso del .inc, o no se escribe nada', j, r, f, 'Resta', 'Menos',
                  os.path.join(J, 'ComunInc', 'UInc.inc'))

    d = os.path.join(J, 'Pareja')
    for n in ('ParUno', 'ParZeta'):
        s.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': d}, t=180)
    f = os.path.join(d, 'UCalc.pas')
    mc.escribe_bytes(f, COMUN.replace('UComun', 'UCalc').encode())
    cfg(command='add-unit', project=os.path.join(d, 'ParZeta.dproj'), path=f)
    mc.escribe_bytes(os.path.join(d, 'USuelta.pas'),
                     b'unit USuelta;\r\ninterface\r\nfunction G: Integer;\r\nimplementation\r\nuses UCalc;\r\nfunction G: Integer;\r\nbegin\r\n'
                     b'  Result := Suma(1, 2);\r\nend;\r\nend.\r\n')
    vecino = os.path.join(d, 'ParUno.dpr')  # el otro programa de la carpeta la usa tambien: no es nuestro
    mc.escribe_bytes(vecino, b'program ParUno;\r\n{$APPTYPE CONSOLE}\r\nuses UCalc;\r\nbegin\r\n  Writeln(Suma(1, 2));\r\nend.\r\n')
    x = os.path.join(d, 'ParZeta.dpr')
    t = mc.lee(x)
    mc.escribe_bytes(x, t.replace("UCalc in 'UCalc.pas'", "UCalc in 'UCalc.pas', USuelta", 1).encode())
    j, r = renombra_lo_nuestro('una unidad sin listar de nuestra carpeta, con dos .dproj', os.path.join(d, 'ParZeta.dproj'), f, 4, 10, 'Mas')
    check('S5 ...y entra en el rename; el .dpr del otro programa de la carpeta, no',
          j.get('applied') is True and 'Mas(1, 2)' in mc.lee(os.path.join(d, 'USuelta.pas')) and 'Suma(1, 2)' in mc.lee(vecino), r[-700:])
    check('S6 aplicado: el aviso dice que fuera de su proyecto y su grupo no se busco (RENAME-037), no manda a references (RENAME-035)',
          mc.es(r, 'SN_RENAME_SOLO_APLICADO') and not mc.es(r, 'SN_RENAME_SOLO_SU_PROYECTO'), r[-700:])

    # S7: la fuente principal en otra carpeta que el .dproj; dcc abre lo que lista desde la del .dproj
    def escribe(ruta, texto):
        os.makedirs(os.path.dirname(ruta), exist_ok=True)
        mc.escribe_bytes(ruta, texto.replace('\n', '\r\n').encode())
        return ruta

    def unidad(ruta, usa, cuerpo, funcion='G'):
        n = os.path.splitext(os.path.basename(ruta))[0]
        return escribe(ruta, 'unit %s;\ninterface\nfunction %s: Integer;\nimplementation\n%sfunction %s: Integer;\nbegin\n'
                       '  Result := %s;\nend;\nend.\n' % (n, funcion, usa and 'uses %s;\n' % usa, funcion, cuerpo))

    def consola(n, principal, cuerpo_dpr):
        d = os.path.join(J, n)
        s.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': d}, t=180)
        proy = os.path.join(d, n + '.dproj')
        if principal != n + '.dpr':
            os.remove(os.path.join(d, n + '.dpr'))
            mc.escribe_bytes(proy, mc.lee(proy).replace('<MainSource>%s.dpr' % n, '<MainSource>' + principal).encode())
        return proy, escribe(os.path.join(d, principal), 'program %s;\n{$APPTYPE CONSOLE}\n%s' % (n, cuerpo_dpr))

    f = escribe(os.path.join(J, 'LejosUno', 'UCal.pas'), COMUN.replace('UComun', 'UCal').replace('\r\n', '\n'))
    unidad(os.path.join(J, 'LejosDos', 'UUso.pas'), 'UCal', 'Suma(1, 2)')
    proy, _ = consola('Lejos', 'src\\Lejos.dpr', "uses UCal in '..\\LejosUno\\UCal.pas', UUso in '..\\LejosDos\\UUso.pas';\n"
                      'begin\n  Writeln(G);\nend.\n')
    j, r = renombra_lo_nuestro('la fuente principal en otra carpeta que el .dproj (S7)', proy, f, 4, 10, 'Mas')
    entero_o_nada('S7 ...aplicado con el uso de la otra carpeta, o no se escribe nada', j, r, f, 'Suma', 'Mas',
                  os.path.join(J, 'LejosDos', 'UUso.pas'))
    check('S7 ...y se aplica: su proyecto es su .dproj, y lo comprobo el compilador (ROJO: suelta, aplicada en su carpeta)',
          j.get('applied') is True and j.get('project', '').endswith('Lejos.dproj') and j.get('compilerChecked') is True
          and mc.es(j.get('compilerNote', ''), 'SN_RENAME_COMPILADO_FMT'), r[-700:])

    # S8: un uso en OTRA carpeta del search path, que nadie lista; al lado, un homonimo que no nombra la unidad
    f = escribe(os.path.join(J, 'BuscaUno', 'UBase.pas'), COMUN.replace('UComun', 'UBase').replace('\r\n', '\n'))
    uso = unidad(os.path.join(J, 'BuscaDos', 'UExtra.pas'), 'UBase', 'Suma(1, 2)')
    otro = unidad(os.path.join(J, 'BuscaDos', 'UHomonima.pas'), '', '1', 'Suma')
    proy, dpr = consola('Busca', 'Busca.dpr', 'uses UBase, UExtra;\nbegin\n  Writeln(Suma(3, 4) + G);\nend.\n')
    cfg(command='add-searchpath', project=proy, path='..\\BuscaUno')
    cfg(command='add-searchpath', project=proy, path='..\\BuscaDos')
    r = refs(dpr, 4, 11)
    check('S8 references: el uso en otra carpeta del search path', 'UExtra.pas' in str((mc.como_json(r) or {}).get('confirmed')), r[:600])
    j, r = renombra_lo_nuestro('un uso en otra carpeta del search path (S8)', proy, dpr, 4, 11, 'Mas')
    check('S8 ...cambia, y el homonimo de al lado, que no nombra la unidad, ni lo niega ni cambia',
          j.get('applied') is True and 'Mas(1, 2)' in mc.lee(uso) and 'Suma' in mc.lee(otro), r[-900:])

    # S9: un nombre usado en mas de 40 ficheros
    f = escribe(os.path.join(J, 'Muchas', 'UMuchos.pas'), COMUN.replace('UComun', 'UMuchos').replace('\r\n', '\n'))
    usos = [unidad(os.path.join(J, 'Muchas', 'UM%d.pas' % k), 'UMuchos', 'Suma(1, 2)', 'G%d' % k) for k in range(43)]
    proy, _ = consola('Muchas', 'Muchas.dpr', 'uses\n  %s;\nbegin\n  Writeln(G0);\nend.\n' % ',\n  '.join(
        "%s in '%s.pas'" % (n, n) for n in ['UMuchos'] + ['UM%d' % k for k in range(43)]))
    j = mc.como_json(refs(f, 4, 10)) or {}
    check('S9 references de 44 ficheros: los que no se preguntaron por el tope de 40, dichos (LSP-059)',
          len(j.get('unverified') or []) > 0 and mc.es(j.get('unverifiedNote', ''), 'SN_REFS_SIN_ABRIR_FMT'), str(j)[-500:])
    j, r = renombra_lo_nuestro('un nombre usado en 44 ficheros (S9)', proy, f, 4, 10, 'Mas')
    check('S9 ...y cambian todos (ROJO: RENAME-018, sin confirmar)',
          j.get('applied') is True and all('Mas(1, 2)' in mc.lee(x) for x in usos), r[-700:])

    # S10: un metodo que se llama como el texto de un boton, y uno que un evento SI nombra
    d = os.path.join(J, 'Textos')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Textos', 'dir': d}, t=180)
    s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UFicha', 'formname': 'Ficha', 'dir': d, 'project': os.path.join(d, 'Textos.dpr')}, t=180)
    s.call('delphi_designer', {'command': 'insert', 'path': os.path.join(d, 'UFicha.dfm'), 'classname': 'TButton', 'component': 'Button1'}, t=300)
    s.call('delphi_designer', {'command': 'set', 'path': os.path.join(d, 'UFicha.dfm'), 'component': 'Button1', 'prop': 'Caption', 'value': "'Guardar'"}, t=300)
    f = os.path.join(d, 'UFicha.pas')
    s.call('delphi_edit', {'path': f, 'insert': 'metodo', 'inclass': 'TFicha', 'visibility': 'public', 'code': 'procedure Guardar;\r\nbegin\r\nend;'})
    linea = next(k for k, l in enumerate(mc.lee(f).splitlines()) if 'procedure Guardar;' in l)
    j, r = renombra_lo_nuestro('un metodo que se llama como el texto de un boton (S10)', os.path.join(d, 'Textos.dproj'), f, linea,
                               mc.lee(f).splitlines()[linea].index('Guardar') + 1, 'Salvar')
    check('S10 ...se renombra, el Caption se queda y se dice (designerKept, RENAME-038; ROJO: RENAME-019)',
          j.get('applied') is True and "Caption = 'Guardar'" in mc.lee(os.path.join(d, 'UFicha.dfm')) and
          'TFicha.Salvar' in mc.lee(f) and len(j.get('designerKept') or []) == 1 and mc.es(r, 'SN_RENAME_EN_CADENA_DE_FORM_FMT'), r[-900:])
    x = os.path.join(d, 'UFicha.dfm')
    s.call('delphi_edit', {'path': f, 'old': '  procedure Salvar;', 'new': '  procedure Salvar(Sender: TObject);'})
    mc.escribe_bytes(x, mc.lee(x).replace("Caption = 'Guardar'", "Caption = 'Guardar'\r\n    OnClick = Salvar", 1).encode())
    j = mc.como_json(s.call('delphi_rename_symbol', {'path': f, 'line': linea, 'character': mc.lee(f).splitlines()[linea].find('Salvar') + 1,
                                                     'newname': 'Grabar'}, t=600)) or {}
    check('S10 guarda: el que nombra un evento del form sigue negado (RENAME-019)',
          j.get('applicable') is False and mc.es(str(j.get('blockers')), 'SR_RENAME_DESIGNER_FMT'), str(j)[-600:])

    # S11: el .dproj en una carpeta y los forms en otra; el heredado ata un metodo de su base sin escribirlo en su unidad
    VCL = 'unit %s;\ninterface\nuses System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls%s;\ntype\n  %s\n%s  end;\nvar\n  %s;\nimplementation\n{$R *.dfm}\n%send.\n'
    fb = escribe(os.path.join(J, 'FormsFuera', 'UPadre.pas'), VCL % (
        'UPadre', '', 'TPadre = class(TForm)', '    procedure CerrarClick(Sender: TObject);\n', 'Padre: TPadre',
        'procedure TPadre.CerrarClick(Sender: TObject);\nbegin\n  Close;\nend;\n'))
    escribe(os.path.join(J, 'FormsFuera', 'UPadre.dfm'), 'object Padre: TPadre\n  Left = 0\nend\n')
    fh = escribe(os.path.join(J, 'FormsFuera', 'UHijo.pas'), VCL % ('UHijo', ', UPadre', 'THijo = class(TPadre)', '    Button1: TButton;\n', 'Hijo: THijo', ''))
    dh = escribe(os.path.join(J, 'FormsFuera', 'UHijo.dfm'), 'inherited Hijo: THijo\n  object Button1: TButton\n    Left = 8\n    OnClick = CerrarClick\n  end\nend\n')
    d = os.path.join(J, 'AppAparte')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'AppAparte', 'dir': d}, t=180)
    for x in (fb, fh):
        cfg(command='add-unit', project=os.path.join(d, 'AppAparte.dproj'), path=x)
    j, r = renombra_lo_nuestro('un form heredado de otra carpeta que ata el metodo (S11)', os.path.join(d, 'AppAparte.dproj'), fb, 5, 15, 'SalirClick')
    check('S11 ...nunca aplicado y el form con el nombre viejo, que no cargaria (ROJO: applied)',
          ('SalirClick' in mc.lee(dh)) if j.get('applied') else mc.es(str(j.get('blockers')), 'SR_RENAME_DESIGNER_FMT'), r[-700:])

    # S12: un miembro usado por una variable de otra unidad, en una que no nombra la del simbolo
    escribe(os.path.join(J, 'BuscaA', 'UTipos.pas'), 'unit UTipos;\ninterface\ntype\n  TCliente = class\n    Nombre: string;\n  end;\nimplementation\nend.\n')
    escribe(os.path.join(J, 'BuscaA', 'UDatos.pas'), 'unit UDatos;\ninterface\nuses UTipos;\nvar\n  Cliente: TCliente;\nimplementation\nend.\n')
    uso = escribe(os.path.join(J, 'BuscaB', 'UInforme.pas'), 'unit UInforme;\ninterface\nfunction Pinta: string;\nimplementation\nuses UDatos;\n'
                  'function Pinta: string;\nbegin\n  Result := Cliente.Nombre;\nend;\nend.\n')
    proy, dpr = consola('Miembro', 'Miembro.dpr', 'uses UTipos, UInforme;\nvar\n  C: TCliente;\nbegin\n  C := TCliente.Create;\n  Writeln(C.Nombre + Pinta);\nend.\n')
    cfg(command='add-searchpath', project=proy, path='..\\BuscaA')
    cfg(command='add-searchpath', project=proy, path='..\\BuscaB')
    j, r = renombra_lo_nuestro('un miembro usado por una variable de otra unidad (S12)', proy, dpr, 7, 13, 'Titulo')
    check('S12 ...cambia tambien alli (ROJO: se quedaba con el nombre viejo)', j.get('applied') is True and 'Cliente.Titulo' in mc.lee(uso), r[-700:])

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
          mc.es(r, 'SN_RENAME_SOLO_APLICADO'), (cambiados(foto), r[-700:]))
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
        # un simbolo de la RTL, preguntado desde el otro disco: se mira en el del que pregunta, no en el de Delphi
        f = os.path.join(d, 'ULejos.pas')
        mc.escribe_bytes(f, b'unit ULejos;\r\ninterface\r\nuses System.SysUtils;\r\nprocedure Q;\r\nimplementation\r\nprocedure Q;\r\nvar\r\n'
                         b'  O: TObject;\r\nbegin\r\n  FreeAndNil(O);\r\nend;\r\nend.\r\n')
        cfg(command='add-unit', project=os.path.join(d, 'PLejos.dproj'), path=f)
        r = s.call('delphi_references', {'path': f, 'line': 9, 'character': 4}, t=600)
        j = mc.como_json(r) or {}
        check('R6 ...references de FreeAndNil: la raiz saltada es la otra, no la nuestra',
              j.get('identifier') == 'FreeAndNil' and 'mcp-otra-unidad' not in str(j.get('skippedRoots')), (j.get('skippedRoots'), r[:300]))
    finally:
        s.cierra()
        mc.borra(OTRO, fuera='la raiz que esta bateria crea en el otro disco')

mc.borra(BASE)
mc.fin('1.37.0: una unidad que compilan varios proyectos')
