"""1.38 (R2, R6): por que references deja algo sin verificar, y por que se niega el rename.

"unverified" no decia el motivo: ni que el motor no contesta nada ahi (un IFDEF que este build se salta), ni que la
unidad no la compila ningun proyecto, que es cuando el motor no resuelve casi nada (medido el 22-dic-2026: 6 de 6
simbolos de una unidad suelta sin renombrar, y el aviso LSP-021 solo lo daba delphi_definition).

  P1 una unidad SUELTA: references y rename llevan LSP-021 (ROJO en la 1.37)
  P2 en un proyecto, un uso en una rutina dentro de un IFDEF que no se compila: LSP-060, y no LSP-021 (ROJO: sin motivo)
  P3 (guarda) sin nada sin verificar: ninguna de las dos notas

Uso:  python tests/python/test_por_que_sin_verificar_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('por_que_138')
JAIL = os.path.join(BASE, 'jail')
D = os.path.join(JAIL, 'P')
os.makedirs(os.path.join(JAIL, 'suelta'))
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='porque-138', t=300)
UNIDAD = '''unit %s;
interface
type
  TCosa = class
    FNum: Integer;
    procedure Pon;
  end;
function Doble(A: Integer): Integer;
function Medio(A: Integer): Integer;
implementation
function Doble(A: Integer): Integer;
begin
  Result := A * 2;
end;
function Medio(A: Integer): Integer;
begin
  Result := A div 2;
end;
procedure TCosa.Pon;
begin
  FNum := Doble(Medio(3));
end;
{$IFDEF ESTO_NO_ESTA}
procedure NoSeCompila;
begin
  Doble(4);
end;
{$ENDIF}
end.
'''
LINEAS = UNIDAD.split('\n')


def en(f, texto, nombre):
    n = next(i for i, l in enumerate(LINEAS) if texto in l)
    return {'path': f, 'line': n, 'character': LINEAS[n].index(nombre) + 1}


try:
    suelta = os.path.join(JAIL, 'suelta', 'USola.pas')
    mc.escribe_bytes(suelta, (UNIDAD % 'USola').replace('\n', '\r\n').encode())
    r = [s.call('delphi_references', en(suelta, *x), t=200) for x in (('function Doble', 'Doble'), ('TCosa = class', 'TCosa'))]
    sin = [x for x in r if mc.es(x, 'SR_REFS_NO_DEFINITION_FMT') or (mc.como_json(x) or {}).get('unverified')]
    check('P1 (fixture) en una unidad suelta el motor deja algo sin resolver', len(sin) > 0, [x[:300] for x in r])
    check('P1 references dice que ningun proyecto la compila: LSP-021 (ROJO en la 1.37)', all(mc.es(x, 'SN_LSP_NO_SETTINGS_WARNING') for x in sin),
          [x[-500:] for x in sin])
    r = s.call('delphi_rename_symbol', dict(en(suelta, 'function Doble', 'Doble'), newname='Duplo'), t=200)
    check('P1 ...y el rename negado tambien (ROJO)', mc.como_json(r).get('applicable') is False and mc.es(r, 'SN_LSP_NO_SETTINGS_WARNING'), r[:700])

    s.call('delphi_create', {'kind': 'project-console', 'name': 'PM', 'dir': D}, t=120)
    f = os.path.join(D, 'UDentro.pas')
    mc.escribe_bytes(f, (UNIDAD % 'UDentro').replace('\n', '\r\n').encode())
    s.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(D, 'PM.dproj'), 'path': 'UDentro.pas'}, t=60)
    r = s.call('delphi_references', en(f, 'function Doble', 'Doble'), t=300)
    j = mc.como_json(r) or {}
    n = [h['line'] for d in j.get('unverified') or [] for x in d['files'] for h in x['hits']]
    nota = j.get('unresolvedNote', '')
    check('P2 un uso en un IFDEF que no se compila: sin verificar, con LSP-060 y cuantos (ROJO)',
          n == [LINEAS.index('  Doble(4);') + 1] and mc.es(nota, 'SN_REFS_SIN_RESOLVER_FMT') and ' 1 of ' in nota and
          not mc.es(nota, 'SN_LSP_NO_SETTINGS_WARNING'), (n, nota, r[:300]))
    r = s.call('delphi_rename_symbol', dict(en(f, 'function Doble', 'Doble'), newname='Duplo'), t=300)
    check('P2 ...y el rename negado lo dice con su RENAME-018', mc.es(r, 'SR_RENAME_UNVERIFIED_FMT') and mc.es(r, 'SN_REFS_SIN_RESOLVER_FMT') and not mc.es(r, 'SN_LSP_NO_SETTINGS_WARNING'), r[:700])
    r = s.call('delphi_references', en(f, 'function Medio', 'Medio'), t=300)
    j = mc.como_json(r) or {}
    check('P3 (guarda) sin nada sin verificar, ninguna nota', j.get('unverified') == [] and 'unresolvedNote' not in j, r[:400])
    # ---- P4: un parametro senalado en la cabecera de su rutina (la corta de Hermes sobre la r4 de la 1.38): desde su
    # implementacion, desde su declaracion y desde un uso, la misma respuesta: las dos cabeceras y el uso
    medio = [i for i, l in enumerate(LINEAS) if l.startswith('function Medio(')]
    esperado = [LINEAS[medio[0]].strip(), LINEAS[medio[1]].strip(), 'Result := A div 2;']
    def del_parametro(n, c):
        j = mc.como_json(s.call('delphi_references', {'path': f, 'line': n, 'character': c}, t=300)) or {}
        return j, [h['text'].strip() for d in j.get('confirmed') or [] for x in d['files'] for h in x['hits']]
    for donde, n, c in (('su implementacion', medio[1], LINEAS[medio[1]].index('A: ')),
                        ('su declaracion', medio[0], LINEAS[medio[0]].index('A: ')),
                        ('un uso', LINEAS.index('  Result := A div 2;'), LINEAS[LINEAS.index('  Result := A div 2;')].index('A div'))):
        j, conf = del_parametro(n, c)
        check('P4 references de un parametro desde %s: las dos cabeceras y su uso (ROJO: LSP-003, o la declaracion "otra")' % donde,
              conf == esperado and j.get('unverified') == [], (conf, str(j)[:900]))
    otros = sorted(h['text'].strip() for d in j.get('rejected') or [] for x in d['files'] for h in x['hits'] if h['text'].strip().startswith('function '))
    check('P4 ...y las cabeceras de otra rutina con un A son su parametro, no este', len(otros) == 2 and all(x.startswith('function Doble(A') for x in otros), otros)
    # (hasta la r13 de la 1.38 era un limite apuntado: RENAME-017 por la cabecera de la implementacion de la OTRA
    # rutina, que el motor resuelve a si misma y de la que el compilador no apunta nada. Sus usos, que el compilador
    # da por otro simbolo, dicen que ahi se declara ese otro)
    r = s.call('delphi_rename_symbol', {'path': f, 'line': medio[0], 'character': LINEAS[medio[0]].index('A: '), 'newname': 'Cuanto', 'mode': 'apply'}, t=300)
    j = mc.como_json(r) or {}
    hoy = mc.lee(f)
    check('P4c renombrar un parametro que otra rutina del proyecto tambien tiene: cambia el suyo (dos cabeceras y su uso), el de la otra se queda, y compila (ROJO en la r13: RENAME-017)',
          j.get('applied') is True and hoy.count('function Medio(Cuanto: Integer)') == 2 and 'Result := Cuanto div 2;' in hoy
          and hoy.count('function Doble(A: Integer)') == 2 and 'Result := A * 2;' in hoy and mc.build_ok(s.call, os.path.join(D, 'PM.dproj'))[0], r[:900])
    u = os.path.join(D, 'UUnico.pas')
    mc.escribe_bytes(u, b'unit UUnico;\r\ninterface\r\nfunction Triple(Cantidad: Integer): Integer;\r\nimplementation\r\nfunction Triple(Cantidad: Integer): Integer;\r\nbegin\r\n  Result := Cantidad * 3;\r\nend;\r\nend.\r\n')
    s.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(D, 'PM.dproj'), 'path': 'UUnico.pas'}, t=60)
    r = s.call('delphi_rename_symbol', {'path': u, 'line': 2, 'character': 16, 'newname': 'Veces', 'mode': 'apply'}, t=300)
    j = mc.como_json(r) or {}
    hoy = mc.lee(u)
    check('P4c ...y uno con un nombre suyo, desde su declaracion: las dos cabeceras y el uso, y compila (ROJO: LSP-003, no se podia)',
          j.get('applied') is True and hoy.count('function Triple(Veces: Integer): Integer;') == 2 and 'Result := Veces * 3;' in hoy
          and mc.build_ok(s.call, os.path.join(D, 'PM.dproj'))[0], r[:900])
    # ---- P4b: el campo privado de una clase y el parametro de un metodo suyo con su nombre (Haiku sobre la r5 de la 1.38)
    g = os.path.join(D, 'UPriv.pas')
    PRIV = 'unit UPriv;\ninterface\ntype\n  TP = class\n  private\n    Nivel: Integer;\n  public\n    function Calc(Nivel: Integer): Integer;\n  end;\nimplementation\nfunction TP.Calc(Nivel: Integer): Integer;\nbegin\n  Result := Nivel * 2;\nend;\nend.\n'
    mc.escribe_bytes(g, PRIV.replace('\n', '\r\n').encode())
    s.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(D, 'PM.dproj'), 'path': 'UPriv.pas'}, t=60)
    LP = PRIV.split('\n')
    r = s.call('delphi_references', {'path': g, 'line': 5, 'character': 4}, t=300)
    j = mc.como_json(r) or {}
    conf = [h['text'].strip() for d in j.get('confirmed') or [] for x in d['files'] for h in x['hits']]
    check('P4b references del campo: solo su declaracion; las cabeceras con su parametro, aparte (ROJO: "confirmed" las dos cabeceras)',
          conf == ['Nivel: Integer;'], (conf, r[:1200]))
    d = mc.como_json(s.call('delphi_definition', {'path': g, 'line': 10, 'character': LP[10].index('Nivel')}, t=120)) or {}
    check('P4b ...y delphi_definition del parametro en su cabecera es ella, no el campo (ROJO: la linea del campo)', d.get('line') == 11, d)

    # ---- P5: diagnostics de una unidad que su "project" ni lista ni busca (el completo de Hermes sobre la r4 de la 1.38)
    for c in ('libre', 'buscada'):
        os.makedirs(os.path.join(D, c))
        mc.escribe_bytes(os.path.join(D, c, 'U%s.pas' % c), ('unit U%s;\r\ninterface\r\nimplementation\r\nend.\r\n' % c).encode())
    s.call('delphi_config', {'command': 'add-searchpath', 'project': os.path.join(D, 'PM.dproj'), 'path': 'buscada'}, t=60)
    jl, jb, jd = [mc.como_json(s.call('delphi_diagnostics', {'path': x}, t=200)) or {} for x in
                  (os.path.join(D, 'libre', 'Ulibre.pas'), os.path.join(D, 'buscada', 'Ubuscada.pas'), f)]
    check('P5 una unidad suelta bajo un proyecto: dice con cual se juzgo y que solo es el mas cercano (ROJO: sin decirlo)',
          'PM.dproj' in str(jl.get('project')) and mc.es(jl.get('projectNote', ''), 'SN_DIAG_PROYECTO_CERCANO'), jl)
    check('P5 (guarda) la que lista, y la que busca por su carpeta: sin nota', all('PM.dproj' in str(x.get('project')) and 'projectNote' not in x
          for x in (jb, jd)), (jb, jd))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.38: por que algo queda sin verificar')
