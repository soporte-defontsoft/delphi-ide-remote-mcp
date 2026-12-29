# -*- coding: utf-8 -*-
"""1.38: dos cosas que un rename cambia sin que nadie lo vea, y que ahora se dicen antes y despues de escribir.

V5-1 (revisores de la 1.38): un metodo pasa a llamarse como un miembro al que ya llama alguien por una interfaz o sobre una
instancia de una clase generica. La llamada va al renombrado, compila y hace otra cosa, y el indice del compilador no da
destino a esas llamadas. F5 (Fable, 25-dic-2026): una rutina que una DLL exporta sin name cambia el nombre que exporta.

  G1 TLista<T> = class(TList<T>), Vaciar -> Clear, y otra unidad hace L.Clear: RENAME-049 con su fichero y su linea, en el
     preview y en el apply; no niega (ROJO sin el arreglo: ni una palabra del sitio)
  G2 ...y no nombra una llamada a un Clear de una clase que no es generica (el compilador si dice a donde va)
  G3 (guarda) el mismo metodo a un nombre que nadie usa: sin RENAME-049
  G4 una rutina de la unidad, no de un tipo, a un nombre que se usa tras un punto: sin RENAME-049
  G5 sin punto, en el metodo de una clase que hereda de TLista<Integer>: su linea; la cabecera de otra que se llama igual y una
     variable o una constante en linea, no (revisor de la 1.38)
  I1 por una interfaz (I.Dame): RENAME-049 con su sitio (ROJO sin el arreglo)
  X1 una rutina en un exports sin name: RENAME-050, y el rename se aplica (ROJO sin el arreglo)
  X2 (guarda) con name (sus parametros, separados por ;), una que no se exporta y un metodo que se llama como la
     exportada: sin RENAME-050

Uso:  python tests/python/test_rename_avisos_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('rename_avisos_138')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='rename-avisos-138', t=300)


def uni(nombre, interfaz, cuerpo):
    return 'unit %s;\n\ninterface\n\n%s\n\nimplementation\n\n%s\n\nend.\n' % (nombre, interfaz, cuerpo)


def proyecto(nombre, kind, principal, unidades):
    """Un proyecto en su carpeta, nacido por las tools, con ese fuente principal y esas unidades."""
    d = os.path.join(JAIL, nombre)
    r = s.call('delphi_create', {'kind': kind, 'name': nombre, 'dir': d})
    check('fixture: %s' % nombre, not mc.fallo(r), r[:200])
    for u, texto in unidades.items():
        r = s.call('delphi_create', {'kind': 'unit', 'name': u, 'project': os.path.join(d, nombre + '.dproj'), 'content': texto})
        check('fixture: %s de %s' % (u, nombre), not mc.fallo(r), r[:200])
    with open(os.path.join(d, nombre + '.dpr'), 'w', encoding='utf-8', newline='\r\n') as f:
        f.write(principal)
    return d


def rename(d, unidad, aguja, viejo, nuevo, modo='preview'):
    p = os.path.join(d, unidad)
    ls = open(p, encoding='utf-8-sig').read().split('\n')
    i = next(k for k, l in enumerate(ls) if aguja in l)
    r = s.call('delphi_rename_symbol', {'path': p, 'line': i, 'character': ls[i].index(viejo), 'newname': nuevo, 'mode': modo}, t=300)
    j = mc.como_json(r) or {}
    return r, j, ' '.join(j.get('warnings') or [])


try:
    G = proyecto('Gen', 'project-console', "program Gen;\n{$APPTYPE CONSOLE}\nuses\n  UGenL in 'UGenL.pas',\n  UDesc in 'UDesc.pas',\n  UUso in 'UUso.pas';\nbegin\n"
                 "  Writeln(Cuenta);\nend.\n", {
        'UGenL': uni('UGenL', 'uses System.Generics.Collections;\n\ntype\n  TLista<T> = class(TList<T>)\n  public\n    procedure Vaciar;\n'
                              '  end;\n\nfunction Suelta: Integer;',
                     'procedure TLista<T>.Vaciar;\nbegin\n  while Count > 0 do\n    Delete(0);\n  Add(Default(T));\nend;\n\n'
                     'function Suelta: Integer;\nbegin\n  Result := 1;\nend;'),
        'UDesc': uni('UDesc', 'uses UGenL;\n\ntype\n  TFijo = class(TLista<Integer>)\n  public\n    procedure Reinicia;\n    function Otra: Integer;\n    function Tercera: Integer;\n'
                              '  end;\n\n  TGen2<T> = class\n  public\n    procedure Clear;\n  end;',
                     'procedure TFijo.Reinicia;\nbegin\n  Clear;\nend;\n\nfunction TFijo.Otra: Integer;\nbegin\n  var Clear := 3;\n'
                     '  Result := Clear;\nend;\n\nfunction TFijo.Tercera: Integer;\nbegin\n  const Clear = 4;\n  begin\n'
                     '    var A, B: Integer;\n    A := Clear;\n    Result := A;\n  end;\nend;\n\nprocedure TGen2<T>.Clear;\nbegin\nend;'),
        'UUso': uni('UUso', 'function Cuenta: Integer;',
                    'uses System.Classes, UGenL;\n\nfunction Cuenta: Integer;\nvar\n  L: TLista<Integer>;\n  S: TStringList;\nbegin\n'
                    '  S := TStringList.Create;\n  S.Clear;\n  L := TLista<Integer>.Create;\n  L.Add(1);\n  L.Clear;\n'
                    '  Result := L.Count + S.Count + Suelta;\nend;')})
    uso = open(os.path.join(G, 'UUso.pas'), encoding='utf-8-sig').read().split('\n')
    linea = lambda t: next(k for k, l in enumerate(uso) if t in l) + 1
    r, j, w = rename(G, 'UGenL.pas', 'procedure Vaciar;', 'Vaciar', 'Clear')
    check('G1 preview: RENAME-049 con el sitio de L.Clear, y sigue siendo aplicable (ROJO sin el arreglo)',
          mc.es(w, 'SN_RENAME_NADIE_SABE_FMT') and 'UUso.pas:%d' % linea('L.Clear') in w and j.get('applicable') is True, r[-1500:])
    check('G2 ...y solo ese: S.Clear, de una clase que no es generica, no', w.count('UUso.pas:') == 1 and
          'UUso.pas:%d' % linea('S.Clear') not in w, w)
    ds = open(os.path.join(G, 'UDesc.pas'), encoding='utf-8-sig').read().split('\n')
    suya = [k + 1 for k, l in enumerate(ds) if l == '  Clear;']
    check('G5 sin punto, en los metodos de una clase que hereda de la generica: su linea, y solo esa (ni una cabecera de otra '
          'que se llama igual, ni algo declarado en linea; ROJO en 7c8eadcc: nada)', len(suya) == 1 and
          re.findall(r'UDesc\.pas:(\d+)', w) == [str(suya[0])], (suya, w))
    r, j, w = rename(G, 'UGenL.pas', 'procedure Vaciar;', 'Vaciar', 'Limpiar')
    check('G3 (guarda) a un nombre que nadie usa: aplicable y sin RENAME-049',
          j.get('applicable') is True and not mc.es(w, 'SN_RENAME_NADIE_SABE_FMT'), r[-1200:])
    r, j, w = rename(G, 'UGenL.pas', 'function Suelta: Integer;', 'Suelta', 'Count')
    check('G4 una rutina de la unidad, a un nombre que se usa tras un punto: sin RENAME-049',
          not mc.es(w, 'SN_RENAME_NADIE_SABE_FMT') and bool(j), r[-1200:])
    r, j, w = rename(G, 'UGenL.pas', 'procedure Vaciar;', 'Vaciar', 'Clear', 'apply')
    check('G1 apply: escrito, y el aviso tambien', not mc.fallo(r) and mc.es(w, 'SN_RENAME_NADIE_SABE_FMT') and
          'procedure Clear;' in open(os.path.join(G, 'UGenL.pas'), encoding='utf-8-sig').read(), r[-1500:])

    I = proyecto('Intf', 'project-console', "program Intf;\n{$APPTYPE CONSOLE}\nuses\n  UI in 'UI.pas',\n  UImpl in 'UImpl.pas',\n"
                 "  UUso in 'UUso.pas';\nbegin\n  Writeln(Cuenta);\nend.\n", {
        'UI': uni('UI', "type\n  IFoo = interface\n    ['{11111111-2222-3333-4444-555555555557}']\n    function Dame: Integer;\n  end;\n\n"
                        '  TBase = class(TInterfacedObject)\n  public\n    function Dame: Integer;\n  end;',
                  'function TBase.Dame: Integer;\nbegin\n  Result := 1;\nend;'),
        'UImpl': uni('UImpl', 'uses UI;\n\ntype\n  TImpl = class(TBase, IFoo)\n  public\n    function Otro: Integer;\n  end;',
                     'function TImpl.Otro: Integer;\nbegin\n  Result := 2;\nend;'),
        'UUso': uni('UUso', 'function Cuenta: Integer;',
                    'uses UI, UImpl;\n\nfunction Cuenta: Integer;\nvar\n  I: IFoo;\nbegin\n  I := TImpl.Create;\n  Result := I.Dame;\nend;')})
    r, j, w = rename(I, 'UImpl.pas', 'function Otro: Integer;', 'Otro', 'Dame')
    check('I1 por una interfaz: RENAME-049 con el sitio de I.Dame (ROJO sin el arreglo)',
          mc.es(w, 'SN_RENAME_NADIE_SABE_FMT') and 'UUso.pas:' in w, r[-1800:])

    D = proyecto('Dll', 'project-library', "library Dll;\nuses\n  UD in 'UD.pas';\n\nexports\n  Suma,\n  Resta(A: Integer; B: Integer) name 'LaResta';\n\n"
                 'begin\nend.\n', {
        'UD': uni('UD', 'function Suma(A, B: Integer): Integer;\nfunction Resta(A: Integer; B: Integer): Integer; overload;\nfunction Nada: Integer;\n\ntype\n  TCosa = class\n  public\n    function Suma: Integer;\n  end;',
                  'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\n\n'
                  'function Resta(A: Integer; B: Integer): Integer;\nbegin\n  Result := A - B;\nend;\n\nfunction Nada: Integer;\nbegin\n  Result := 0;\nend;\n\nfunction TCosa.Suma: Integer;\nbegin\n  Result := 3;\nend;')})
    for que, aguja, viejo in (('con name', 'function Resta(', 'Resta'), ('no exportada', 'function Nada:', 'Nada'),
                              ('un metodo que se llama como la exportada', '    function Suma: Integer;', 'Suma')):
        r, j, w = rename(D, 'UD.pas', aguja, viejo, viejo + 'Dos')
        check('X2 (guarda) %s: dice lo que cambia, y sin RENAME-050' % que, j.get('changesCount') == (3 if 'name' in que else 2)
              and not mc.es(w, 'SN_RENAME_EXPORTADA_FMT'), r[-900:])
    r = s.call('delphi_build', {'project': os.path.join(D, 'Dll.dproj')})
    check('fixture: la DLL compila', not mc.fallo(r) and '"success":true' in r, r[:400])
    r, j, w = rename(D, 'UD.pas', 'function Suma(', 'Suma', 'Total', 'apply')
    check('X1 una rutina en un exports sin name: escrito, y RENAME-050 (ROJO sin el arreglo)',
          not mc.fallo(r) and mc.es(w, 'SN_RENAME_EXPORTADA_FMT') and 'Dll.dpr' in w and
          'Total,' in open(os.path.join(D, 'Dll.dpr'), encoding='utf-8-sig').read(), r[-1500:])
finally:
    s.cierra()
    mc.borra(BASE)
mc.fin('rename avisos 1.38')
