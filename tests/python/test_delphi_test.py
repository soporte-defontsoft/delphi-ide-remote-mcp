"""E2E battery for v0.59.0-beta - delphi_test: the difference between "it
compiles" and "it works".

Two independent reviews (mine and an agent's, 2026-08-25) named the same gap
as the biggest one left: an agent could write code and never learn whether it
does the right thing. This battery builds a green suite and a red one and
checks the server tells them apart, with numbers.

Usage:  python tests/python/test_delphi_test.py [path-to-DelphiLspMcp.exe]
"""
import glob, json, os, threading, time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('dtest')
EXE = mc.copia_exe(BASE)

def spawn(extra_env=None):
    # plazo de 600 s: compila y ejecuta suites
    return mc.Stdio(EXE, mc.entorno(dict({'DELPHI_MCP_ROOTS': BASE}, **(extra_env or {}))),
                    nombre='dt', t=600)
def J(t):
    try: return json.loads(t)
    except Exception: return {}

A = spawn()                                    # sin permiso de ejecutar
B = spawn({'DELPHI_MCP_ALLOW_TESTS': '1'})     # con el interruptor

# ---- fixtures: una suite verde y una roja, y un proyecto que NO es test ----
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'VerdeTest', 'dir': os.path.join(BASE, 'VerdeTest')})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
VERDE = os.path.join(BASE, 'VerdeTest', 'VerdeTest.dpr')
open(VERDE, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""program VerdeTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils;

procedure Comprobar(const AName: string; ACond: Boolean);
begin
  if ACond then
    Writeln('PASS ', AName)
  else
  begin
    Writeln('FAIL ', AName);
    ExitCode := 1;
  end;
end;

begin
  Comprobar('suma', 2 + 2 = 4);
  Comprobar('cadena', UpperCase('ab') = 'AB');
  Comprobar('resta', 5 - 3 = 2);
end.
""")
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'RojoTest', 'dir': os.path.join(BASE, 'RojoTest')})
ROJO = os.path.join(BASE, 'RojoTest', 'RojoTest.dpr')
open(ROJO, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""program RojoTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils;

procedure Comprobar(const AName: string; ACond: Boolean);
begin
  if ACond then
    Writeln('PASS ', AName)
  else
  begin
    Writeln('FAIL ', AName);
    ExitCode := 1;
  end;
end;

begin
  Comprobar('esta bien', True);
  Comprobar('esta MAL a proposito', 1 = 2);
end.
""")
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'NormalApp', 'dir': os.path.join(BASE, 'NormalApp')})
check('NormalApp creado (sin el, "no cuenta un proyecto normal" no mide nada)',
      os.path.isfile(os.path.join(BASE, 'NormalApp', 'NormalApp.dpr')), r[:200])
# ...y con DUnitX nombrado en un COMENTARIO: no lo hace una suite (1.10.0, el
# lexico de la casa; se buscaba 'DUnitX.' en el texto entero)
_n = os.path.join(BASE, 'NormalApp', 'NormalApp.dpr')
_b = open(_n, 'rb').read()
open(_n, 'wb').write(_b.replace(b'{$APPTYPE CONSOLE}',
                                b'{$APPTYPE CONSOLE}\r\n// la version de antes usaba DUnitX.TestFramework', 1))
check('NormalApp lleva DUnitX en un comentario', b'usaba DUnitX.TestFramework' in open(_n, 'rb').read(), '')

