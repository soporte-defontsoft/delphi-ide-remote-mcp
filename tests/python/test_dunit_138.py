# -*- coding: utf-8 -*-
r"""delphi_test con un proyecto DUnit, el framework de pruebas que trae el IDE (1.38). Lo vio la sesion de otro
proyecto con Fable 5.2 (23-dic-2026: "fail" sin salida y sin decir por que) y se midio el 24-dic con la plantilla
del IDE (ObjRepos\en\DUnitTestProjectTemplate.dpr): delphi_test solo leia el resumen de DUnitX y las lineas
PASS/FAIL, y el resumen de DUnit (su TextTestRunner, DUnitConsts) no era ninguno de los dos.

  D1  consola, 3 tests bien: total 3 y passed 3 por el resumen de DUnit ("OK: 3 tests"), y framework lo dice.
      Contaba UN test: la linea "OK: 3 tests" por la regla de la primera palabra
  D2  consola, un fallo y un error de 3: fail por las cuentas (total 3, failed 1, errored 1) y en failures cada
      uno con su mensaje. DUnit acaba con 0: salia no-tests ("It finished fine")
  D3  un programa que no escribe nada y acaba con error - lo que hace el runner de VENTANA de DUnit (la plantilla
      sin consola) en el contenedor del servicio, que no tiene escritorio: TEST-041 lo dice, sin mandar a mirar un
      outputTail vacio (TEST-009 lo hacia). La bateria no lanza el de ventana: aqui, en la sesion interactiva, su
      ventana espera hasta el plazo (medido), y ninguna bateria abre ventanas en el escritorio de la maquina
  D4  lo que TEST-041 aconseja funciona: la plantilla sin la consola del proyecto, con CONSOLE_TESTRUNNER en
      DCC_Define, cuenta sus 3

  D6  un proyecto DUnit que NO se llama test: lo es por lo que usa - una unidad de la carpeta de DUnit del IDE -,
      y cuenta sus 3 (ROJO sin el arreglo: TEST-018); una consola con otro nombre que no usa nada de DUnit,
      TEST-018 como siempre

  D7  una entrada del uses que no es el nombre de una unidad (a medio escribir, unas marcas de conflicto) no se pega
      a la carpeta de DUnit: el discover de la raiz sigue listando los proyectos buenos (ROJO contra d2cf0e4f:
      SYS-009 para toda la raiz), y una que sale de esa carpeta con ..\ no hace de test a quien la escribe (ROJO:
      lo daba por DUnit si ese .pas existia - un oraculo de lo que hay fuera de las raices)

D1, D2 y D3 son ROJAS contra 37af971c (la r8 de la 1.38).

Uso:  python tests/python/test_dunit_138.py [ruta-a-DelphiLspMcp.exe]
"""
import json, os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('dunit-138')
EXE = mc.copia_exe(BASE)
# plazo de 600 s: compila y ejecuta
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'DELPHI_MCP_ALLOW_TESTS': '1'}), nombre='du', t=600)


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


DIR = os.path.join(BASE, 'CalcTests')
DPROJ = os.path.join(DIR, 'CalcTests.dproj')
# la plantilla de proyecto DUnit del IDE, con su unidad de pruebas
PLANTILLA = """program CalcTests;
{
  Delphi DUnit Test Project
}

{$IFDEF CONSOLE_TESTRUNNER}
{$APPTYPE CONSOLE}
{$ENDIF}

uses
  DUnitTestRunner,
  UCalcPruebas in 'UCalcPruebas.pas';

{$R *.RES}

begin
  DUnitTestRunner.RunRegisteredTests;
end.
"""


def escribe_pruebas(multiplica, divide):
    open(os.path.join(DIR, 'UCalcPruebas.pas'), 'w', encoding='utf-8-sig', newline='\r\n').write(
        """unit UCalcPruebas;

interface

uses
  System.SysUtils, TestFramework;

type
  TCalcPruebas = class(TTestCase)
  published
    procedure Suma;
    procedure Multiplica;
    procedure Divide;
  end;

implementation

procedure TCalcPruebas.Suma;
begin
  CheckEquals(4, 2 + 2);
end;

procedure TCalcPruebas.Multiplica;
begin
  CheckEquals(%s, 2 * 2);
end;

procedure TCalcPruebas.Divide;
begin
  %s
end;

initialization
  RegisterTest(TCalcPruebas.Suite);
end.
""" % (multiplica, divide))


def corre():
    return srv.call('delphi_test', {'command': 'run', 'project': DPROJ, 'timeoutms': 120000}, 600)


