"""1.38: los renombrados de la auditoria externa de la 1.37 (GPT Astra 6.3; M01 a M04), medidos el 23-dic-2026.

Lo que mide es el PROGRAMA: lo que imprime antes y despues del rename. Compilar no basta: dos de los tres compilaban igual
y hacian otra cosa.

  M01 el nombre nuevo ya es una funcion de otra unidad, y quien la llama esta en una carpeta del search path donde nadie
      escribe el viejo: RENAME-023 (ROJO contra la 1.37.0, y contra la 1.36.2: applicable, e imprimia 19 19 por 19 7)
  M01q guardas: con la llamada calificada, o con un nombre libre, el rename se aplica y el programa imprime lo mismo
  M02 con los dos en un project group: el uso que otro proyecto tiene en una carpeta de SU search path, que nadie lista, cambia y ese
      proyecto compila (ROJO: applicable, con su carpeta en scope, y no compilaba); references lo lista con su proyecto
  M02m ...y uno que solo puede resolver el motor de ese proyecto: un miembro, por una variable de una unidad suya
  M03 en una linea con el campo y otra cosa que se llama igual (Cliente.Saldo + Saldo, Cliente.Saldo := Saldo) cambia solo
      el campo (ROJO: las dos; no compilaba o, con otro Credito a la vista, compilaba e imprimia otro valor)
  Desde la 1.38 un rename alcanza a su proyecto y a los de su project group, y a nada mas (hasta la 1.37, allroots=true): cada
  par de proyectos de aqui va en un grupo (mc.agrupa).
  Con otro proyecto en el alcance, lo que quedaba a medias (revisor de la 1.38, 23-dic-2026; rojos contra el commit del M01-M03):
  F1 el override de otro proyecto a traves de una clase que solo compila el (que no escribe el metodo) cambia, y compila
     (ROJO: applied, "es otro simbolo" y E2137)
  F2 el form de otro proyecto que nombra un modulo de datos compartido solo en su .dfm (DataSource = DM.DS1) cambia con el, y
     references lo lista (ROJO: se quedaba en DM.DS1, compilaba, y la rejilla salia vacia)
  F3 M01 con la unidad LISTADA por el otro proyecto (ROJO: 19 7 -> 19 19)
  F4 un uso que el motor del otro proyecto no sabe decir va con su motivo (LSP-061; ROJO: sin el)
  M04 el encabezado de un rename que no se pudo aplicar no dice como quedaron los ficheros: lo dice la causa

Usage:  python tests/python/test_auditoria_rename_138.py [path-to-DelphiLspMcp.exe]
"""
import os
import re
import subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('auditoria_rename_138'))
J = os.path.join(BASE, 'jail')
os.makedirs(J)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True), mc.entorno({'DELPHI_MCP_ROOTS': J}), nombre='auditoria-138', t=600)


def escribe(ruta, texto):
    f = os.path.join(J, *ruta.split('/'))
    os.makedirs(os.path.dirname(f), exist_ok=True)
    mc.escribe_bytes(f, texto.replace('\n', '\r\n').encode())
    return f


def unidad(ruta, declara, cuerpo, usa=''):
    return escribe(ruta, 'unit %s;\ninterface\n%s\nimplementation\n%s%s\nend.\n' % (
        os.path.splitext(os.path.basename(ruta))[0], declara, usa and 'uses %s;\n' % usa, cuerpo))


def funcion(ruta, nombre, expresion, usa=''):
    cab = 'function %s: Integer;' % nombre
    return unidad(ruta, cab, '%s\nbegin\n  Result := %s;\nend;' % (cab, expresion), usa)


def consola(n, usa, cuerpo, carpetas):
    d = os.path.join(J, n)
    s.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': d}, t=180)
    f = escribe('%s/%s.dpr' % (n, n), 'program %s;\n{$APPTYPE CONSOLE}\nuses %s;\nbegin\n%s\nend.\n' % (n, usa, cuerpo))
    for c in carpetas:
        s.call('delphi_config', {'command': 'add-searchpath', 'project': os.path.join(d, n + '.dproj'), 'path': '..\\' + c}, t=120)
    return f


