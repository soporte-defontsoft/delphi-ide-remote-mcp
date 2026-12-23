"""1.38: los renombrados de la auditoria externa de la 1.37 (GPT Astra 6.3; M01 a M04), medidos el 23-dic-2026.

Lo que mide es el PROGRAMA: lo que imprime antes y despues del rename. Compilar no basta: dos de los tres compilaban igual
y hacian otra cosa.

  M01 el nombre nuevo ya es una funcion de otra unidad, y quien la llama esta en una carpeta del search path donde nadie
      escribe el viejo: RENAME-023 (ROJO contra la 1.37.0, y contra la 1.36.2: applicable, e imprimia 19 19 por 19 7)
  M01q guardas: con la llamada calificada, o con un nombre libre, el rename se aplica y el programa imprime lo mismo
  M02 allroots=true: el uso que otro proyecto tiene en una carpeta de SU search path, que nadie lista, cambia y ese
      proyecto compila (ROJO: applicable, con su carpeta en scope, y no compilaba); references lo lista con su proyecto
  M02m ...y uno que solo puede resolver el motor de ese proyecto: un miembro, por una variable de una unidad suya
  M03 en una linea con el campo y otra cosa que se llama igual (Cliente.Saldo + Saldo, Cliente.Saldo := Saldo) cambia solo
      el campo (ROJO: las dos; no compilaba o, con otro Credito a la vista, compilaba e imprimia otro valor)
  M04 el encabezado de un rename que no se pudo aplicar no dice como quedaron los ficheros: lo dice la causa

Usage:  python tests/test_auditoria_rename_138.py [path-to-DelphiLspMcp.exe]
"""
import os
import subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('auditoria_rename_138'))
J = os.path.join(BASE, 'jail')
os.makedirs(J)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J}), nombre='auditoria-138', t=600)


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
    j, r = renombra(donde(uno, 'SumaComun', 'SumaComun'), 'TotalComun', allroots=True)
    ahora = imprime('Uno'), imprime('Dos')
    check('M02 allroots=true: cambia tambien alli, y los dos programas imprimen lo mismo (ROJO: Dos no compilaba)',
          j.get('applied') is True and 'TotalComun' in mc.lee(usa_dos) and ahora == antes, (ahora, r[:900]))
    como_estaban(foto)
    j, r = renombra(donde(uno, 'Create.Total', 'Total'), 'Importe', allroots=True)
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

    # ---- M04
    check('M04 RENAME-010 no dice como quedo el disco: SYS-018, dentro, puede decir lo contrario (ROJO: "is back to...")',
          'back' not in mc.catalogo()['SR_RENAME_APPLY_FAILED_FMT'] and '%s' in mc.catalogo()['SR_RENAME_APPLY_FAILED_FMT'],
          mc.catalogo()['SR_RENAME_APPLY_FAILED_FMT'])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.38: los renombrados de la auditoria de la 1.37')
