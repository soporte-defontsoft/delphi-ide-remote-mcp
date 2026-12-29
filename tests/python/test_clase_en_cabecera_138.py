# -*- coding: utf-8 -*-
"""El nombre de la CLASE en la cabecera de uno de sus metodos (1.38, un Haiku sobre la r11, 24-dic-2026).

Con el cursor en TCalc de "function TCalc.Doble", el motor contesta el metodo. delphi_references, preguntado ahi, decia
que TCalc solo salia en esa linea y daba su declaracion por homonima; delphi_definition daba la del metodo; y un rename de
la clase desde ahi se negaba (RENAME-017). Preguntado desde la declaracion iba bien: los candidatos ya tenian su regla.

  C1 definition (sin kind y con declaration) sobre la clase en la cabecera: la declaracion de la clase (ROJAS contra la 1.37.0)
  C2 references desde ahi: las mismas confirmadas que desde la declaracion, y ningun homonimo (ROJA igual)
  C3 el rename de la clase desde ahi: aplicable, y el proyecto compila despues (ROJA igual)
  C4 una generica (TGen<T>.Pon), una anidada (TFuera.TDentro.Q, sobre cada nivel) y un record (TReg.R); y dos clases
     del mismo nombre con distintos parametros de tipo (TPar y TPar<K, V>): cada cabecera, la suya (revisor de la 1.38:
     la de TPar<K, V> daba TPar; ROJA sin el arreglo)
  C5 controles: sobre el nombre del metodo, su cuerpo; sobre un parametro, el parametro
  C6 un nombre que el compilador lleva dentro (Integer): LSP-063 lo dice (el motor da "unit System;"); el de una unidad en
     un uses, no
  C7 las menciones: un comentario de una unidad del search path que ni nombra la del simbolo no cuenta (19 "doble clic" de
     una libreria eran menciones de TCalc.Doble); uno del proyecto, si

Uso:  python tests/python/test_clase_en_cabecera_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('clase_en_cabecera_138')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
D = os.path.join(JAIL, 'p')
CORE = os.path.join(D, 'UCore.pas')
USA = os.path.join(D, 'UUsa.pas')
FUENTE = """unit UCore;
interface
type
  TCalc = class
  public
    function Doble(A: Integer): Integer; // el doble
    procedure Nada;
  end;
  TGen<T> = class
    procedure Pon(const A: T);
  end;
  TFuera = class
  type
    TDentro = class
      procedure Q;
    end;
  end;
  TReg = record
    function R: Integer;
  end;
  TPar = class
    procedure Haz;
  end;
  TPar<K, V> = class
    procedure Haz;
  end;
implementation
uses System.SysUtils;
function TCalc.Doble(A: Integer): Integer;
begin
  Result := A * 2;
end;
procedure TCalc.Nada;
begin
  Doble(1);
end;
procedure TGen<T>.Pon(const A: T);
begin
end;
procedure TFuera.TDentro.Q;
begin
end;
function TReg.R: Integer;
begin
  Result := 0;