def imprime(n):
    """Lo que imprime el programa recien compilado; si no compila, el primer error."""
    r = s.call('delphi_build', {'project': os.path.join(J, n, n + '.dproj'), 'platform': 'Win64'}, t=600)
    j = mc.como_json(r) or {}
    if j.get('success') is not True:
        return 'NO COMPILA %s' % (j.get('firstError') or r)[:300]
    exe = [os.path.join(a, f) for a, _, fs in os.walk(os.path.join(J, n)) for f in fs if f.lower() == n.lower() + '.exe']
    return subprocess.run(exe[:1], capture_output=True, text=True, timeout=30, stdin=subprocess.DEVNULL).stdout.strip()


def donde(f, aguja, nombre):
    lineas = mc.lee(f).splitlines()
    k = next(i for i, l in enumerate(lineas) if aguja in l)
    return {'path': f, 'line': k, 'character': lineas[k].index(nombre, lineas[k].index(aguja)) + 1}


def fuentes():
    return {os.path.join(a, f): mc.lee(os.path.join(a, f)) for a, ds, fs in os.walk(J) if '__delphi' not in a
            for f in fs if f.endswith(('.pas', '.dpr'))}


def como_estaban(foto):
    """Cada caso parte de los mismos fuentes: uno rojo (un rename que no debia aplicarse) no se lleva por delante a los demas."""
    for f, t in foto.items():
        if mc.lee(f) != t:
            mc.escribe_bytes(f, t.encode())


def agrupa(*nombres):
    """Esos proyectos, en UN project group: desde la 1.38, el alcance de un rename."""
    r = mc.agrupa(s.call, os.path.join(J, 'G' + nombres[0] + '.groupproj'), [os.path.join(J, n, n + '.dproj') for n in nombres])
    check('fixture: %s, en un project group' % ' y '.join(nombres), not mc.fallo(r), r[:300])


def renombra(donde_, nuevo, **k):
    r = s.call('delphi_rename_symbol', dict(donde_, newname=nuevo, mode='apply', **k), t=900)
    return mc.como_json(r) or {}, r


