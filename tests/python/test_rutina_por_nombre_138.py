"""1.38 (R7): una rutina se lee por su nombre, y delphi_search dice en que rutina cae cada acierto.

Un agente sabe el nombre de lo que quiere leer, no sus lineas: lo pedia a ojo con fromline/toline, o acababa en awk
(informe de campo del 22-dic-2026: "delphi_symbols da el inicio y no el fin").

  L1 delphi_read routine=TCaso.Guarda: la rutina entera, de su cabecera a su end, y nada mas (ROJO en la 1.37: SYS-015)
  L2 ...y como lo escriba quien pide: Guarda a secas, con la palabra delante, con su cabecera, en minusculas
  L3 un metodo de una clase generica, con <T> y sin el; y uno de una clase anidada
  L4 un nombre de varias (dos clases, una sobrecarga): cada una con sus lineas, y nada leido; con su clase, la suya
  L5 un nombre mal escrito: el que se le parece; uno que solo se declara (abstract): no se inventa un cuerpo
  L6 con fromline, tail o limit: se dice; un .md: se dice; symbol= y method= valen
  L7 una de mas de 400 lineas: se corta y dice el tramo que falta, que se lee
  L8 con IFDEF: dos cabeceras con un cuerpo comun, un begin en cada rama, y una rutina entera en la que no se compila; las
     de detras, en su sitio (revisor de la 1.38: en Vcl.Forms se perdian 629)
  L9 un .inc sin cabecera; una anidada en otra: dice su linea y en cual esta; una que solo se declara: su linea
  L10 una global que se llama como un metodo (dirigido de Hermes de la 1.38): se lee la global y se dicen los otros, con sus
     lineas (ROJO: no los decia); con su clase, el metodo, sin nota
  L11 tras una directiva partida en varias lineas, cada rutina sigue en SU linea (revisor de la 1.38: se leia OTRA; en
     System.pas, 217 lineas en la rutina de al lado)
  L12 una rutina de la rama que no se compila con una directiva DENTRO: entera (ROJO: cortada en la directiva y dada por
     entera); y las que van detras de una con el cuerpo repartido en ramas (ROJO con la primera forma del arreglo: se
     perdian cuatro de System.SysUtils)
  L14 formas que compilan y descuadraban el corte: una palabra de bloque tras un punto (Obj.Begin, Range.Case, por
     OLE) y un record declarado dentro del cuerpo (en un metodo anonimo, en un var en linea). ROJO: la rutina salia
     hasta el end. de la unidad, o cortada en el end del record, y la de detras no se encontraba
  L13 READ-016 con mas cabeceras de ese nombre de las que caben: primero la escrita con la clase pedida, y dice cuantas
     deja fuera (revisor de la 1.38: TSemaphore.WaitFor en System.SyncObjs daba las diez primeras, y la suya es otra)
  S5 lo que routine= NO mira se dice (revisor de la 1.38: 3 aciertos de 5 y ni una nota): una anidada en otra rutina y
     media rama de un IFDEF sin delimitar, con su fichero y su linea (SEARCH-013); dos cabeceras con un cuerpo comun, no
  S1 search: in en cada acierto que cae en una rutina, y ninguno en la interfaz, entre dos ni en un .dfm
  S2 search routine=: solo dentro de la rutina, en un fichero y en una carpeta
  S3 search routine= de una que no esta: SEARCH-012 y no un "total 0" a secas
  S4 search routine= de una global que se llama como un metodo: los aciertos de las dos (ROJO: solo los de la global)

Uso:  python tests/python/test_rutina_por_nombre_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('rutina_por_nombre_138')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
F = os.path.join(JAIL, 'UCaso.pas')
UNIDAD = '''unit UCaso;
interface
type
  TBase = class
    procedure SinCuerpo; virtual; abstract;
  end;
  TCaso = class(TBase)
  type
    TDentro = class
      procedure Mira;
    end;
  public
    procedure Guarda(A: Integer); // Total de aqui
    procedure Pon(A: Integer); overload;
    procedure Pon(const A: string); overload;
  end;
  TOtro = class
    procedure Pinta;
    function Guarda: Integer;
  end;
  TLista<T> = class
    procedure Anade(const A: T);
  end;
procedure Suelta;
implementation
{ Total, fuera de todo }
procedure TCaso.TDentro.Mira;
begin
end;
procedure TCaso.Guarda(A: Integer);
var
  Total: Integer;
  function Doble(X: Integer): Integer;
  begin
    Result := X * 2; // Total anidada
  end;
begin
  Total := Doble(A); // cuesta 3 { end; }
  if Total > 0 then
  begin
    Total := 0;
  end;
end;
// Total entre dos
procedure TCaso.Pon(A: Integer);
begin
end;
procedure TCaso.Pon(const A: string);
begin
end;
procedure TOtro.Pinta;
begin
end;
function TOtro.Guarda: Integer;
begin
  var Total := 1;
  Result := Total;
end;
procedure TLista<T>.Anade(const A: T);
begin
end;
procedure Suelta;
begin
%s
end;
end.
''' % '\n'.join('  Writeln(%d);' % i for i in range(500))
LINEAS = UNIDAD.split('\n')
mc.escribe_bytes(F, UNIDAD.replace('\n', '\r\n').encode())
mc.escribe_bytes(os.path.join(JAIL, 'UOtra.pas'), b'unit UOtra;\r\ninterface\r\nimplementation\r\nprocedure Nada;\r\n'
                 b'begin\r\n  // Total\r\nend;\r\nend.\r\n')
mc.escribe_bytes(os.path.join(JAIL, 'F.dfm'), b"object F: TF\r\n  Caption = 'Total'\r\nend\r\n")
mc.escribe_bytes(os.path.join(JAIL, 'nota.md'), b'# Total\r\n')
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='rutina-138', t=120)


def lee(**k):
    return s.call('delphi_read', dict({'path': F}, **k), t=60)


def tramo(r):
    n = [int(x) for x in re.findall(r'(?m)^\s*(\d+)\|', r)]
    return (n[0], n[-1], len(n)) if n else None


def de(cabecera, fin='end;', n=0):
    """El tramo (1-based) de la rutina de esa cabecera en el implementation: hasta su 'end;' sin sangrar."""
    i = [k for k, l in enumerate(LINEAS) if l == cabecera][-1]
    j = next(k for k in range(i, len(LINEAS)) if LINEAS[k] == fin)
    return i + 1, j + 1, j - i + 1


def busca(**k):
    r = s.call('delphi_search', dict({'root': F, 'query': 'Total'}, **k), t=60)
    j = mc.como_json(r) or {}
    return [(h['line'], h.get('in')) for d in j.get('folders') or [] for f in d['files'] for h in f['hits']], j, r


try:
    GUARDA = de('procedure TCaso.Guarda(A: Integer);')
    r = lee(routine='TCaso.Guarda')
    check('L1 routine=TCaso.Guarda: de su cabecera a su end, con la anidada dentro (ROJO en la 1.37)',
          tramo(r) == GUARDA and 'procedure TCaso.Guarda(A: Integer);' in r, (tramo(r), GUARDA, r[:300]))
    for n in ('tcaso.guarda', 'procedure TCaso.Guarda', 'TCaso.Guarda(A: Integer)', 'procedure TCaso.Guarda(A: Integer);'):
        check('L2 ...escrito %r' % n, tramo(lee(routine=n)) == GUARDA, lee(routine=n)[:200])
    check('L2 ...y Pinta a secas, que solo es de una clase', tramo(lee(routine='Pinta')) == de('procedure TOtro.Pinta;'),
          lee(routine='Pinta')[:300])
    A = de('procedure TLista<T>.Anade(const A: T);')
    check('L3 la de una clase generica, con <T> y sin el', tramo(lee(routine='TLista<T>.Anade')) == A and
          tramo(lee(routine='TLista.Anade')) == A, lee(routine='TLista<T>.Anade')[:300])
    M = de('procedure TCaso.TDentro.Mira;')
    check('L3 ...y la de una clase anidada, entera y por su final', tramo(lee(routine='TCaso.TDentro.Mira')) == M and
          tramo(lee(routine='TDentro.Mira')) == M, lee(routine='TDentro.Mira')[:300])
    r = lee(routine='Guarda')
    O = de('function TOtro.Guarda: Integer;')
    check('L4 un nombre de dos clases: las dos con sus lineas, y nada leido', mc.es(r, 'SR_READ_RUTINA_VARIAS_FMT') and tramo(r) is None and
          'TCaso.Guarda (lines %d-%d)' % GUARDA[:2] in r and 'TOtro.Guarda (lines %d-%d)' % O[:2] in r
          and bool(re.search(mc.patron_de_formato('SF_READ_VARIAS_POR_SU_CLASE'), r)), r[:500])
    check('L4 ...y con su clase, la suya', tramo(lee(routine='TOtro.Guarda')) == O, lee(routine='TOtro.Guarda')[:200])
    r = lee(routine='TCaso.Pon')
    check('L4 una sobrecarga: las dos, y sus lineas sirven', mc.es(r, 'SR_READ_RUTINA_VARIAS_FMT') and r.count('TCaso.Pon (lines') == 2, r[:400])
    # (ROJO en la r14: aconsejaba "Send the name with its class", y con su clase daba el mismo READ-017)
    check('L4 ...y no manda poner la clase, que ya va y no las separa: dice que son sobrecargas y que se leen por sus lineas',
          bool(re.search(mc.patron_de_formato('SF_READ_VARIAS_SOBRECARGAS'), r))
          and not re.search(mc.patron_de_formato('SF_READ_VARIAS_POR_SU_CLASE'), r), r[:400])
    r = lee(routine='TCaso.Gurda')
    check('L5 mal escrito: dice el que se le parece', mc.es(r, 'SR_READ_RUTINA_NO_ESTA_FMT') and 'Is it TCaso.Guarda?' in r, r[:300])
    r = lee(routine='SinCuerpo')
    check('L5 uno que solo se declara: no lo inventa', mc.es(r, 'SR_READ_RUTINA_NO_ESTA_FMT') and tramo(r) is None, r[:300])
    for k in ({'fromline': 3}, {'toline': 3}, {'limit': 3}, {'tail': 3}):
        r = lee(routine='Guarda', **k)
        check('L6 con %s: no se combina, y se dice' % list(k)[0], mc.es(r, 'SR_READ_RUTINA_SOLA') and tramo(r) is None, r[:200])
    r = s.call('delphi_read', {'path': os.path.join(JAIL, 'nota.md'), 'routine': 'X'}, t=60)
    check('L6 un .md no tiene rutinas', mc.es(r, 'SR_READ_RUTINA_NO_ES_PASCAL_FMT'), r[:200])
    check('L6 symbol= y method= valen', tramo(lee(symbol='TCaso.Guarda')) == GUARDA and
          tramo(lee(method='TCaso.Guarda')) == GUARDA, lee(symbol='TCaso.Guarda')[:200])
    S = de('procedure Suelta;')
    r = lee(routine='Suelta')
    m = re.search(r'\[READ-018\].*fromline=(\d+) and toline=(\d+)', r)
    check('L7 una de %d lineas: 400 y el tramo que falta' % S[2], tramo(r) == (S[0], S[0] + 399, 400) and bool(m) and
          int(m.group(2)) == S[1], (tramo(r), S, r[-200:]))
    if m:
        r = lee(fromline=int(m.group(1)), toline=int(m.group(2)))
        check('L7 ...que se lee, hasta su end', tramo(r) == (S[0] + 400, S[1], S[2] - 400), tramo(r))
    ifd = ['unit UIf;', 'interface', 'procedure Cab(A: Integer);', 'implementation',
           # dos variables de tipo rutina con su convencion: la segunda se tomaba por una rutina que no acababa nunca
           'var P: function(A: Integer): Integer; stdcall; Q: procedure(B: Boolean); cdecl;', '{$IFDEF RARO}', 'procedure Cab(A: string);',
           '{$ELSE}', 'procedure Cab(A: Integer);', '{$ENDIF}', 'begin', '  // aguja 1', 'end;', 'procedure Rama;',
           '{$IFDEF RARO}', 'begin', '  // aguja 2', '{$ELSE}', 'begin', '  // aguja 3', '{$ENDIF}', 'end;',
           '{$IFDEF RARO}', 'procedure Oculta;', 'begin', '  // aguja 4', 'end;', '{$ENDIF}', 'procedure Ultima;', 'begin',
           '  // aguja 5', 'end;', 'end.']
    fi = os.path.join(JAIL, 'UIf.pas')
    mc.escribe_bytes(fi, '\r\n'.join(ifd).encode())

    def en_if(n):
        r = s.call('delphi_read', {'path': fi, 'routine': n}, t=60)
        return tramo(r), r
    check('L8 una cabecera en cada rama y el cuerpo comun: la de la rama que se lee, hasta su end', en_if('Cab')[0] == (9, 13, 5), en_if('Cab'))
    check('L8 un begin en cada rama', en_if('Rama')[0] == (14, 22, 9), en_if('Rama'))
    check('L8 una rutina entera en la otra rama', en_if('Oculta')[0] == (24, 27, 4), en_if('Oculta'))
    check('L8 ...y la de detras, en su sitio', en_if('Ultima')[0] == (29, 32, 4), en_if('Ultima'))
    h, j, r = busca(root=fi, query='aguja')
    check('L8 search: cada acierto con la suya', [x[1] for x in h] == ['Cab', 'Rama', 'Rama', 'Oculta', 'Ultima'], h)
    fc = os.path.join(JAIL, 'trozo.inc')
    mc.escribe_bytes(fc, b'// un trozo\r\nprocedure DeInc;\r\nbegin\r\n  Beep;\r\nend;\r\n')
    r = s.call('delphi_read', {'path': fc, 'routine': 'DeInc'}, t=60)
    check('L9 un .inc, que no tiene unit', tramo(r) == (2, 5, 4), r[:300])
    r = lee(routine='Doble')
    n = LINEAS.index('  function Doble(X: Integer): Integer;') + 1
    check('L9 una anidada: su linea y la de fuera', mc.es(r, 'SR_READ_RUTINA_NO_ESTA_FMT') and
          '%d (inside TCaso.Guarda)' % n in r and tramo(r) is None, r[:400])
    r = lee(routine='SinCuerpo')
    check('L9 una que solo se declara: la linea de su declaracion', 'at line %d:' % (LINEAS.index(
        '    procedure SinCuerpo; virtual; abstract;') + 1) in r, r[:400])
    check('(guarda) sin routine, como siempre', tramo(lee(fromline=2, toline=4)) == (2, 4, 3), lee(fromline=2, toline=4)[:200])

    def otra(nombre, lineas):
        p = os.path.join(JAIL, nombre)
        mc.escribe_bytes(p, '\r\n'.join(lineas).encode())
        return p

    def en(p, n):
        return tramo(s.call('delphi_read', {'path': p, 'routine': n}, t=60))

    def aciertos(p, q):
        return [x[1] for x in busca(root=p, query=q)[0]]
    fm = otra('UMul.pas', ['unit UMul;', '', 'interface', '', '{$IF Defined(ANDROID) or', '     Defined(IOS) or', '     Defined(MACOS) or',
                           '     Defined(LINUX) or', '     Defined(MSWINDOWS)}', 'const', '  X = 1;', '{$ENDIF}', '', 'implementation', '',
                           'procedure Lee;', 'begin', "  Writeln('lee');", 'end;', '', 'procedure BorraTodo;', 'begin',
                           "  Writeln('borra');", 'end;', '', 'end.'])
    check('L11 tras una directiva de cinco lineas: cada rutina en su linea', en(fm, 'Lee') == (16, 19, 4) and
          en(fm, 'BorraTodo') == (21, 24, 4), (en(fm, 'Lee'), en(fm, 'BorraTodo')))
    check('L11 ...y cada acierto, en la suya', aciertos(fm, 'Writeln') == ['Lee', 'BorraTodo'], aciertos(fm, 'Writeln'))
    fa = otra('UAnd.pas', ['unit UAnd;', 'interface', 'implementation', '{$IFDEF ANDROID}', 'procedure Pide(const A: string);', 'begin',
                           "  if A = '' then", '    Exit;', '  {$IFDEF DEBUG}', "  Writeln('pide');", '  {$ENDIF}',
                           "  Writeln('concede');", 'end;', '{$ENDIF}', 'procedure Otra;', 'begin', "  Writeln('otra');", 'end;', 'end.'])
    check('L12 una de la otra rama con una directiva dentro: entera, hasta su end', en(fa, 'Pide') == (5, 13, 9), en(fa, 'Pide'))
    check('L12 ...y sus aciertos, todos suyos', aciertos(fa, 'Writeln') == ['Pide', 'Pide', 'Otra'], aciertos(fa, 'Writeln'))
    fp = otra('UPos.pas', ['unit UPos;', 'interface', 'implementation', '{$IFDEF POSIX}', 'function Nombre: string;',
                           '{$IF defined(USE_LIBICU)}', 'begin', "  Result := 'icu';", 'end;', '{$ELSEIF defined(MACOS)}', 'begin',
                           "  Result := 'mac';", 'end;', '{$ENDIF}', '', 'function Despues: Integer;', 'begin', '  Result := 1;',
                           'end;', '{$ENDIF POSIX}', 'procedure Activa;', 'begin', 'end;', 'end.'])
    check('L12 la de detras de una con el cuerpo repartido en ramas, en la otra rama: sale, y en su sitio',
          en(fp, 'Despues') == (16, 19, 4) and en(fp, 'Activa') == (21, 23, 3), (en(fp, 'Despues'), en(fp, 'Activa')))
    check('L12 ...y el acierto de dentro es suyo', aciertos(fp, 'Result := 1') == ['Despues'], aciertos(fp, 'Result := 1'))

    h, j, r = busca()
    n = [i + 1 for i, l in enumerate(LINEAS) if 'Total' in l]
    esperado = [(x, 'TCaso.Guarda' if GUARDA[0] <= x <= GUARDA[1] else 'TOtro.Guarda' if O[0] <= x <= O[1] else None) for x in n]
    check('S1 search: in en cada acierto de una rutina y en ninguno de fuera (ROJO en la 1.37: sin in)', h == esperado and
          [x[1] for x in h].count('TCaso.Guarda') > 1 and None in [x[1] for x in h], (h, esperado))
    h, j, r = busca(root=JAIL, pattern='*.dfm;*.md')
    check('S1 (guarda) en un .dfm y en un .md, sin in', [x[1] for x in h] == [None, None], r[:300])
    h, j, r = busca(routine='TCaso.Guarda')
    check('S2 search routine= en un fichero: solo los de dentro', [x[0] for x in h] ==
          [x for x in n if GUARDA[0] <= x <= GUARDA[1]] and j.get('total') == len(h), (h, r[:200]))
    h, j, r = busca(root=JAIL, routine='Guarda')
    check('S2 ...en una carpeta y por el nombre a secas: los de las dos clases',
          [x[0] for x in h] == [x for x in n if GUARDA[0] <= x <= GUARDA[1] or O[0] <= x <= O[1]], (h, r[:200]))
    h, j, r = busca(routine='TCaso.Guarda', query=r'^\s*Total\s*:=', regex=True)
    check('S2 ...y con una expresion', len(h) == 2, (h, r[:300]))
    for n in ('procedure TCaso.Guarda;', 'TCaso.Guarda(A: Integer)', 'tcaso.guarda'):
        h2, j, r = busca(root=JAIL, routine=n)
        check('S2 ...escrito %r, como en delphi_read' % n, len(h2) == len([x for x in range(GUARDA[0], GUARDA[1] + 1) if 'Total' in LINEAS[x - 1]]), (h2, r[:300]))
    h, j, r = busca(root=JAIL, routine='NoEsta')
    check('S3 una que no esta en ninguno: SEARCH-012', h == [] and mc.es(str(j.get('routineNote')), 'SN_SEARCH_RUTINA_NO_ESTA_FMT'), r[:400])
    h, j, r = busca(routine='TCaso.Guarda', query='nadaQueVer')
    check('S3 (guarda) la rutina esta y el texto no: total 0 sin esa nota', j.get('total') == 0 and h == []
          and 'routineNote' not in j, r[:300])

    # L10 y S4
    G = os.path.join(JAIL, 'UGlobal.pas')
    LG = ['unit UGlobal;', 'interface', 'type', '  TFicha = class', '    procedure Limpiar;', '  end;', 'procedure Limpiar;', 'implementation',
          'procedure TFicha.Limpiar;', 'begin', '  // aguja de la clase', 'end;', 'procedure Limpiar;', 'begin', '  // aguja global', 'end;', 'end.']
    mc.escribe_bytes(G, '\r\n'.join(LG + ['']).encode())
    r = lee(path=G, routine='Limpiar')
    check('L10 la global, y el metodo que se llama igual, dicho con sus lineas (ROJO)', tramo(r) == (13, 16, 4)
          and mc.es(r, 'SN_READ_RUTINA_OTRAS_FMT') and 'TFicha.Limpiar (lines 9-12)' in r, r[:500])
    r = lee(path=G, routine='TFicha.Limpiar')
    check('L10 ...y con su clase, el metodo, sin esa nota', tramo(r) == (9, 12, 4) and mc.no_es(r, 'SN_READ_RUTINA_OTRAS_FMT'), r[:400])
    r = lee(routine='Suelta')
    check('L10 (guarda) una global sin otra de su nombre, sin la nota', tramo(r) is not None and mc.no_es(r, 'SN_READ_RUTINA_OTRAS_FMT'), r[:300])
    h, j, r = busca(root=G, routine='Limpiar', query='aguja')
    check('S4 search routine=Limpiar: en la global y en el metodo, cada uno con su in (ROJO)',
          h == [(11, 'TFicha.Limpiar'), (15, 'Limpiar')], (h, r[:400]))

    # S5: lo que routine= no mira, dicho
    D9 = os.path.join(JAIL, 'b9')
    os.makedirs(D9)

    def u9(nombre, cuerpo):
        mc.escribe_bytes(os.path.join(D9, nombre + '.pas'), '\r\n'.join(
            ['unit %s;' % nombre, 'interface', 'type', '  TFoo = class', '    procedure Apunta;', '    procedure Otra;', '  end;',
             'implementation'] + cuerpo + ['end.', '']).encode())
    u9('UA', ['procedure TFoo.Apunta;', 'begin', '  // aguja9 A', 'end;', 'procedure TFoo.Otra;', 'begin', 'end;'])
    u9('UB', ['procedure TFoo.Otra;', '  procedure Apunta;', '  begin', '    // aguja9 B anidada', '  end;', 'begin', '  Apunta;', 'end;'])
    u9('UD', ['{$IFDEF ANDROID}', 'procedure TFoo.Apunta;', 'begin', '  // aguja9 D android', '{$ELSE}', 'procedure TFoo.Apunta;', 'begin',
              '  // aguja9 D win', '{$ENDIF}', 'end;'])
    u9('UF', ['{$IFDEF ANDROID}', 'procedure TFoo.Apunta(A: Integer);', '{$ELSE}', 'procedure TFoo.Apunta;', '{$ENDIF}', 'begin',
              '  // aguja9 F comun', 'end;'])
    h, j, r = busca(root=D9, routine='Apunta', query='aguja9')
    nota = str(j.get('notSearchedNote'))
    check('S5 una anidada en otra y media rama sin delimitar: dichas, con su fichero y su linea (ROJO: 3 aciertos y ni una nota)',
          len(h) == 3 and mc.es(nota, 'SN_SEARCH_RUTINA_SIN_MIRAR_FMT') and nota.startswith('[SEARCH-013] 2 file') and
          'UB.pas:10 (inside TFoo.Otra)' in nota and 'UD.pas:10' in nota, r[:800])
    check('S5 ...y dos cabeceras, una por rama, con un cuerpo comun, no: ese cuerpo se miro',
          nota.count('.pas:') == 2 and 'UF.pas' not in nota and 'UA.pas' not in nota, nota)
    h, j, r = busca(root=D9, routine='TFoo.Apunta', query='aguja9')
    nota = str(j.get('notSearchedNote'))
    check('S5 ...pedida con su clase: la de la media rama si, y la anidada, que no es de esa clase, no',
          'UD.pas:10' in nota and 'UB.pas' not in nota, r[:800])
    h, j, r = busca(root=D9, routine='Otra', query='aguja9')
    check('S5 (guarda) sin ninguna que no se mire, sin la nota', len(h) == 1 and 'notSearchedNote' not in j, r[:400])
    # ...y la media rama de una rutina GLOBAL, que no lleva clase: tambien se dice (rev8 de la 1.38: ROJO contra
    # d2cf0e4f - solo se decia la que iba con su clase); su declaracion del interface, que no tiene cuerpo, no
    DG = os.path.join(JAIL, 'b9g')
    os.makedirs(DG)
    mc.escribe_bytes(os.path.join(DG, 'UG.pas'), '\r\n'.join(
        ['unit UG;', 'interface', 'procedure Apunta;', 'implementation', '{$IFDEF ANDROID}', 'procedure Apunta;', 'begin',
         '  // aguja9 G android', '{$ELSE}', 'procedure Apunta;', 'begin', '  // aguja9 G win', '{$ENDIF}', 'end;', 'end.', '']).encode())
    h, j, r = busca(root=DG, routine='Apunta', query='aguja9')
    nota = str(j.get('notSearchedNote'))
    check('S5 la media rama de una rutina global: dicha, con su linea, y la declaracion del interface no',
          len(h) == 1 and mc.es(nota, 'SN_SEARCH_RUTINA_SIN_MIRAR_FMT') and 'UG.pas:6' in nota and nota.count('.pas:') == 1, r[:800])
    # ...y de una simple DECLARACION de detras del implementation, no: no hay cuerpo que mirar (rev11 de la 1.38: ROJO
    # contra 96523b8a - se decia de estas cuatro, por un "begin" o un "asm" que eran trozo de otro nombre)
    CUERPO = ['procedure TCosa.Apunta;', 'begin', '  // aguja9 C', 'end;']
    CLASE = ['type', '  TCosa = class', '    procedure Apunta;', '    %s', '  end;']
    for n, (que, nombre, lineas) in enumerate((
            ('un metodo de una clase del implementation, delante de BeginUpdate', 'UC1.pas',
             ['unit UC1;', 'interface', 'implementation'] + CLASE + CUERPO + ['procedure TCosa.BeginUpdate;', 'begin', 'end;', 'end.', '']),
            ('...delante de HasMore', 'UC2.pas',
             ['unit UC2;', 'interface', 'implementation'] + CLASE + CUERPO + ['function TCosa.HasMore: Boolean;', 'begin', 'end;', 'end.', '']),
            ('...en un programa', 'PC3.dpr', ['program PC3;'] + CLASE + CUERPO + ['procedure TCosa.BeginUpdate;', 'begin', 'end;', 'begin', 'end.', '']),
            ('un forward', 'UC4.pas', ['unit UC4;', 'interface', 'implementation', 'procedure Apunta; forward;', 'const', '  MarcaDeBegin = 1;',
                                       'procedure Otra;', 'begin', '  Apunta;', 'end;', 'procedure Apunta;', 'begin', '  // aguja9 C', 'end;', 'end.', '']))):
        DD = os.path.join(JAIL, 'b9d%d' % n)
        os.makedirs(DD)
        texto = '\r\n'.join(lineas)
        if '%s' in texto:
            texto = texto % ('function HasMore: Boolean;' if 'HasMore' in que else 'procedure BeginUpdate;')
        mc.escribe_bytes(os.path.join(DD, nombre), texto.encode())
        h, j, r = busca(root=DD, routine='Apunta', query='aguja9')
        check('S5 %s: su cuerpo se mira, y de su declaracion no se dice nada' % que, len(h) == 1 and 'notSearchedNote' not in j, r[:500])

    # L13: las cabeceras de READ-016
    LW = ['unit UMuchas;', 'interface', 'type'] + sum([['  TC%d = class' % i, '    function WaitFor: Integer;', '  end;']
                                                       for i in range(1, 13)], []) + [
        'implementation', '{$IFDEF POSIX}', 'function TC12.WaitFor: Integer;', '{$IF Defined(LINUX)}', 'begin', '  Result := 1;', 'end;',
        '{$ENDIF}', '{$IFDEF MACOS}', 'begin', '  Result := 2;', 'end;', '{$ENDIF}', '{$ENDIF}', 'end.']
    fw = otra('UMuchas.pas', LW)
    r = s.call('delphi_read', {'path': fw, 'routine': 'TC12.WaitFor'}, t=60)
    check('L13 trece cabeceras de ese nombre: primero la escrita con la clase pedida, y dice que deja tres (ROJO: las diez primeras)',
          mc.es(r, 'SR_READ_RUTINA_NO_ESTA_FMT') and 'at line %d, ' % (LW.index('function TC12.WaitFor: Integer;') + 1) in r
          and '(and 3 more)' in r, r[:500])

    # L14: formas que compilan y descuadraban el corte (rev6 de la 1.38, medido con dcc64: ROJO contra d2cf0e4f)
    DOS = ['procedure Dos;', 'begin', "  Writeln('dos');", 'end;']

    def corte(nombre, uno):
        ls = ['unit %s;' % nombre, 'interface', 'uses', '  System.SysUtils, System.Classes, System.Variants;', 'procedure Dos;',
              'implementation'] + uno + DOS + ['end.']
        p = otra(nombre + '.pas', ls)
        ini = ls.index(uno[0], 6) + 1
        return en(p, uno[0].split()[1].split('(')[0].rstrip(';')), (ini, ini + len(uno) - 1, len(uno)), en(p, 'Dos'), ls.index('procedure Dos;', 6) + 1
    for que, nombre, uno in (
            ('una palabra de bloque tras un punto, por OLE (Range.Case, Range.End)', 'URutCase',
             ['procedure Uno(const Word: OleVariant);', 'begin', '  Word.Selection.Range.Case := 1;', '  Writeln(Word.Selection.Range.End);', 'end;']),
            ('un par Begin / End por OLE', 'URutBegin', ['procedure Uno(const Obj: OleVariant);', 'begin', '  Obj.Begin;', '  Obj.End;', 'end;']),
            ('un record local de un metodo anonimo', 'URutAnon',
             ['procedure Uno;', 'begin', '  TThread.Queue(nil,', '    procedure', '    type', '      TPar = record', '        A, B: Integer;', '      end;',
              '    var', '      P: TPar;', '    begin', '      P.A := 1;', '      Writeln(P.A);', '    end);', 'end;']),
            ('un var en linea de tipo record', 'URutVar',
             ['procedure Uno;', 'begin', '  var R: record', '    A, B: Integer;', '  end;', '  R.A := 1;', '  Writeln(R.A);', 'end;'])):
        suyo, de_verdad, dos, linea_dos = corte(nombre, uno)
        check('L14 %s: la rutina sale entera, hasta su end, y la de detras se encuentra' % que,
              suyo == de_verdad and dos is not None and dos[0] == linea_dos and dos[2] == 4, (suyo, de_verdad, dos))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.38: una rutina por su nombre')
