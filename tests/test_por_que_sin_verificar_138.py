"""1.38 (R2, R6): por que references deja algo sin verificar, y por que se niega el rename.

"unverified" no decia el motivo: ni que el motor no contesta nada ahi (un IFDEF que este build se salta), ni que la
unidad no la compila ningun proyecto, que es cuando el motor no resuelve casi nada (medido el 22-dic-2026: 6 de 6
simbolos de una unidad suelta sin renombrar, y el aviso LSP-021 solo lo daba delphi_definition).

  P1 una unidad SUELTA: references y rename llevan LSP-021 (ROJO en la 1.37)
  P2 en un proyecto, un uso en una rutina dentro de un IFDEF que no se compila: LSP-060, y no LSP-021 (ROJO: sin motivo)
  P3 (guarda) sin nada sin verificar: ninguna de las dos notas

Uso:  python tests/test_por_que_sin_verificar_138.py [ruta-a-DelphiLspMcp.exe]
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
    # ---- P4: un parametro senalado en la cabecera de su rutina (la corta de Hermes sobre la r4 de la 1.38)
    n = next(i for i, l in enumerate(LINEAS) if l.startswith('function Medio(') and i > LINEAS.index('implementation'))
    r = s.call('delphi_references', {'path': f, 'line': n, 'character': LINEAS[n].index('A: ')}, t=300)
    check('P4 el motor no resuelve un parametro en su cabecera: LSP-003 lo dice y manda al cuerpo (ROJO: "in a comment, on a reserved word")',
          mc.es(r, 'SR_REFS_NO_DEFINITION_FMT') and 'point at a use of it in the body' in r, r[:900])
    n = LINEAS.index('  Result := A div 2;')
    r = s.call('delphi_references', {'path': f, 'line': n, 'character': LINEAS[n].index('A div')}, t=300)
    j = mc.como_json(r) or {}
    sin = [h['text'].strip() for d in j.get('unverified') or [] for x in d['files'] for h in x['hits']]
    check('P4 ...y en el cuerpo contesta: sin verificar solo quedan cabeceras con un A (las dos suyas y las dos de Doble), y dice por que',
          len(mc.ficheros(j, 'confirmed', 'files')) == 1 and len(sin) == 4 and all('(A: Integer)' in x for x in sin)
          and 'in the header of its routine' in j.get('unresolvedNote', ''), (sin, r[:900]))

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