try:
    # ---- M01
    funcion('CajaUno/UBase.pas', 'ImporteViejo', '19')
    funcion('CajaUno/UTarifas.pas', 'ImporteNeto', '7')
    informe = funcion('CajaDos/UInforme.pas', 'Publica', 'ImporteNeto', 'UTarifas, UBase')
    caja = consola('Caja', 'UBase, UInforme', '  Writeln(ImporteViejo, #32, Publica);', ['CajaUno', 'CajaDos'])
    antes = imprime('Caja')
    check('fixture: Caja compila e imprime 19 7', antes == '19 7', antes)
    foto = fuentes()
    j, r = renombra(donde(caja, 'ImporteViejo', 'ImporteViejo'), 'ImporteNeto')
    check('M01 el nombre nuevo ya lo llama una unidad del search path que no escribe el viejo: RENAME-023, y dice donde (ROJO)',
          j.get('applied') is False and mc.es(str(j.get('blockers')), 'SR_RENAME_CAMBIA_DESTINO_FMT')
          and 'UInforme.pas' in str(j.get('retargeted')), r[:900])
    ahora = imprime('Caja')
    check('M01 ...y nada cambia (ROJO: 19 19)', fuentes() == foto and ahora == antes, ahora)
    como_estaban(foto)
    j, r = renombra(donde(caja, 'ImporteViejo', 'ImporteViejo'), 'ImporteLibre')
    check('M01q guarda: con un nombre libre se aplica y el programa imprime lo mismo',
          j.get('applied') is True and 'ImporteLibre' in mc.lee(caja) and imprime('Caja') == antes, (imprime('Caja'), r[:600]))
    mc.escribe_bytes(informe, mc.lee(informe).replace(':= ImporteNeto', ':= UTarifas.ImporteNeto').encode())
    j, r = renombra(donde(caja, 'ImporteLibre', 'ImporteLibre'), 'ImporteNeto')
    check('M01q ...y con la llamada calificada, tambien al nombre de antes',
          j.get('applied') is True and imprime('Caja') == antes, (imprime('Caja'), r[:600]))

    # ---- M02: Dos solo busca en Comun, como Uno, y ademas en Externo
    unidad('Comun/UComun.pas', 'type\n  TCuenta = class\n    Total: Integer;\n  end;\nfunction SumaComun: Integer;',
           'function SumaComun: Integer;\nbegin\n  Result := 5;\nend;')
    usa_dos = funcion('Externo/UUsaDos.pas', 'Devuelve', 'SumaComun', 'UComun')
    unidad('Externo/UPuente.pas', 'uses UComun;\nvar\n  Cuenta: TCuenta;', '')
    miembro = funcion('Externo/UMiembro.pas', 'Cuanto', 'Cuenta.Total', 'UPuente')
    uno = consola('Uno', 'UComun', '  Writeln(SumaComun, TCuenta.Create.Total);', ['Comun'])
    consola('Dos', 'UComun, UPuente, UUsaDos, UMiembro',
            '  Cuenta := TCuenta.Create;\n  Cuenta.Total := 8;\n  Writeln(Devuelve, Cuanto);', ['Comun', 'Externo'])
    antes = imprime('Uno'), imprime('Dos')
    check('fixture: Uno y Dos compilan', antes == ('50', '58'), antes)
    foto = fuentes()
    r = s.call('delphi_references', donde(uno, 'SumaComun', 'SumaComun'), t=600)
    suyos = [f for g in (mc.como_json(r) or {}).get('confirmed') or [] for f in g['files'] if f['name'] == 'UUsaDos.pas']
    check('M02 references lista el uso de la carpeta que solo busca el otro proyecto, y dice de quien es (ROJO)',
          len(suyos) == 1 and 'Dos.dproj' in str(suyos), r[:1200])
    agrupa('Uno', 'Dos')
    j, r = renombra(donde(uno, 'SumaComun', 'SumaComun'), 'TotalComun')
    ahora = imprime('Uno'), imprime('Dos')
    check('M02 con los dos en un grupo: cambia tambien alli, y los dos programas imprimen lo mismo (ROJO: Dos no compilaba)',
          j.get('applied') is True and 'TotalComun' in mc.lee(usa_dos) and ahora == antes, (ahora, r[:900]))
    como_estaban(foto)
    j, r = renombra(donde(uno, 'Create.Total', 'Total'), 'Importe')
    ahora = imprime('Uno'), imprime('Dos')
    check('M02m ...y un miembro que solo resuelve el motor del otro proyecto (ROJO)',
          j.get('applied') is True and 'Cuenta.Importe' in mc.lee(miembro) and ahora == antes, (ahora, r[:900]))

    # ---- M03: UInforme no nombra la unidad del campo, y ve otro Credito (el de UTasas)
    unidad('Tipos/UTipos.pas', 'type\n  TCliente = class\n    Saldo: Integer;\n  end;', '')
    unidad('Tipos/UDatos.pas', 'uses UTipos;\nvar\n  Cliente: TCliente;', '')
    unidad('Reportes/UTasas.pas', 'const\n  Credito = 100;', '')
    rep = unidad('Reportes/UReporte.pas', 'procedure Pon(Saldo: Integer);\nfunction Mide: Integer;',
                 'procedure Pon(Saldo: Integer);\nbegin\n  Cliente.Saldo := Saldo;\nend;\n'
                 'function Mide: Integer;\nconst Saldo = 7;\nbegin\n  Result := Saldo + Cliente.Saldo * 2 + Saldo;\n'
                 '  if Cliente.Saldo < 10 then\n    Inc(Result, Cliente.Saldo + Cliente.Saldo);\nend;', 'UDatos, UTasas')
    dpr = consola('Clientes', 'UTipos, UDatos, UReporte',
                  '  Cliente := TCliente.Create;\n  Cliente.Saldo := 1;\n  Write(Mide, #32);\n  Pon(3);\n  Writeln(Mide);',
                  ['Tipos', 'Reportes'])
    antes = imprime('Clientes')
    check('fixture: Clientes compila e imprime 18 26', antes == '18 26', antes)
    j, r = renombra(donde(dpr, 'Cliente.Saldo := 1', 'Saldo'), 'Credito')
    texto = mc.lee(rep)
    check('M03 en una linea con el campo y otro que se llama igual, cambia solo el campo (ROJO: los dos)',
          j.get('applied') is True and 'Cliente.Credito := Saldo;' in texto and
          'Result := Saldo + Cliente.Credito * 2 + Saldo;' in texto and
          'Inc(Result, Cliente.Credito + Cliente.Credito);' in texto and 'if Cliente.Credito < 10' in texto and
          'procedure Pon(Saldo: Integer);' in texto and 'const Saldo = 7;' in texto, (texto, r[:900]))
    ahora = imprime('Clientes')
    check('M03 ...y el programa imprime lo mismo (ROJO)', ahora == antes, ahora)
    sitios = [(f['name'], h['text'].strip(), h.get('resolvedLine')) for g in j.get('keptPlaces') or [] for f in g['files'] for h in f['hits']]
    lineas = mc.lee(rep).splitlines()  # ya renombrado
    pon = [i + 1 for i, x in enumerate(lineas) if x.startswith('procedure Pon(')]
    quedan = sum(len(re.findall(r'\bSaldo\b', x)) for x in lineas)
    check('M03 ...y el parametro de la cabecera va por su sitio (RENAME-039), declarado en ella misma, y no su fichero en '
          'otherFiles, "left alone", que si se escribe (ROJO: en changes y en otherFiles a la vez; y hasta la r5, sin decir que es)',
          [(x[0], x[1], x[2] in pon) for x in sitios if x[1].startswith('procedure Pon(')] == [('UReporte.pas', 'procedure Pon(Saldo: Integer);', True)] * 2
          and not j.get('otherFiles')
          and mc.es(str(j.get('warnings')), 'SN_RENAME_SITIOS_QUE_QUEDAN_FMT'), (sitios, j.get('otherFiles'), r[:700]))
    check('M03 ...y el Saldo de la derecha, que ES el parametro, sale con la linea que lo declara (ROJO en la r3: no salia, Hermes)',
          [x[2] in pon for x in sitios if x[1].endswith(':= Saldo;') and x[1].startswith('Cliente.')] == [True], (sitios, pon))
    check('M03 ...y los que dice que quedan son los que quedan en el fichero, ni uno menos (ROJO en la r3: decia dos)',
          quedan > 3 and len(sitios) == quedan and '[RENAME-039] %d place(s)' % quedan in str(j.get('warnings')),
          (quedan, len(sitios), str(j.get('warnings'))[:300]))

    # ---- F1
    unidad('Base/UBase1.pas', 'type\n  TBase = class\n    procedure Pinta; virtual;\n  end;', 'procedure TBase.Pinta;\nbegin\n  Write(1);\nend;')
    unidad('SoloF/UMedio.pas', 'uses UBase1;\ntype\n  TMedio = class(TBase)\n  end;', '')
    hija = unidad('SoloF/UHija.pas', 'uses UMedio;\ntype\n  THija = class(TMedio)\n    procedure Pinta; override;\n  end;',
                  'procedure THija.Pinta;\nbegin\n  Write(2);\nend;')
    dpr = consola('FamUno', 'UBase1', '  TBase.Create.Pinta;', ['Base'])
    consola('FamDos', 'UBase1, UMedio, UHija', '  THija.Create.Pinta;', ['Base', 'SoloF'])
    antes = imprime('FamUno'), imprime('FamDos')
    check('fixture: los dos de la familia compilan', antes == ('1', '2'), antes)
    agrupa('FamUno', 'FamDos')
    j, r = renombra(donde(dpr, 'Create.Pinta', 'Pinta'), 'Dibuja')
    ahora = imprime('FamUno'), imprime('FamDos')
    check('F1 el override de otro proyecto por una clase intermedia suya cambia, y compila (ROJO: E2137)',
          j.get('applied') is True and 'THija.Dibuja' in mc.lee(hija) and ahora == antes, (ahora, r[:900]))

    # ---- F3
    funcion('ListaUno/UImp.pas', 'ImporteViejo', '19')
    funcion('ListaUno/UTar.pas', 'ImporteNeto', '7')
    funcion('ListaDos/UInf.pas', 'Publica', 'ImporteNeto', 'UTar, UImp')
    dpr = consola('Tres', 'UImp', '  Writeln(ImporteViejo);', ['ListaUno'])
    consola('Cuatro', "UImp, UInf in '..\\ListaDos\\UInf.pas'", '  Writeln(ImporteViejo, #32, Publica);', ['ListaUno'])
    antes = imprime('Tres'), imprime('Cuatro')
    check('fixture: Tres y Cuatro compilan', antes == ('19', '19 7'), antes)
    agrupa('Tres', 'Cuatro')
    j, r = renombra(donde(dpr, 'ImporteViejo', 'ImporteViejo'), 'ImporteNeto')
    ahora = imprime('Tres'), imprime('Cuatro')
    check('F3 una unidad que LISTA el otro proyecto y llama al nombre nuevo: RENAME-023 (ROJO: 19 19)',
          j.get('applied') is False and mc.es(str(j.get('blockers')), 'SR_RENAME_CAMBIA_DESTINO_FMT') and
          'UInf.pas' in str(j.get('retargeted')) and ahora == antes, (ahora, r[:900]))

    # ---- F4
    unidad('Cond/UCuenta.pas', 'var\n  Contador: Integer;', '')
    unidad('CondDos/UCond.pas', 'procedure Suma;', 'procedure Suma;\nbegin\nend;\n{$IFDEF NUNCA}\nprocedure Otra;\nbegin\n  Inc(Contador);\nend;\n{$ENDIF}',
           'UCuenta')
    dpr = consola('Cinco', 'UCuenta', '  Writeln(Contador);', ['Cond'])
    consola('Seis', 'UCuenta, UCond', '  Suma;\n  Writeln(Contador);', ['Cond', 'CondDos'])
    agrupa('Cinco', 'Seis')
    r = s.call('delphi_rename_symbol', dict(donde(dpr, 'Contador', 'Contador'), newname='Cuantos'), t=600)
    j = mc.como_json(r) or {}
    check('F4 un uso del otro proyecto que su motor no sabe: niega (RENAME-018) y dice de quien es y por que (ROJO: sin motivo)',
          j.get('applicable') is False and mc.es(str(j.get('unverified')), 'SN_REFS_SOLO_DE_OTRO_SIN_JUZGAR_FMT')
          and 'Seis.dproj' in str(j.get('unverified')), r[:1200])

    # ---- F2
    for n in ('Siete', 'Ocho'):
        s.call('delphi_create', {'kind': 'project-vcl', 'name': n, 'dir': os.path.join(J, n)}, t=180)
    s.call('delphi_create', {'kind': 'datamodule', 'name': 'UDM', 'project': os.path.join(J, 'Siete', 'Siete.dproj'), 'formname': 'DM'}, t=180)
    dm, vista = os.path.join(J, 'Siete', 'UDM.dfm'), os.path.join(J, 'Ocho', 'UMain.dfm')
    s.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(J, 'Ocho', 'Ocho.dproj'), 'path': dm[:-4] + '.pas'}, t=120)
    s.call('delphi_edit', {'path': vista[:-4] + '.pas', 'adduses': 'UDM', 'section': 'interface'}, t=60)
    for f, bloque in ((dm, '  object DS1: TDataSource\r\n    Left = 8\r\n    Top = 8\r\n  end\r\nend'),
                      (vista, '  object Rejilla: TDBGrid\r\n    Left = 8\r\n    Top = 8\r\n    DataSource = DM.DS1\r\n    TabOrder = 0\r\n  end\r\nend')):
        t = mc.lee(f).rstrip()
        mc.escribe_bytes(f, (t[:t.rindex('end')] + bloque + '\r\n').encode())
    check('fixture: el form de Ocho nombra el modulo de Siete solo en su .dfm',
          'DM.DS1' in mc.lee(vista) and 'DM.' not in mc.lee(vista[:-4] + '.pas'))
    aqui = donde(dm[:-4] + '.pas', '  DM: TDM', 'DM')
    r = s.call('delphi_references', aqui, t=600)
    check('F2 references lista el form del otro proyecto (ROJO)', 'UMain.dfm' in str((mc.como_json(r) or {}).get('designer')), r[:900])
    agrupa('Siete', 'Ocho')
    j, r = renombra(aqui, 'Datos')
    check('F2 con los dos en un grupo: su .dfm cambia con el modulo (ROJO: se quedaba en DM.DS1, sin decirlo)',
          j.get('applied') is True and 'object Datos: TDatos' in mc.lee(dm) and 'DataSource = Datos.DS1' in mc.lee(vista), r[:900])

    # ---- J1: una unit de fuera de la jaula, que el .dpr nombra con su ruta (el motor la resuelve igual)
    os.makedirs(os.path.join(BASE, 'fuera'))
    mc.escribe_bytes(os.path.join(BASE, 'fuera', 'UExtZz.pas'), b'unit UExtZz;\r\ninterface\r\nvar\r\n  Nivel: Integer;\r\nimplementation\r\nend.\r\n')
    unidad('TipJ/UTipJ.pas', 'type\n  TCaja = class\n  public\n    Nivel: Integer;\n  end;', '')
    unidad('TipJ/UDatJ.pas', 'uses UTipJ;\nvar\n  Caja: TCaja;', '')
    unidad('RepJ/UIndirecta.pas', 'procedure Pasa;', 'procedure Pasa;\nbegin\n  Caja.Nivel := Nivel;\nend;', 'UDatJ, UExtZz')
    unidad('RepK/UDirecta.pas', 'procedure Suelta;', 'procedure Suelta;\nbegin\n  Nivel := 3;\nend;', 'UTipJ, UExtZz')
    dpr = consola('Nueve', "UTipJ, UDatJ, UExtZz in '..\\..\\fuera\\UExtZz.pas', UIndirecta",
                  '  Caja := TCaja.Create;\n  Pasa;\n  Writeln(Caja.Nivel);', ['TipJ', 'RepJ'])
    r = s.call('delphi_rename_symbol', dict(donde(dpr, 'Caja.Nivel', 'Nivel'), newname='Altura'), t=600)
    kept = [h for g in (mc.como_json(r) or {}).get('keptPlaces') or [] for f in g['files'] for h in f['hits'] if 'Caja.Nivel' in h['text']]
    # (los avisos, aparte: RENAME-045 cita la puerta del build, BUILD-061, que nombra lo que el .dpr ESCRIBE - el
    # agente lo lee en su proyecto -, no donde se declara lo de fuera)
    listas = str({k: v for k, v in (mc.como_json(r) or {}).items() if k != 'warnings'})
    check('J1 rename: lo que se declara fuera de la jaula es "de fuera", sin su ruta ni su linea (ROJO: las daba)',
          [(h.get('resolvedTo'), 'resolvedLine' in h) for h in kept] == [(mc.catalogo()['SF_REFS_DE_FUERA'], False)]
          and 'UExtZz.pas' not in listas, (kept, r[:1200]))
    dpr = consola('Diez', "UTipJ, UExtZz in '..\\..\\fuera\\UExtZz.pas', UDirecta",
                  '  Suelta;\n  with TCaja.Create do Writeln(Nivel);', ['TipJ', 'RepK'])
    r = s.call('delphi_references', donde(os.path.join(J, 'TipJ', 'UTipJ.pas'), 'Nivel: Integer', 'Nivel'), t=600)
    r2 = s.call('delphi_references', donde(dpr, 'Writeln(Nivel)', 'Nivel'), t=600)
    check('J1 references: el homonimo de fuera, tampoco (ROJO, tambien en la 1.37)',
          mc.catalogo()['SF_REFS_DE_FUERA'] in r2 and 'UExtZz.pas' not in r + r2, (r2[:1500]))

    # ---- M04
    check('M04 RENAME-010 no dice como quedo el disco: SYS-018, dentro, puede decir lo contrario (ROJO: "is back to...")',
          'back' not in mc.catalogo()['SR_RENAME_APPLY_FAILED_FMT'] and '%s' in mc.catalogo()['SR_RENAME_APPLY_FAILED_FMT'],
          mc.catalogo()['SR_RENAME_APPLY_FAILED_FMT'])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.38: los renombrados de la auditoria de la 1.37')