try:
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'CalcTests', 'dir': DIR})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    open(os.path.join(DIR, 'CalcTests.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(PLANTILLA)
    escribe_pruebas('4', 'CheckEquals(2, 4 div 2);')

    # D1 consola (la de delphi_create lleva DCC_ConsoleTarget), 3 bien
    r = corre()
    j = J(r)
    check('D1 DUnit en consola, 3 bien: pass por el resumen de DUnit, total 3 y passed 3, y framework lo dice',
          j.get('result') == 'pass' and j.get('verdictFrom') == 'counts' and j.get('total') == 3
          and j.get('passed') == 3 and j.get('failed') == 0 and 'DUnit' in (j.get('framework') or ''),
          {k: j.get(k) for k in ('result', 'verdictFrom', 'total', 'passed', 'failed', 'framework')} or r[:400])

    # D2 un fallo (CheckEquals) y un error (una excepcion) de 3: DUnit acaba con 0
    escribe_pruebas('5', "raise Exception.Create('roto a proposito');")
    r = corre()
    j = J(r)
    fallos = j.get('failures') or []
    check('D2 un fallo y un error de 3: fail por las cuentas, total 3, failed 1, errored 1',
          j.get('result') == 'fail' and j.get('verdictFrom') == 'counts' and j.get('total') == 3
          and j.get('passed') == 1 and j.get('failed') == 1 and j.get('errored') == 1,
          {k: j.get(k) for k in ('result', 'verdictFrom', 'total', 'passed', 'failed', 'errored', 'exitCode')}
          or r[:400])
    check('D2b failures nombra cada uno con su mensaje',
          any('Multiplica' in f and 'expected: <5> but was: <4>' in f for f in fallos)
          and any('Divide' in f and 'roto a proposito' in f for f in fallos), fallos or r[-600:])

    # D2c el mensaje de un test que lanza lleva una linea "OK: 9 tests": va DETRAS del resumen rojo, entre sus
    # errores, y no es otro resumen. El lector tomaba el ultimo de toda la salida: la suite roja salia verde
    escribe_pruebas('5', "raise Exception.Create('roto'#13#10'OK: 9 tests'#13#10'fin');")
    r = corre()
    j = J(r)
    check('D2c un mensaje con "OK: 9 tests" detras del resumen rojo no lo vuelve verde',
          j.get('result') == 'fail' and j.get('total') == 3 and j.get('failed') == 1 and j.get('errored') == 1,
          {k: j.get(k) for k in ('result', 'total', 'passed', 'failed', 'errored')} or r[:400])

    # D3 un programa que no escribe NADA y acaba con error. El runner de VENTANA de DUnit acaba asi en el
    # contenedor del SERVICIO (sesion 0, sin escritorio: medido el 24-dic-2026, exit 1 en 0,2 s); aqui, en la
    # sesion interactiva, su ventana espera hasta el plazo (medido: timeout a los 120 s). La bateria no lo
    # lanza - ninguna abre ventanas en el escritorio de la maquina -: mide la rama de TEST-041 con uno de consola
    MUDO = os.path.join(BASE, 'MudoTests')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'MudoTests', 'dir': MUDO})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    open(os.path.join(MUDO, 'MudoTests.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
        'program MudoTests;\n\n{$APPTYPE CONSOLE}\n\nbegin\n  ExitCode := 3;\nend.\n')
    r = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(MUDO, 'MudoTests.dproj'),
                                 'timeoutms': 120000}, 600)
    j = J(r)
    nota = j.get('noTestsNote') or ''
    check('D3 un programa que no escribe nada y sale con 3: fail, y TEST-041 lo dice sin mandar a un outputTail vacio',
          j.get('result') == 'fail' and j.get('exitCode') == 3 and not (j.get('outputTail') or '').strip()
          and nota.startswith('[TEST-041]') and 'outputTail' not in nota and 'CONSOLE_TESTRUNNER' in nota,
          {k: j.get(k) for k in ('result', 'exitCode', 'outputTail', 'noTestsNote')} or r[:400])

    # D4 lo que aconseja TEST-041, tal cual, en la plantilla SIN la consola del proyecto (la del asistente del IDE
    # no la lleva): CONSOLE_TESTRUNNER deja su APPTYPE CONSOLE y el runner es el de texto. Nunca se corre sin el
    escribe_pruebas('4', 'CheckEquals(2, 4 div 2);')
    r = srv.call('delphi_config', {'command': 'remove-property', 'project': DPROJ, 'name': 'DCC_ConsoleTarget',
                                   'platform': 'Win64'})
    assert mc.abre(r, 'SN_CFG_PROPERTY_QUITADA_FMT'), r
    r = srv.call('delphi_config', {'command': 'set-property', 'project': DPROJ, 'name': 'DCC_Define',
                                   'value': 'CONSOLE_TESTRUNNER;$(DCC_Define)', 'platform': 'Win64'})
    assert not mc.fallo(r), r
    r = corre()
    j = J(r)
    check('D4 con CONSOLE_TESTRUNNER (el consejo de TEST-041) el mismo proyecto cuenta sus 3',
          j.get('result') == 'pass' and j.get('total') == 3 and j.get('passed') == 3,
          {k: j.get(k) for k in ('result', 'total', 'passed', 'exitCode', 'noTestsNote')} or r[:400])

    # D5 un runner hecho a mano, en ROJO, que escribe "OK: 1 tests": no es DUnit y no pasa por el (revisor de la
    # 1.38: regresion contra la 1.37, salia VERDE). El resumen de DUnit solo cuenta si salio su primera linea
    MANO = os.path.join(BASE, 'ManoTests')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'ManoTests', 'dir': MANO})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    open(os.path.join(MANO, 'ManoTests.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
        "program ManoTests;\n\n{$APPTYPE CONSOLE}\n\nbegin\n  Writeln('PASS suma');\n"
        "  Writeln('FAIL resta: esperaba 3 y dio 4');\n  Writeln('OK: 1 tests');\n  Writeln('FAILED: 1 tests');\nend.\n")
    r = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(MANO, 'ManoTests.dproj'),
                                 'timeoutms': 120000}, 600)
    j = J(r)
    check('D5 un runner a mano en rojo que escribe "OK: 1 tests": ni verde ni DUnit',
          j.get('result') == 'fail' and (j.get('failed') or 0) >= 1 and 'dunit' not in str(j.get('framework')).lower(),
          {k: j.get(k) for k in ('framework', 'result', 'total', 'passed', 'failed', 'noTestsNote')} or r[:400])

    # D6 la plantilla de DUnit con otro nombre, y la misma unidad de pruebas (las 3 bien, de D4)
    OTRO = os.path.join(BASE, 'Comprueba')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Comprueba', 'dir': OTRO})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    open(os.path.join(OTRO, 'Comprueba.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
        PLANTILLA.replace('program CalcTests;', 'program Comprueba;')
        .replace("in 'UCalcPruebas.pas'", "in '..\\CalcTests\\UCalcPruebas.pas'"))
    r = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(OTRO, 'Comprueba.dproj'),
                                 'timeoutms': 120000}, 600)
    j = J(r)
    check('D6 un proyecto DUnit que no se llama test: lo es por lo que usa, y cuenta sus 3 (ROJO sin el arreglo: TEST-018)',
          j.get('result') == 'pass' and j.get('total') == 3 and j.get('passed') == 3,
          {k: j.get(k) for k in ('result', 'total', 'passed', 'error')} or r[:400])
    SUELTO = os.path.join(BASE, 'Comprobador')
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'Comprobador', 'dir': SUELTO})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
    r = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(SUELTO, 'Comprobador.dproj'),
                                 'timeoutms': 120000}, 600)
    check('D6 (guarda) una consola con otro nombre que no usa nada de DUnit: TEST-018, como siempre',
          mc.es(r, 'SR_TEST_NOTATEST_FMT'), r[:400])

    # D7 lo que no es el nombre de una unidad no se pega a una ruta
    RARAS = os.path.join(BASE, 'raras')
    for nombre, usa in (('BuenoTests', 'System.SysUtils'), ('Rara', '<x>'), ('Asoma', '..\\..\\rtl\\sys\\System')):
        d = os.path.join(RARAS, nombre)
        r = srv.call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': d})
        assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
        open(os.path.join(d, nombre + '.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
            'program %s;\n\n{$APPTYPE CONSOLE}\n\nuses\n  %s;\n\nbegin\nend.\n' % (nombre, usa))
    r = srv.call('delphi_test', {'command': 'discover', 'path': RARAS}, 120) or ''
    check('D7 un .dpr con una entrada del uses que no es un nombre: el discover de la raiz sigue listando el proyecto bueno',
          'BuenoTests' in r and not mc.fallo(r), r[:400])
    check('D7 ...y una entrada que sale de la carpeta de DUnit con ..\\ no hace de test a quien la escribe',
          'BuenoTests' in r and 'Asoma' not in r, r[:600])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('dunit 138')