end;
procedure TPar.Haz;
begin
end;
procedure TPar<K, V>.Haz;
begin
end;
end.
"""
LINEAS = FUENTE.split('\n')


def sitio(trozo, dentro):
    """(linea, columna) 0-based, uno dentro de "dentro", en la linea que contiene "trozo"."""
    n = next(i for i, l in enumerate(LINEAS) if trozo in l)
    return n, LINEAS[n].index(dentro) + 1


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='clase-cabecera', t=300)
call = srv.call
try:
    call('delphi_create', {'kind': 'project-console', 'name': 'P', 'dir': D})
    dproj = os.path.join(D, 'P.dproj')
    open(CORE, 'w', newline='\r\n').write(FUENTE)
    open(USA, 'w', newline='\r\n').write(
        'unit UUsa;\ninterface\nprocedure Llama;\nimplementation\nuses UCore;\nprocedure Llama;\n'
        'var C: TCalc;\nbegin\n  C := TCalc.Create;\n  C.Doble(3);\n  C.Free;\nend;\nend.\n')
    comun = os.path.join(JAIL, 'comun')
    os.makedirs(comun)
    open(os.path.join(comun, 'UBoton.pas'), 'w', newline='\r\n').write(
        'unit UBoton;\ninterface\n// doble clic\n// y otro doble clic\nimplementation\nend.\n')
    for u in (CORE, USA):
        call('delphi_config', {'command': 'add-unit', 'project': dproj, 'path': u})
    call('delphi_config', {'command': 'add-searchpath', 'project': dproj, 'path': comun})
    call('delphi_hover', {'path': USA, 'line': 8, 'character': 8}, 300)

    def definicion(pos, kind=''):
        args = {'path': CORE, 'line': pos[0], 'character': pos[1]}
        if kind:
            args['kind'] = kind
        r = call('delphi_definition', args, 300)
        return mc.como_json(r), r

    cabecera = sitio('function TCalc.Doble', 'TCalc')
    decl = sitio('TCalc = class', 'TCalc')
    for kind in ('', 'declaration'):
        j, r = definicion(cabecera, kind)
        check('C1 definition %s sobre la clase en la cabecera: su declaracion' % (kind or 'sin kind'),
              j.get('line0') == decl[0] and j.get('name') == 'TCalc', r[:300])

    def usos(pos):
        j = mc.como_json(call('delphi_references', {'path': CORE, 'line': pos[0], 'character': pos[1]}, 300))
        conf = sorted((f['name'], h['line0'], h['character0']) for d in j.get('confirmed', []) for f in d['files'] for h in f['hits'])
        return conf, j

    c_decl, j_decl = usos(decl)
    c_cab, j_cab = usos(cabecera)
    check('C2 references de la clase desde la cabecera: las mismas que desde su declaracion, 5, y ningun homonimo',
          c_cab == c_decl and len(c_cab) == 5 and j_cab.get('rejectedHomonyms') == 0, (c_cab, c_decl, j_cab.get('rejectedHomonyms')))

    for caso, trozo, dentro, declara in (
            ('una generica', 'procedure TGen<T>.Pon', 'TGen', 'TGen<T> = class'),
            ('una anidada', 'procedure TFuera.TDentro.Q', 'TDentro', 'TDentro = class'),
            ('la de fuera de una anidada', 'procedure TFuera.TDentro.Q', 'TFuera', 'TFuera = class'),
            ('un record', 'function TReg.R', 'TReg', 'TReg = record'),
            ('la de dos parametros de tipo, con otra del mismo nombre sin ellos', 'procedure TPar<K, V>.Haz', 'TPar',
             'TPar<K, V> = class'),
            ('...y la que no los lleva', 'procedure TPar.Haz', 'TPar', 'TPar = class')):
        j, r = definicion(sitio(trozo, dentro))
        check('C4 %s: la declaracion de %s' % (caso, dentro),
              j.get('line0') == sitio(declara, dentro)[0] and j.get('name') == dentro, r[:300])

    n = sitio('function TCalc.Doble', 'TCalc')[0]
    j, r = definicion(sitio('function TCalc.Doble', 'Doble'))
    check('C5 control: sobre el nombre del metodo, su cuerpo', j.get('line0') == n and j.get('name') == 'Doble', r[:300])
    j, r = definicion((n, LINEAS[n].index('(A:') + 1))
    check('C5 control: sobre un parametro, el parametro', j.get('line0') == n and j.get('name') == 'A', r[:300])

    j, r = definicion((n, LINEAS[n].index('Integer') + 1))
    check('C6 Integer: LSP-063, lo lleva el compilador dentro', mc.es(r, 'SN_DEF_DEL_COMPILADOR_FMT') and '"Integer"' in r.replace('\\"', '"'), r[-400:])
    j, r = definicion((sitio('uses System.SysUtils', 'SysUtils')))
    check('C6 control: una unidad de un uses, sin esa nota', not mc.fallo(r) and j.get('path', '').endswith('System.SysUtils.pas')
          and not mc.es(r, 'SN_DEF_DEL_COMPILADOR_FMT'), r[-400:])

    _, j = usos(sitio('function Doble(A', 'Doble'))
    menciones = [(f['name'], h['line0']) for d in j.get('mentions', []) for f in d['files'] for h in f['hits']]
    check('C7 las menciones: el comentario del proyecto si, los "doble clic" de una unidad que ni nombra UCore no',
          menciones == [('UCore.pas', sitio('function Doble(A', 'Doble')[0])], (menciones, j.get('mentionsCount')))

    args = {'path': CORE, 'line': cabecera[0], 'character': cabecera[1], 'newname': 'TCalculo', 'mode': 'apply'}
    j = mc.como_json(call('delphi_rename_symbol', args, 300))
    b = mc.como_json(call('delphi_build', {'project': dproj}, 300))
    check('C3 el rename de la clase desde la cabecera: aplicado en los cinco sitios, y compila',
          j.get('applied') is True and j.get('occurrences') == 5 and b.get('success') is True
          and 'TCalc.' not in open(CORE, encoding='utf-8').read(), (str(j)[:600], str(b)[:300]))
    check('C3 ...y la nota dice que el texto de changes es el de antes', 'as it was BEFORE' in j.get('note', ''), j.get('note', '')[:200])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('la clase en la cabecera de un metodo 1.38')