# una suite DUnitX con un test que LANZA (1.10.0): para DUnitX un error no es
# un fallo ('Tests Errored', bloque 'Tests With Errors'), y delphi_test solo
# leia 'Tests Failed': la suite salia 'pass' con el ejecutable acabando en 1
# (medido en la mutacion de la 1.10.0: 'pass 16/17' sin fallos)
r = A.call('delphi_create', {'kind': 'project-test', 'name': 'LanzaTest', 'dir': os.path.join(BASE, 'LanzaTest')})
check('LanzaTest creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
LANZA = os.path.join(BASE, 'LanzaTest', 'LanzaTest.dproj')
open(os.path.join(BASE, 'LanzaTest', 'ULanzaTest.pas'), 'w', encoding='utf-8-sig', newline='\r\n').write(
"""unit ULanzaTest;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLanzaTest = class
  public
    [Test]
    procedure Bien;
    [Test]
    procedure Lanza;
  end;

implementation

uses
  System.SysUtils;

procedure TLanzaTest.Bien;
begin
  Assert.AreEqual(4, 2 + 2);
end;

procedure TLanzaTest.Lanza;
begin
  raise Exception.Create('lanza a proposito: í ñ € Ç');
end;

initialization
  TDUnitX.RegisterTestFixture(TLanzaTest);

end.
""")

# una suite DUnitX VERDE cuyo runner falla DESPUES del resumen (un cierre global
# que lanza: ExitCode 2), y una de consola con todo PASS que sale con 3 (1.20.2,
# censo de lo que imita a un juez): las cuentas decian 'pass' y el exit code no
# se miraba (medido el 18-oct-2026 contra produccion: 'pass', exitCode 2)
r = A.call('delphi_create', {'kind': 'project-test', 'name': 'CierreTest', 'dir': os.path.join(BASE, 'CierreTest')})
check('CierreTest creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
CIERRE = os.path.join(BASE, 'CierreTest', 'CierreTest.dproj')
_c = os.path.join(BASE, 'CierreTest', 'CierreTest.dpr')
_t = open(_c, encoding='utf-8-sig').read()
check('CierreTest: el runner de delphi_create pone ExitCode 1 si algo falla', 'ExitCode := 1;' in _t, _t)
open(_c, 'w', encoding='utf-8-sig', newline='').write(_t.replace(
    'ExitCode := 1;', "ExitCode := 1;\r\n    raise Exception.Create('fallo al cerrar la suite');", 1))
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'SaleMalTest', 'dir': os.path.join(BASE, 'SaleMalTest')})
SALEMAL = os.path.join(BASE, 'SaleMalTest', 'SaleMalTest.dpr')
open(SALEMAL, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""program SaleMalTest;

{$APPTYPE CONSOLE}

begin
  Writeln('PASS uno');
  Writeln('PASS dos');
  ExitCode := 3;
end.
""")

# B4 de la 1.29: una consola es un test si su nombre tiene la PALABRA test, tests, testing, spec o specs
# (MyAppTests, unit_tests); 'test' o 'spec' dentro de otra palabra no (Latest, Inspector: lo eran)
# ...y lo que unas minusculas pegadas no dejan ver como palabra: empieza por test/spec o acaba en tests/specs
# (mormot2tests, el runner de mORMot2: el revisor de regresiones de la 1.29 midio que se perdia)
for _n in ('Latest', 'Inspector', 'unit_tests', 'mormot2tests', 'Testrunner'):
    os.makedirs(os.path.join(BASE, 'Nombres', _n), exist_ok=True)
    open(os.path.join(BASE, 'Nombres', _n, _n + '.dpr'), 'w', encoding='utf-8', newline='\r\n').write(
        'program %s;\n\n{$APPTYPE CONSOLE}\n\nbegin\nend.\n' % _n)

# ---- discover ----
j = J(A.call('delphi_test', {'command': 'discover', 'path': BASE}))
names = [p.get('name', '') for p in mc.ficheros(j, 'projects')]
check('discover: Latest e Inspector (test y spec dentro de otra palabra) NO son tests; unit_tests si (B4 de la 1.29)',
      'Latest.dpr' not in names and 'Inspector.dpr' not in names and 'unit_tests.dpr' in names, names)
check('discover: mormot2tests y Testrunner (minusculas pegadas: acaba en tests, empieza por test) SI son tests',
      'mormot2tests.dpr' in names and 'Testrunner.dpr' in names, names)
check('discover encuentra las dos suites', 'VerdeTest.dpr' in names and 'RojoTest.dpr' in names, str(j)[:300])
check('discover NO cuenta un proyecto normal', 'NormalApp.dpr' not in names, names)
check('discover dice el framework y el porque', mc.ficheros(j, 'projects') and all(p.get('framework') and p.get('why') for p in mc.ficheros(j, 'projects')), str(j)[:250])
j = J(A.call('delphi_test', {'command': 'discover', 'path': os.path.join(BASE, 'NormalApp')}))
check('carpeta sin tests: total 0 con explicacion', j.get('total') == 0 and mc.es(j.get('note') or '', 'SN_TEST_NONE'), str(j)[:250])
check('...con una carpeta, sin pathNote', 'pathNote' not in j, str(j)[:250])
# P13 de la 1.29.1: con un FICHERO se busca en su carpeta, y ahora se dice cual
j = J(A.call('delphi_test', {'command': 'discover', 'path': os.path.join(BASE, 'NormalApp', 'NormalApp.dpr')}))
check('discover con un fichero: TEST-021 y TEST-038 dice que se busco en su carpeta',
      j.get('total') == 0 and mc.es(j.get('note') or '', 'SN_TEST_NONE')
      and mc.es(j.get('pathNote') or '', 'SN_TEST_DISCOVER_FICHERO_FMT') and 'NormalApp' in (j.get('pathNote') or ''),
      str(j)[:300])

# ---- el interruptor ----
r = A.call('delphi_test', {'command': 'run', 'project': VERDE})
check('sin AllowTests: run RECHAZADO nombrando el interruptor', mc.rechazado(r) and mc.es(r, 'SR_TEST_DISABLED'), r[:250])
r = A.call('delphi_test', {'command': 'discover', 'path': BASE})
# (revisor de baterias de la 1.27) un JSON de error tambien empieza por '{': funciona es sin fallo
check('sin AllowTests: discover SI funciona', not mc.fallo(r) and r.startswith('{'), r[:150])

# ---- run verde ----
j = J(B.call('delphi_test', {'command': 'run', 'project': VERDE}, t=900))
check('suite verde: result=pass', j.get('result') == 'pass', str(j)[:400])
check('suite verde: 3 de 3', j.get('total') == 3 and j.get('passed') == 3 and j.get('failed') == 0, str(j)[:300])
# errored va con failed, tambien con 0: el contrato lo promete (S5 de la 1.32; ROJO contra la 1.31.0, que lo callaba)
check('suite verde: errored=0 presente, como failed', j.get('errored') == 0, str(j)[:300])
check('suite verde: veredicto por numeros', j.get('verdictFrom') == 'counts', str(j)[:200])
check('suite verde: dice el binario y la duracion', bool(j.get('binary')) and j.get('durationMs') is not None, str(j)[:250])
# el campo del contrato, que desde la 1.11.0 es siempre true (sin contenedor no
# corre); lo que la jaula HACE lo mide test_delphi_test_contenedor
check('suite verde: la respuesta declara sandboxed=true', j.get('sandboxed') is True, str(j)[:200])
# 1.13.0 (revisor de tokens): ni la nota fija TEST-024 en cada ejecucion (la
# suite verde es un runner de consola; el recuadro de DUnitX lo mira
# test_delphi_test_contenedor, que corre uno)
check('suite verde: sin la nota fija TEST-024', 'note' not in j, str(j)[:500])
check('suite verde sin filter: ninguna filterNote (control de A5)', 'filterNote' not in j, str(j)[:500])
# W6 de la 1.29.2 (A5 de la 1.29.3): filter con un runner de CONSOLA le llega como --run:<filtro> y solo vale si el
# programa lo lee; la respuesta no lo decia (filter=x06 corrio 99 de 99). Esta suite no lo lee: corre las 3, y lo
# dice TEST-040; y no la nota TEST-035, que es de DUnitX
j = J(B.call('delphi_test', {'command': 'run', 'project': VERDE, 'filter': 'Solo1'}, t=900))
check('A5 suite de consola con filter: corre las 3 y filterNote TEST-040 dice que el filtro solo vale si el programa '
      'lee su linea (ROJO sin A5: callaba)',
      j.get('total') == 3 and mc.es(j.get('filterNote') or '', 'SN_TEST_FILTRO_CONSOLA_FMT')
      and 'Solo1' in (j.get('filterNote') or '') and not mc.es(j.get('filterNote') or '', 'SN_TEST_FILTRO_SIN_TESTS_FMT'),
      str(j)[:500])

# ---- run rojo ----
j = J(B.call('delphi_test', {'command': 'run', 'project': ROJO}, t=900))
check('suite roja: result=fail', j.get('result') == 'fail', str(j)[:400])
# (revisor de baterias de la 1.27) "de 2" tambien se mira (el total no se comprobaba)
check('suite roja: 1 de 2 y el fallo NOMBRADO', j.get('total') == 2 and j.get('failed') == 1 and
      any('MAL' in f for f in j.get('failures', [])), str(j)[:350])
check('suite roja: exitCode distinto de 0', j.get('exitCode') not in (0, None), str(j)[:200])

# ---- run con un test que lanza ----
j = J(B.call('delphi_test', {'command': 'run', 'project': LANZA}, t=900))
check('suite con un test que lanza: result=fail', j.get('result') == 'fail', str(j)[:400])
check('...con el error contado y NOMBRADO', j.get('errored') == 1 and j.get('failed') == 0
      and any('Lanza' in f and 'a proposito' in f for f in j.get('failures', [])), str(j)[:400])
# ...y su mensaje, con acentos, como lo escribio el test (1.22.1): el runner de Delphi escribe a
# la tuberia en la ANSI de la maquina (su RTL) y el servidor lo leia en la OEM, la de una consola:
# i, n con tilde, euro y C cedilla llegaban como Y con tilde, +-, C cedilla y A con tilde
mc.check_1252('...con su mensaje con acentos intacto (i n euro C de la 1252, no leidos en la OEM)',
      any('a proposito: í ñ € Ç' in f for f in j.get('failures', [])), str(j.get('failures'))[:300])

# ---- cuentas en verde y el runner saliendo con error: manda el exit code ----
j = J(B.call('delphi_test', {'command': 'run', 'project': CIERRE}, t=900))
check('DUnitX verde que falla al cerrar: las cuentas en verde (sin ellas no mide nada)',
      j.get('total') == 1 and j.get('passed') == 1 and j.get('failed') == 0 and j.get('exitCode') == 2, str(j)[:400])
check('...result=fail por el exit code, con la nota TEST-034',
      j.get('result') == 'fail' and j.get('verdictFrom') == 'exitCode'
      and mc.es(j.get('verdictNote') or '', 'SN_TEST_VERDE_CON_SALIDA_FMT'), str(j)[:500])
j = J(B.call('delphi_test', {'command': 'run', 'project': SALEMAL}, t=900))
check('consola con todo PASS que sale con 3: result=fail por el exit code',
      j.get('passed') == 2 and j.get('failed') == 0 and j.get('exitCode') == 3
      and j.get('result') == 'fail' and j.get('verdictFrom') == 'exitCode', str(j)[:400])

# un test NUEVO metido con delphi_edit INSERT metodo, con su atributo delante y
# una directiva detras (1.11.2): se rechazaba con EDIT-070. Que DUnitX lo
# CORRA es la prueba de que el [Test] cayo en la declaracion (medido: en la
# implementacion compila y la RTTI no lo ve) y de que 'virtual' no fue a la
# implementacion (alli es E2070 y la suite no compila)
r = A.call('delphi_edit', {'path': os.path.join(BASE, 'LanzaTest', 'ULanzaTest.pas'), 'insert': 'metodo',
                           'inclass': 'TLanzaTest', 'visibility': 'public',
                           'code': "[Test]\nprocedure Insertado; virtual;\nbegin\n  Assert.AreEqual(9, 3 * 3);\nend;"})
check('INSERT metodo con [Test] y virtual en la suite DUnitX: las dos mitades',
      mc.abre(r, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT'), r[:300])
j = J(B.call('delphi_test', {'command': 'run', 'project': LANZA}, t=900))
check('...y DUnitX lo CORRE: 3 tests, 2 pasan (Bien e Insertado) y 1 lanza',
      j.get('total') == 3 and j.get('passed') == 2 and j.get('errored') == 1, str(j)[:400])

# ---- un [TestFixture] que nadie registra (A6 de la 1.29.1) ----
# El runner del asistente DUnitX del IDE (creado por David el 11-nov-2026) busca los fixtures por RTTI
# ({$STRONGLINKTYPES ON} + UseRTTI): uno sin RegisterTestFixture corre igual. El de delphi_create solo
# corria los registrados: el test del agente no se ejecutaba y el run decia pass con uno menos.
# total == 2 tambien dice que el registrado no se cuenta dos veces
RTTI = os.path.join(BASE, 'RttiTest')
r = A.call('delphi_create', {'kind': 'project-test', 'name': 'RttiTest', 'dir': RTTI})
check('RttiTest creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
# ...y CREATE-012 no lo da por necesario (dirigido de Hermes, 11-nov-2026: "un lector de CREATE-012 podria asumir que
# sin registrar NO cuenta")
check('RttiTest: CREATE-012 dice que registrar un fixture es opcional (los encuentra por RTTI)',
      mc.es(r, 'SN_CREATE_TEST_NOTE_FMT') and 'RTTI' in r and 'optional' in r, r[-500:])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'USuelto', 'project': os.path.join(RTTI, 'RttiTest.dpr')})
check('RttiTest: USuelto entra en el proyecto', mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT'), r[:200])
open(os.path.join(RTTI, 'USuelto.pas'), 'w', encoding='utf-8-sig', newline='\r\n').write(
"""unit USuelto;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSuelto = class
  public
    [Test]
    procedure SinRegistrar;
  end;

implementation

procedure TSuelto.SinRegistrar;
begin
  Assert.AreEqual(6, 2 * 3);
end;

end.
""")
j = J(B.call('delphi_test', {'command': 'run', 'project': os.path.join(RTTI, 'RttiTest.dproj')}, t=900))
check('un [TestFixture] sin RegisterTestFixture CORRE, como en el runner del IDE: 2 tests (ROJO: 1 y pass)',
      j.get('total') == 2 and j.get('passed') == 2 and j.get('result') == 'pass', str(j)[:400])

# ---- contratos ----
r = B.call('delphi_test', {'command': 'run', 'project': os.path.join(BASE, 'NormalApp', 'NormalApp.dpr')})
check('un proyecto que no es test: rechazado y explicado', mc.es(r, 'SR_TEST_NOTATEST_FMT'), r[:300])
# un PAQUETE es un proyecto (R1 de Fable, depuracion de la 1.23): su .dpk se negaba con CFG-033 "no es un proyecto
# (.dproj, .dpr o .dpk)", la negativa que lo da por bueno; ahora sigue hasta TEST-018, que dice que un test es un programa
r = B.call('delphi_create', {'kind': 'project-package', 'name': 'PaqT', 'dir': os.path.join(BASE, 'PaqT')})
r = B.call('delphi_test', {'command': 'run', 'project': os.path.join(BASE, 'PaqT', 'PaqT.dpk')})
check('un paquete (.dpk) no es un test: TEST-018, no CFG-033 "no es un proyecto" (ROJO contra r1222s)',
      mc.es(r, 'SR_TEST_NOTATEST_FMT') and not mc.es(r, 'SR_UNIT_PROJECT_EXT_FMT'), r[:300])
# ...y uno que NOMBRA DUnitX. (un paquete de ayudas de test) tampoco: KindOf lo daba por test, se compilaba el paquete
# y se lanzaba su .bpl (error 193; octava pasada de Fable sobre 15c8cab). Un test es un programa
# (revisor de baterias de la 1.27) el montaje con su control: delphi_create NIEGA DUnitX.AyudasPaq (CREATE-010, cuelga
# de un espacio de la biblioteca; medido), asi que el .dpk no nombraba DUnitX. y el check de abajo era el de arriba
# otra vez. La unidad nace con un nombre propio y se renombra a mano, como la tendria un paquete que ya existe
PAQ = os.path.join(BASE, 'PaqT')
r = B.call('delphi_create', {'kind': 'unit', 'name': 'AyudasPaq', 'project': os.path.join(PAQ, 'PaqT.dpk')})
for _f, _de, _a in (('PaqT.dpk', b"AyudasPaq in 'AyudasPaq.pas'", b"DUnitX.AyudasPaq in 'DUnitX.AyudasPaq.pas'"),
                    ('PaqT.dproj', b'Include="AyudasPaq.pas"', b'Include="DUnitX.AyudasPaq.pas"'),
                    ('AyudasPaq.pas', b'unit AyudasPaq;', b'unit DUnitX.AyudasPaq;')):
    _p = os.path.join(PAQ, _f)
    if os.path.isfile(_p):
        _b = open(_p, 'rb').read()
        open(_p, 'wb').write(_b.replace(_de, _a))
if os.path.isfile(os.path.join(PAQ, 'AyudasPaq.pas')):
    os.rename(os.path.join(PAQ, 'AyudasPaq.pas'), os.path.join(PAQ, 'DUnitX.AyudasPaq.pas'))
check('fixture: el paquete nombra DUnitX.AyudasPaq (en su contains, y la unidad existe)',
      "DUnitX.AyudasPaq in 'DUnitX.AyudasPaq.pas'" in mc.lee(os.path.join(PAQ, 'PaqT.dpk')) and
      'unit DUnitX.AyudasPaq;' in mc.lee(os.path.join(PAQ, 'DUnitX.AyudasPaq.pas')), r[:300])
r = B.call('delphi_test', {'command': 'run', 'project': os.path.join(BASE, 'PaqT', 'PaqT.dpk')}, t=900)
check('un paquete que nombra DUnitX. tampoco es un test: TEST-018 sin compilar ni lanzar nada (ROJO contra r1222v)',
      mc.es(r, 'SR_TEST_NOTATEST_FMT') and not os.path.isdir(os.path.join(BASE, 'PaqT', 'Win64')), r[:300])
# F1-3 (1.29): programa o paquete por la CABECERA de su fuente, como lo compila dcc, no por la extension: el mismo
# paquete en un .dpr pasaba la guarda (iba por la extension) y seguia a compilar y lanzar
open(os.path.join(PAQ, 'PaqDpr.dpr'), 'wb').write(open(os.path.join(PAQ, 'PaqT.dpk'), 'rb').read())
r = B.call('delphi_test', {'command': 'run', 'project': os.path.join(PAQ, 'PaqDpr.dpr')}, t=900)
check('F1-3 un .dpr que empieza por package no es un test: TEST-018 por su cabecera, sin compilar nada',
      mc.es(r, 'SR_TEST_NOTATEST_FMT') and 'PaqDpr.dpr' in r and not os.path.isdir(os.path.join(PAQ, 'Win64')),
      r[:300])
r = B.call('delphi_test', {'command': 'run'})
check('run sin project rechazado con pista', mc.rechazado(r) and mc.es(r, 'SR_TEST_NEED_PROJECT'), r[:200])
r = B.call('delphi_test', {'command': 'volar', 'path': BASE})
check('comando invalido', mc.es(r, 'SR_TEST_CMD_FMT'), r[:150])
r = B.call('delphi_test', {'command': 'run', 'project': 'C:\\Windows\\x.dproj'})
check('fuera de la jaula rechazado', mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT'), r[:200])

# una suite que NO compila: se dice, no se ejecuta nada viejo
# ojo: Delphi IGNORA lo que va despues de "end." - hay que romperlo DENTRO
_txt = open(ROJO, encoding='utf-8-sig').read().replace(
    "Comprobar('esta bien', True);", "esto no compila ni de lejos;")
open(ROJO, 'w', encoding='utf-8-sig', newline='').write(_txt)
j = J(B.call('delphi_test', {'command': 'run', 'project': ROJO}, t=900))
check('suite que no compila: result=build-failed con los errores',
      j.get('result') == 'build-failed' and bool(j.get('build')), str(j)[:300])

# ---- C2 de 4.8: enlaces en la carpeta del test hacia una victima de FUERA (la
# carpeta de la bateria no es una raiz). Ni la copia lleva al contenedor lo de
# detras de uno de la carpeta de salida (CopiaArbol sigue solo lo que la sesion
# lee), ni la limpieza (BorraArbol) cruza uno que aparece DENTRO de la carpeta
# del test mientras corre, el que plantaria el codigo del agente. Lo planta la
# bateria: la carpeta es de la casa de su copia del servidor, y el test duerme
VICT = mc.carpeta('dtest-victima')
open(os.path.join(VICT, 'secreto.txt'), 'w').write('SECRETO')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'EnlaceTest', 'dir': os.path.join(BASE, 'EnlaceTest')})
ENLACE = os.path.join(BASE, 'EnlaceTest', 'EnlaceTest.dpr')
open(ENLACE, 'w', encoding='utf-8-sig', newline='\r\n').write(
"""program EnlaceTest;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils;

begin
  Sleep(8000);
  if FileExists(ExtractFilePath(ParamStr(0)) + 'Fuera\\secreto.txt') then
  begin
    Writeln('FAIL lo de detras del enlace de la salida llego al contenedor');
    ExitCode := 1;
  end
  else
    Writeln('PASS lo de detras del enlace de la salida no llego');
end.
""")
j = J(B.call('delphi_test', {'command': 'run', 'project': ENLACE}, t=900))
check('C2 control: sin enlaces el test corre y pasa', j.get('result') == 'pass' and bool(j.get('binary')), str(j)[:300])
SALIDA = os.path.dirname(mc.real(j.get('binary') or ''))
check('C2 fixture: un junction en la carpeta de salida hacia la victima de fuera',
      os.path.isdir(SALIDA) and mc.junction(os.path.join(SALIDA, 'Fuera'), VICT), SALIDA)
CASA_TEST = os.path.join(BASE, mc.TEMPORALES, 'test-*')
antes = set(glob.glob(CASA_TEST))
corrida = {}
hilo = threading.Thread(target=lambda: corrida.update(
    j=J(B.call('delphi_test', {'command': 'run', 'project': ENLACE}, t=900))))
hilo.start()
plantado = None
while hilo.is_alive() and not plantado:
    for d in set(glob.glob(CASA_TEST)) - antes:
        if os.path.isfile(os.path.join(d, 'EnlaceTest.exe')) and mc.junction(os.path.join(d, 'Plantado'), VICT):
            plantado = os.path.join(d, 'Plantado')
    time.sleep(0.2)
hilo.join(900)
j = corrida.get('j', {})
check('C2 fixture: la bateria planto un junction DENTRO de la carpeta del test mientras corria', bool(plantado), plantado)
check('C2 la copia no llevo al contenedor lo de detras del junction de la salida (el test pasa) ni lo lista',
      j.get('result') == 'pass' and j.get('passed') == 1 and 'secreto' not in json.dumps(j), str(j)[:400])
check('C2 ...y la limpieza de la carpeta del test no cruzo el junction plantado: la victima intacta',
      os.listdir(VICT) == ['secreto.txt'] and open(os.path.join(VICT, 'secreto.txt')).read() == 'SECRETO'
      and not (plantado and os.path.lexists(plantado)), (os.listdir(VICT), plantado))
mc.borra(VICT)

A.mata(); B.mata()
mc.fin('delphi_test battery')
