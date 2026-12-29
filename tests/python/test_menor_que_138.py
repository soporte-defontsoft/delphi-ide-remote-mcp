"""1.38 (R1): un nombre escrito justo delante de un '<' o un '<=' tambien es una referencia.

El motor contesta null por el (if Total < 10; medido el 22-dic-2026 en 13.1 y en 13.2, 10 de 10 sin parentesis), y
contesta con '>': delphi_references lo dejaba "unverified" y delphi_rename_symbol se negaba (RENAME-018). El texto que
se le da al motor al que se le pregunta lleva cada '<' de comparacion como '>' (Lsp.Pascal.ComparacionesAlReves): las
mismas columnas. El del disco, y el que lee errores, no cambian.

  M1 references de un campo comparado con < y <= de seis formas: todas confirmadas, ninguna sin verificar (ROJO en la
     1.37: 6 sin verificar)
  M2 definition en uno de esos usos: el campo (ROJO: null, LSP-029)
  M3 (guarda, regla 7) los genericos se siguen resolviendo: un campo de un TList<Integer>, un metodo generico llamado
     con su tipo, y un tipo generico escrito TPar<K, V>=class sin blanco
  M4 diagnostics lee el texto de verdad: 0 errores en la unidad buena, y el error de una comparacion mal escrita, con su
     linea
  M6 donde el motor calcula un valor, el de verdad; y un operador < que no da un Boolean
  M5 el rename se aplica entero, el fichero conserva cada < y cada <= como estaban, el comentario se queda, y compila

Uso:  python tests/python/test_menor_que_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('menor_que_138')
JAIL = os.path.join(BASE, 'jail')
D = os.path.join(JAIL, 'P')
os.makedirs(JAIL)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='menor-138', t=300)

UNIDAD = '''unit UM;
interface
uses System.Generics.Collections;
type
  TPar<K, V>=class
    Una: K; Otra: V;
    function Dame<T>(A: T): T;
  end;
  TCaso = class
  private
    FNum: Integer;
    FLista: TList<Integer>;
    FMapa: TDictionary<string, TList<Integer>>;
  public
    function Prueba(ALim: Integer): Boolean;
  end;
  TCrit = record
    Valor: Integer;
  end;
  TCampo = record
    class operator LessThan(const A: TCampo; B: Integer): TCrit;
    class operator GreaterThan(const A: TCampo; B: Integer): TCrit;
  end;
const
  TOPE = 10;
  CORTA = TOPE < 20;
implementation
function TPar<K, V>.Dame<T>(A: T): T;
begin
  Result := A;
end;
class operator TCampo.LessThan(const A: TCampo; B: Integer): TCrit;
begin
  Result.Valor := 1;
end;
class operator TCampo.GreaterThan(const A: TCampo; B: Integer): TCrit;
begin
  Result.Valor := 2;
end;
function TCaso.Prueba(ALim: Integer): Boolean;
var
  P: TPar<Integer, string>;
begin
  var C: TCampo;
  var Uno := C < 5;
  if Uno.Valor = 3 then Exit(False);
  Result := FNum < TOPE;
  if FNum < TOPE then Inc(FNum);
  if FNum <= ALim then Inc(FNum);
  if FNum<=ALim then Inc(FNum);
  while Self.FNum < 10 do Inc(FNum);
  if (FNum < 5) and (ALim > 3) then Exit;
  if FNum < Length('a < b') then Exit; { FNum < 3 }
  FLista := TList<Integer>.Create;
  FMapa.Add('x', FLista);
  P := TPar<Integer, string>.Create;
  if P.Dame<Integer>(FNum) < ALim then Exit;
  if FLista.Count < FNum then Exit;
end;
end.
'''
LINEAS = UNIDAD.split('\n')
F = os.path.join(D, 'UM.pas')
DPROJ = os.path.join(D, 'PM.dproj')


def en(texto, nombre):
    n = next(i for i, l in enumerate(LINEAS) if texto in l)
    return {'path': F, 'line': n, 'character': LINEAS[n].index(nombre) + 1}


def referencias(texto, nombre):
    r = s.call('delphi_references', en(texto, nombre), t=300)
    j = mc.como_json(r) or {}
    return [sum(len(f['hits']) for d in (j.get(k) or []) for f in d['files']) for k in ('confirmed', 'unverified')], r


try:
    s.call('delphi_create', {'kind': 'project-console', 'name': 'PM', 'dir': D}, t=120)
    mc.escribe_bytes(F, UNIDAD.replace('\n', '\r\n').encode())
    s.call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'path': 'UM.pas'}, t=60)

    c, r = referencias('FNum: Integer', 'FNum')
    check('M1 references de un campo comparado con < y <=: los 14 usos confirmados y ninguno sin verificar (ROJO en la '
          '1.37: 8 y 6)', c == [14, 0], (c, r[:600]))
    # (en una constante el motor CALCULA el valor y hover lo ensena: alli el texto va tal cual, y el nombre de delante de
    # un < sigue sin respuesta, como antes; revisor de la 1.38: hover decia False de una que es True)
    c, r = referencias('TOPE = 10', 'TOPE')
    check('M1 ...una constante comparada en otra constante sigue sin verificar, y se dice', c == [3, 1] and
          mc.es(r, 'SN_REFS_SIN_RESOLVER_FMT'), (c, r[:500]))
    r = s.call('delphi_hover', en('CORTA = TOPE', 'CORTA'), t=120)
    check('M6 hover de una constante con <: su valor de verdad', 'True' in r and 'False' not in r, r[:300])
    r = s.call('delphi_references', en('    Valor: Integer;', 'Valor'), t=200)
    j = mc.como_json(r) or {}
    check('M6 un operador que no da un Boolean (LessThan y GreaterThan, un criterio): lo que sigue se resuelve',
          sum(len(f['hits']) for d in j.get('confirmed') or [] for f in d['files']) == 4 and j.get('unverified') == [], r[:600])
    r = s.call('delphi_definition', en('  if FNum < TOPE', 'FNum'), t=120)
    check('M2 definition delante de un <: la declaracion del campo (ROJO: null)',
          (mc.como_json(r) or {}).get('line') == LINEAS.index('    FNum: Integer;') + 1, r[:400])

    for texto, nombre, n in (('FLista: T', 'FLista', 4), ('function Dame', 'Dame', 3), ('FMapa: T', 'FMapa', 2)):
        c, r = referencias(texto, nombre)
        check('M3 (guarda) %s, entre genericos: %d usos, como antes' % (nombre, n), c == [n, 0], (c, r[:500]))

    r = s.call('delphi_diagnostics', {'path': F}, t=200)
    check('M4 diagnostics de la unidad buena: 0 errores', (mc.como_json(r) or {}).get('errors') == 0, r[:400])
    mala = os.path.join(D, 'UMala.pas')
    mc.escribe_bytes(mala, b'unit UMala;\r\ninterface\r\nfunction F(A: Integer): Boolean;\r\nimplementation\r\n'
                           b'function F(A: Integer): Boolean;\r\nbegin\r\n  Result := A < ;\r\nend;\r\nend.\r\n')
    r = s.call('delphi_diagnostics', {'path': mala}, t=200)
    j = mc.como_json(r) or {}
    check('M4 ...y el error de una comparacion sin su lado derecho, en su linea',
          (j.get('errors') or 0) >= 1 and any(x.get('line') == 7 for x in j.get('diagnostics') or []), r[:500])
    os.remove(mala)

    inicio = b'\xef\xbb\xbf' if open(F, 'rb').read(3) == b'\xef\xbb\xbf' else b''
    r = s.call('delphi_rename_symbol', dict(en('FNum: Integer', 'FNum'), newname='FCuenta', mode='apply'), t=300)
    j = mc.como_json(r) or {}
    t = mc.lee(F).replace('\r\n', '\n')
    esperado = UNIDAD.replace('{ FNum < 3 }', '{ @ < 3 }').replace('FNum', 'FCuenta').replace('{ @ < 3 }', '{ FNum < 3 }')
    check('M5 el rename se aplica, y el fichero es el de antes con el nombre nuevo: ni un < ni un <= cambiado, y el '
          'comentario con el viejo (ROJO: RENAME-018)', j.get('applied') is True
          and open(F, 'rb').read() == inicio + esperado.replace('\n', '\r\n').encode(), (r[:500], t[-700:]))
    r = s.call('delphi_build', {'project': DPROJ, 'platform': 'Win64'}, t=300)
    check('M5 ...y compila', (mc.como_json(r) or {}).get('success') is True, r[:400])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.38: un nombre delante de < o <= tambien se resuelve')
