# -*- coding: utf-8 -*-
"""1.38: lo que los revisores del 25-dic-2026 encontraron en el rename con el compilador de juez (rev5 y rev8), cada
caso reproducido antes de arreglarlo. Todos ROJOS contra el commit 4b7a3a75.

  N1 un campo y una variable de la unidad con el MISMO nombre: pedido el campo, cambia el campo y la variable se queda
     (su declaracion y sus usos en otros dos ficheros). ROJO: se renombraban los dos, en verde - el motor confirma por
     error un uso de la variable, el compilador lo manda a la variable, y eso la hacia "nuestra"; hasta la 1.37 se
     negaba con RENAME-017
  N2 una unidad que trae CODIGO por un include: el compilador apunta los usos del include en el documento de la unidad
     con el numero de linea de DENTRO del include. ROJO: en esa linea y esa columna de la unidad habia un tocayo, y se
     escribio (la cabecera de un metodo de otra clase); el proyecto dejaba de compilar
  N3 un fuente ANSI con una letra acentuada delante de un uso: el compilador cuenta las columnas en los bytes del
     fichero. ROJO: se negaba (RENAME-017) lo que en el mismo fuente en UTF-8 se aplicaba; y el acento sigue en su byte
  N4 un metodo con 30 tocayos de otra clase: se renombra. ROJO: RENAME-017 - la lista de parecidos iba cortada a 25 y
     los de detras seguian negando sin que nadie los mirase
  N5 un project group donde OTRO proyecto compila un fichero que el rename cambia, con SU propia unidad de ese nombre:
     se compila tambien, y lo que le rompe se DICE. ROJO: quedaba roto y la respuesta era verde
  N6 con un error del compilador los usos no se comparan: compilerChecked es false y la nota lo dice. ROJO: true, y
     arreglado el error quedaba un uso que habia cambiado de declaracion sin que nadie lo dijese
  N7 treinta usos que cambian de declaracion: los treinta en compilerFindings. ROJO: 25, y la nota decia 30
  N8 lo que el indice del compilador no dice (una llamada sobre una instancia de una clase generica): RENAME-044 lo
     nombra. ROJO: afirmaba que todo uso iba a la misma declaracion, y el programa hacia otra cosa

  N9 un rename que ya era "no" sin compilar (el nombre nuevo ya esta escrito: RENAME-021) no compila antes el proyecto.
     ROJO contra el commit d2cf0e4f: lo compilaba entero, con el cerrojo de escritura cogido (se ve con un proyecto
     que no compila: la respuesta traia RENAME-045)
  N10 ...y si el motor dejo dudas (RENAME-017), la respuesta dice que al compilador no se le pregunto (RENAME-048)

...y la segunda pasada, esa misma tarde (rev10 y rev11), ROJOS contra el commit 96523b8a:

  N11 N5 con el proyecto del rename llegando a la unidad compartida por su SEARCH PATH: la trae el compilador, y el otro
     proyecto se compila tambien. ROJO: los testigos se elegian antes, el otro quedaba roto y la respuesta era verde,
     con un RENAME-024 ("se quedan como estan") de la linea que cambiaba
  N12 un campo que se llama como una rutina de la RTL que usa otra rutina de la unidad: cambia el campo, y el uso de la
     de la RTL se queda (en lookalikes). ROJO: el motor lo confirma por error, y el rename rompia el proyecto
  N13 una variable LOCAL de una unidad que ningun proyecto compila: no se compila el proyecto de al lado. ROJO: entero
  N14 en un project group, un miembro de otra clase con el mismo nombre en un fichero que solo compila OTRO proyecto: lo
     juzga el motor de ese, y no niega. ROJO: RENAME-018
  N15 una rutina con un begin en cada rama de un IFDEF y, detras, un tipo: la local de la rutina de despues es de ELLA.
     ROJO contra 96523b8a: era de la primera, que el lector alargaba hasta el end. de la unidad

...y la tercera, esa noche (rev12), ROJOS contra el commit d9b722dc:

  N16 un ALIAS de un tipo de la RTL (type TIdent = Integer): cambia su declaracion y todos sus usos. ROJO: el compilador
     manda el uso de un alias al tipo de detras, y el de una variable se quedaba con el nombre viejo. Con otro alias del
     mismo tipo y del mismo nombre en otra unidad el compilador no los distingue: se niega (RENAME-017), sin escribir
  N17 la clase de un form suelto, con un proyecto al lado que no compila: se renombra sin compilarlo. ROJO: lo compilaba
     entero, y contestaba con el error de ese proyecto

  N18 una clase con otra del MISMO nombre en otra unidad del proyecto, las dos con sus metodos (una generica, y la de al
     lado en una unidad con punto): cambia la suya, y la otra se queda. ROJO contra 59a439d1, el arreglo de N16 (lo vio
     R4 de test_referencias_familia_1192 en la regresion entera): RENAME-017 por la cabecera del metodo de la otra
  N19 ...y nombradas con su unidad delante (UHA.TPieza, Otra.UHB.TPieza), la manera de distinguirlas: cambian los usos de
     la suya. ROJO hasta 8d4920ae, y en la 1.37.0 (lo vio la prueba en vivo de la candidata, 26-dic-2026): RENAME-017, dcc
     apunta el tipo en la columna de la UNIDAD y al nombre no le pone nada. Y Valor.Valor, una variable y su campo
  N20 un campo con variables EN LINEA de su nombre en otra unidad, y una en un metodo de su clase que lo tapa: cambian el
     campo y sus usos, y ellas se quedan. ROJO hasta 8d4920ae y en la 1.37.0 (renombrando al azar simbolos de este
     servidor): RENAME-017, de una variable en linea dcc no apunta nada. Y la trampa: el campo de una generica por su
     instancia, junto a una de esas, que tampoco lo apunta y SI es el nuestro: o lo cambia o se niega
  N21 un alias que se llama COMO lo que nombra, el de una unidad de fachada (type TPieza = UA.TPieza; TStringList =
     System.Classes.TStringList): pedido el alias cambian sus usos y no los de la clase, y al reves; tambien en cadena. ROJO
     de 59a439d1 a 440b1eec (la 1.37.0 se negaba): dcc manda la mitad de los usos del alias a la clase de detras, con el
     mismo nombre, y se renombraba a medias: no compilaba. Y (guarda) una clase que HEREDA de su homonima, que no es un alias.
     Tambien uno con una directiva entre el = y el tipo, y uno LOCAL de una rutina que tapa al de otra unidad: ese compilaba
     a medias y el programa hacia otra cosa

...y en lo que contesta el motor corregido (rev6), tres regresiones respecto a lo de antes del 25-dic:

  E1 la declaracion del metodo de una interfaz cuando otras cuatro interfaces de la unidad declaran uno igual: definition
     contesta su linea. ROJO: nada (LSP-003 en references y rename) - las otras declaraciones callan, y el tope de
     calladas cortaba antes de llegar al uso que la senala
  E2 hover sobre la llamada a un metodo con la cabecera en dos lineas: su firma entera. ROJO: la primera linea de la
     cabecera y un LSP-067 ("otra del mismo nombre") que no era verdad
  E3 definition desde el uso de una rutina con un parametro, o un resultado, de un tipo que falta (codigo que aun no
     compila): su cabecera. ROJO: nada - se tomaba por una declaracion inventada por el motor
  E4 definition desde la declaracion de una propiedad en una unidad de 12.000 lineas donde su nombre sale como TROZO de
     otros: en lo que tarda una pregunta. ROJO contra 96523b8a: 9 a 14 s, recorria la unidad dos veces antes de preguntar

  E5 definition y rename desde la DECLARACION de una propiedad, la de una interfaz y un metodo de interfaz que su unidad no
     usa (los usan desde otra): su linea; y la propiedad se renombra, con otra del mismo nombre en otra clase. ROJO hasta
     8d4920ae y en la 1.37.0: LSP-003, "pointing at text that is not a symbol", en la posicion que da delphi_symbols
  E6 definition y rename desde el nombre de una propiedad que se llama como su TIPO (property Estado: Estado): la propiedad.
     ROJO, tambien en la 1.37.0: el motor da el tipo, y se renombraba el tipo
  E7 (guarda) lo que el arreglo de E6 no puede estropear, y la primera vez estropeo: una clase con un solo metodo y su
     forward (la "otra mitad" que da el motor es la cabecera de ese metodo), y un metodo generico con un parametro por
     defecto, desde su implementacion
  E8 un campo que se llama como una palabra reservada (&Type): definition y rename desde su declaracion. ROJO con lo que
     llevaba la 1.38 hasta el 26-dic: LSP-003; la 1.37.0 daba su definicion, y el rename no (el motor calla en sus usos, y
     el compilador los sabe)

Uso:  python tests/python/test_rename_revisores_138.py [exe]
"""
import os
import re
import sys
import time
import mcp_cliente as mc
from mcp_cliente import check

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'banco_rename'))
import arnes

BASE = mc.carpeta('rename_revisores_138')
J = os.path.join(BASE, 'jail')
CASA = os.path.join(BASE, 'casa')
for d in (J, CASA):
    os.makedirs(d)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J, 'LOCALAPPDATA': CASA}),
             nombre='rename-revisores', t=240)

PROG = "program %s;\n{$APPTYPE CONSOLE}\nuses\n  %s;\n%sbegin\n%s\nend.\n"
UNI = "unit %s;\ninterface\n%s\nimplementation\n%s\nend.\n"
UA = UNI % ('UA', 'function Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;')


def proyecto(nombre, ficheros, progs=(('App/P.dpr', []),)):
    base = os.path.join(J, nombre)
    for r, t in ficheros.items():
        arnes.esc(os.path.join(base, *r.split('/')), t)
    for rel, busca in progs:
        arnes.dproj(base, rel, busca)
    return base


def renombra(base, en, nuevo, modo='apply'):
    r = s.call('delphi_rename_symbol', dict(arnes.donde(base, *en), newname=nuevo, mode=modo), t=200) or ''
    return (mc.como_json(r) or {}), r


def motor(tool, args, tope=45):
    """La llamada, repetida mientras el motor diga que aun indexa (LSP-025)"""
    t0, r = time.time(), ''
    while time.time() - t0 < tope:
        r = s.call(tool, args, t=60) or ''
        if not mc.es(r, 'SR_LSP_WARMING'):
            break
        time.sleep(2)
    return r


def sitio(texto, aguja, ident):
    """(linea, caracter), 0-based, de IDENT (una letra dentro) en la primera linea de TEXTO que lleva AGUJA"""
    ls = texto.split('\n')
    k = next(i for i, l in enumerate(ls) if aguja in l)
    return k, ls[k].index(ident, ls[k].index(aguja)) + 1


def lee(base, rel):
    return open(os.path.join(base, *rel.split('/')), encoding='utf-8-sig').read().replace('\r\n', '\n')


try:
    arnes.DCC = os.path.join(mc.raiz_ide(s.call), 'bin', 'dcc64.exe')
    check('N0 preparacion: el dcc64 de la instalacion activa', os.path.isfile(arnes.DCC), arnes.DCC)

    # ---- N1: un campo y una variable de la unidad con el mismo nombre
    b = proyecto('campo', {
        'App/P.dpr': PROG % ('P', "UCV in 'UCV.pas',\n  UOtra in 'UOtra.pas'", 'var\n  C: TC1;\n',
                             '  C := TC1.Create;\n  C.Haz1;\n  Usa1;\n  Writeln(C.Lee, Niv, Otra);'),
        'App/UCV.pas': UNI % ('UCV', 'type\n  TC1 = class\n  private\n    Niv: Integer;\n  public\n    procedure Haz1;\n    function Lee: Integer;\n  end;\nvar\n  Niv: Integer = 0;\nprocedure Usa1;',
                              'procedure TC1.Haz1;\nbegin\n  Niv := 1;\nend;\nfunction TC1.Lee: Integer;\nbegin\n  Result := Niv;\nend;\nprocedure Usa1;\nbegin\n  Niv := 2;\nend;'),
        'App/UOtra.pas': UNI % ('UOtra', 'function Otra: Integer;', 'uses UCV;\nfunction Otra: Integer;\nbegin\n  Result := Niv + 40;\nend;')})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    otros = (lee(b, 'App/UOtra.pas'), lee(b, 'App/P.dpr'))
    j, r = renombra(b, ('App/UCV.pas', '    Niv: Integer;', 'Niv'), 'Nivel')
    u = lee(b, 'App/UCV.pas')
    check('N1 pedido el campo: cambian el campo y sus dos usos, y la variable del mismo nombre se queda como estaba',
          j.get('applied') is True and '    Nivel: Integer;' in u and '  Nivel := 1;' in u and 'Result := Nivel;' in u
          and '  Niv: Integer = 0;' in u and '  Niv := 2;' in u and (lee(b, 'App/UOtra.pas'), lee(b, 'App/P.dpr')) == otros,
          (r[:500], u[-300:]))
    check('N1 ...y el programa escribe lo mismo', arnes.compila(b, 'App/P.dpr', [])[0] == antes == '1242', antes)
    # (guarda: verde tambien antes - los ficheros de la variable no llegan a entrar entre los que se escriben)
    check('N1 ...y "filesTouched" cuenta lo que cambia: el fichero del campo, no los dos de la variable',
          j.get('filesTouched') == 1, j.get('filesTouched'))

    # ---- N2: una unidad con codigo incluido (en la linea 12, columna 12, de la unidad y del include)
    b = proyecto('include', {
        'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UX in 'UX.pas'", '', '  Writeln(X1);'), 'App/UA.pas': UA,
        'App/UX.pas': ('unit UX;\ninterface\ntype\n  TX = class\n    function Suma: Integer;\n  end;\nfunction X1: Integer;\nimplementation\nuses UA;\n\n\n'
                       'function TX.Suma: Integer;\nbegin\n  Result := 0;\nend;\nfunction X1: Integer;\nbegin\n{$I cuerpo.int}\nend;\nend.\n'),
        'App/cuerpo.int': ''.join('  Result := %d;\n' % k for k in range(11)) + '  Result := Suma(1, 2);\n'})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    ux = lee(b, 'App/UX.pas')
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
    check('N2 una unidad con codigo incluido: el tocayo de su linea 12 no se escribe "por lo que dice el compilador"',
          lee(b, 'App/UX.pas') == ux, lee(b, 'App/UX.pas')[150:330])
    check('N2 ...y el proyecto sigue compilando y escribiendo lo mismo (o el rename se nego)',
          arnes.compila(b, 'App/P.dpr', [])[0] == antes == '3' or j.get('applied') is False, (antes, r[:400]))

    # ---- N3: un fuente ANSI con un acento delante del uso
    c7 = UNI % ('UCaja', 'type\n  TCaja = class\n  private\n    Total: Integer;\n  public\n    procedure Sumar(Total: Integer);\n    function Leer: Integer;\n  end;',
                'procedure TCaja.Sumar(Total: Integer);\nbegin\n  Self.Total := Self.Total + {m\u00e1s} Total;\nend;\nfunction TCaja.Leer: Integer;\nbegin\n  Result := Total;\nend;')
    b = proyecto('ansi', {'App/P.dpr': PROG % ('P', "UCaja in 'UCaja.pas'", '', '  with TCaja.Create do begin Sumar(3); Sumar(4); Writeln(Leer); end;')})
    caja = os.path.join(b, 'App', 'UCaja.pas')
    with open(caja, 'wb') as f:
        f.write(c7.replace('\n', '\r\n').encode('cp1252'))
    arnes.dproj(b, 'App/P.dpr', [])
    lineas = c7.split('\n')
    k = lineas.index('    Total: Integer;')
    r = s.call('delphi_rename_symbol', {'path': caja, 'line': k, 'character': lineas[k].index('Total'), 'newname': 'Acumulado', 'mode': 'apply'}, t=200) or ''
    j = mc.como_json(r) or {}
    crudo = open(caja, 'rb').read()
    check('N3 un fuente ANSI con un acento delante de un uso: aplicado y comprobado por el compilador, como el mismo en UTF-8',
          j.get('applied') is True and j.get('compilerChecked') is True and crudo.count(b'Acumulado') == 4
          and b'{m\xe1s} Total;' in crudo and b'Sumar(Total: Integer)' in crudo, (r[:500], crudo[150:420]))
    check('N3 ...el acento sigue en su byte de la pagina ANSI, y el programa escribe lo mismo',
          b'\xc3' not in crudo and arnes.compila(b, 'App/P.dpr', [])[0] == '7', crudo[300:420])

    # ---- N4: un metodo con 30 tocayos de otra clase
    b = proyecto('muchos', {
        'App/P.dpr': PROG % ('P', "UDos in 'UDos.pas'", 'var\n  A: TA;\n  B: TB;\n  N: Integer;\n',
                             '  A := TA.Create;\n  B := TB.Create;\n  N := A.Dame;\n' + ''.join('  N := N + B.Dame;\n' for _ in range(30)) + '  Writeln(N);'),
        'App/UDos.pas': UNI % ('UDos', 'type\n  TA = class\n  public\n    function Dame: Integer;\n  end;\n  TB = class\n  public\n    function Dame: Integer;\n  end;',
                               'function TA.Dame: Integer;\nbegin\n  Result := 1;\nend;\nfunction TB.Dame: Integer;\nbegin\n  Result := 2;\nend;')})
    j, r = renombra(b, ('App/UDos.pas', 'function TA.Dame', 'Dame'), 'Toma')
    p = lee(b, 'App/P.dpr')
    check('N4 un metodo con 30 tocayos de otra clase: aplicado, cambia el suyo y los 30 del otro se quedan',
          j.get('applied') is True and 'N := A.Toma;' in p and p.count('B.Dame;') == 30 and arnes.compila(b, 'App/P.dpr', [])[0] == '61', r[:500])

    # ---- N5: un project group donde otro proyecto compila lo que cambia, con su propia unidad de ese nombre
    b = proyecto('grupo', {
        'Comun/UShared.pas': UNI % ('UShared', 'function Dame: Integer;', 'uses UConfig;\nfunction Dame: Integer;\nbegin\n  Result := Valor * 10;\nend;'),
        'Uno/UConfig.pas': UNI % ('UConfig', 'function Valor: Integer;', 'function Valor: Integer;\nbegin\n  Result := 1;\nend;'),
        'Dos/UConfig.pas': UNI % ('UConfig', 'function Valor: Integer;', 'function Valor: Integer;\nbegin\n  Result := 2;\nend;'),
        'Uno/P1.dpr': PROG % ('P1', "UShared in '..\\Comun\\UShared.pas',\n  UConfig in 'UConfig.pas'", '', '  Writeln(Dame);'),
        'Dos/P2.dpr': PROG % ('P2', "UShared in '..\\Comun\\UShared.pas',\n  UConfig in 'UConfig.pas'", '', '  Writeln(Dame);')},
        progs=(('Uno/P1.dpr', []), ('Dos/P2.dpr', [])))
    arnes.grupo(b, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr'])
    j, r = renombra(b, ('Uno/UConfig.pas', 'function Valor', 'Valor'), 'Cifra')
    dichos = [(h.get('project'), os.path.basename(h.get('path', h.get('file', ''))), h.get('says', '')) for h in j.get('compilerFindings', [])]
    check('N5 otro proyecto del grupo compila un fichero que cambia: se compila tambien, y lo que le rompe se dice (con su proyecto)',
          j.get('applied') is True and any(q == 'P2.dproj' and f == 'UShared.pas' and 'E2003' in d for q, f, d in dichos)
          and j.get('compilerChecked') is False, (dichos, r[:400]))

    # ---- N6: con un error, los usos no se comparan
    b = proyecto('error', {
        'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UB2 in 'UB2.pas',\n  UC in 'UC.pas',\n  UC2 in 'UC2.pas'", '', '  Writeln(Dame, \' \', Dame2);'),
        'App/UA.pas': UA,
        'App/UB.pas': UNI % ('UB', 'function Total(A, B: Integer): Integer;', 'function Total(A, B: Integer): Integer;\nbegin\n  Result := A * B * 100;\nend;'),
        'App/UB2.pas': UNI % ('UB2', 'function Total(const S: string): Integer;', 'function Total(const S: string): Integer;\nbegin\n  Result := Length(S);\nend;'),
        'App/UC.pas': UNI % ('UC', 'function Dame: Integer;', 'uses UA, UB;\nfunction Dame: Integer;\nbegin\n  Result := Suma(2, 3);\nend;'),
        'App/UC2.pas': UNI % ('UC2', 'function Dame2: Integer;', 'uses UA, UB2;\nfunction Dame2: Integer;\nbegin\n  Result := Suma(2, 3);\nend;')})
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
    check('N6 con un error del compilador los usos no se comparan: compilerChecked es false, y la nota lo dice',
          j.get('applied') is True and j.get('compilerChecked') is False and mc.es(j.get('note', ''), 'SN_RENAME_EL_COMPILADOR_FMT')
          and bool(re.search(mc.patron_de_formato('SF_RENAME_SALIDA_DE_ERRORES'), j.get('note', ''))) and 'compares no uses' in j.get('note', ''),
          (j.get('compilerChecked'), j.get('note', '')[:700]))

    # ---- N7: treinta usos que cambian de declaracion
    b = proyecto('treinta', {
        'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UC in 'UC.pas'", '', '  Writeln(Dame);'),
        'App/UA.pas': UA,
        'App/UB.pas': UNI % ('UB', 'function Total(A, B: Integer): Integer;', 'function Total(A, B: Integer): Integer;\nbegin\n  Result := A * B * 100;\nend;'),
        'App/UC.pas': UNI % ('UC', 'function Dame: Integer;', 'uses UA, UB;\nfunction Dame: Integer;\nbegin\n  Result := 0;\n'
                             + ''.join('  Result := Result + Suma(%d, 1);\n' % i for i in range(30)) + 'end;')})
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
    check('N7 treinta usos que cambian de declaracion: los treinta van en compilerFindings',
          j.get('applied') is True and len(j.get('compilerFindings', [])) == 30 and 'UC.pas' in j.get('note', ''),
          (len(j.get('compilerFindings', [])), j.get('note', '')[:300]))

    # ---- N8: lo que el indice no dice
    b = proyecto('generica', {
        'App/P.dpr': PROG % ('P', "UGenL in 'UGenL.pas',\n  UUso in 'UUso.pas'", '', '  Writeln(Cuenta);'),
        'App/UGenL.pas': UNI % ('UGenL', 'uses System.Generics.Collections;\ntype\n  TLista<T> = class(TList<T>)\n  public\n    procedure Vaciar;\n  end;',
                                'procedure TLista<T>.Vaciar;\nbegin\n  while Count > 0 do\n    Delete(0);\n  Add(Default(T));\nend;'),
        'App/UUso.pas': UNI % ('UUso', 'function Cuenta: Integer;',
                               'uses UGenL;\nfunction Cuenta: Integer;\nvar\n  L: TLista<Integer>;\nbegin\n  L := TLista<Integer>.Create;\n  L.Add(1);\n  L.Add(2);\n  L.Clear;\n  Result := L.Count;\n  L.Free;\nend;')})
    j, r = renombra(b, ('App/UGenL.pas', 'procedure Vaciar', 'Vaciar'), 'Clear')
    check('N8 un nombre que captura una llamada sobre una instancia de una generica: RENAME-044 dice que eso no lo ve',
          j.get('applied') is True and mc.es(j.get('compilerNote', ''), 'SN_RENAME_COMPILADO_FMT')
          and 'generic class' in j.get('compilerNote', '') and 'interface' in j.get('compilerNote', ''), j.get('compilerNote', '')[:500])
    # ---- N9: lo que se niega sin compilar no compila antes
    ua2 = UNI % ('UA', 'function Suma(A, B: Integer): Integer;\nfunction Otra(A: Integer): Integer;',
                 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\nfunction Otra(A: Integer): Integer;\nbegin\n  Result := A;\nend;')
    b = proyecto('barata', {
        'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UX in 'UX.pas'", '', '  Writeln(Suma(1, 2));'), 'App/UA.pas': ua2,
        'App/UX.pas': UNI % ('UX', 'procedure Nada;', 'procedure Nada;\nbegin\n  EstoNoExiste(1);\nend;')})
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Otra', 'preview')
    check('N9 el nombre nuevo ya esta escrito (RENAME-021): se niega sin compilar antes el proyecto (que no compila: no hay RENAME-045)',
          j.get('applicable') is False and any(mc.es(x, 'SR_RENAME_COLLISION_FMT') for x in j.get('blockers') or [])
          and not mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT') and 'compilerChecked' not in j, (mc.ids(r), j.get('compilerChecked')))
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total', 'preview')
    check('N9 ...y con un nombre libre si se le pregunta: el proyecto no compila, y lo dice (RENAME-045)',
          j.get('applicable') is True and j.get('compilerChecked') is False and mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT'), (mc.ids(r), r[:300]))

    # ---- N10: ...y las dudas del motor se quedan sin preguntar al compilador, y se dice
    b = proyecto('barata_y_dudas', {
        'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UX in 'UX.pas'", '', '  Writeln(Suma(1, 2) + X1);'), 'App/UA.pas': ua2,
        'App/UX.pas': UNI % ('UX', 'type\n  TX = class\n    function Suma: Integer;\n  end;\nfunction X1: Integer;',
                             'uses UA;\nfunction TX.Suma: Integer;\nbegin\n  Result := 0;\nend;\nfunction X1: Integer;\nbegin\n  Result := Suma(1, 2);\nend;')})
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Otra', 'preview')
    dudas = [x for x in j.get('blockers') or [] if mc.es(x, 'SR_RENAME_HOMONYMS_FMT') or mc.es(x, 'SR_RENAME_UNVERIFIED_FMT')]
    check('N10 una negativa sin compilar y dudas del motor: las dos niegan, y RENAME-048 dice que al compilador no se le pregunto',
          j.get('applicable') is False and any(mc.es(x, 'SR_RENAME_COLLISION_FMT') for x in j.get('blockers') or []) and bool(dudas)
          and mc.es(r, 'SN_RENAME_COMPILADOR_SIN_PREGUNTAR') and not mc.es(r, 'SN_RENAME_RESUELTOS_FMT'), (mc.ids(r), j.get('blockers')))
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total', 'preview')
    check('N10 ...y con un nombre libre el compilador las resuelve (RENAME-046), sin RENAME-048',
          j.get('applicable') is True and mc.es(r, 'SN_RENAME_RESUELTOS_FMT') and not mc.es(r, 'SN_RENAME_COMPILADOR_SIN_PREGUNTAR'),
          (mc.ids(r), j.get('blockers')))

    # ---- N11: N5, y el proyecto del rename llega a la unidad compartida por su search path
    b = proyecto('grupo_sp', {
        'Comun/UShared.pas': UNI % ('UShared', 'function Dame: Integer;', 'uses UConfig;\nfunction Dame: Integer;\nbegin\n  Result := Valor * 10;\nend;'),
        'Uno/UConfig.pas': UNI % ('UConfig', 'function Valor: Integer;', 'function Valor: Integer;\nbegin\n  Result := 1;\nend;'),
        'Dos/UConfig.pas': UNI % ('UConfig', 'function Valor: Integer;', 'function Valor: Integer;\nbegin\n  Result := 2;\nend;'),
        'Uno/P1.dpr': PROG % ('P1', "UShared,\n  UConfig in 'UConfig.pas'", '', '  Writeln(Dame);'),
        'Dos/P2.dpr': PROG % ('P2', "UShared in '..\\Comun\\UShared.pas',\n  UConfig in 'UConfig.pas'", '', '  Writeln(Dame);')},
        progs=(('Uno/P1.dpr', ['..\\Comun']), ('Dos/P2.dpr', [])))
    arnes.grupo(b, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr'])
    j, r = renombra(b, ('Uno/UConfig.pas', 'function Valor', 'Valor'), 'Cifra')
    dichos = [(h.get('project'), os.path.basename(h.get('path', h.get('file', ''))), h.get('says', '')) for h in j.get('compilerFindings', [])]
    check('N11 un fichero que trae el compilador (la unidad compartida, por el search path): el otro proyecto que lo compila tambien, lo que le rompe '
          'se dice, y de la linea que cambia no se dice que se queda (RENAME-024)',
          j.get('applied') is True and 'Cifra * 10' in lee(b, 'Comun/UShared.pas') and
          any(q == 'P2.dproj' and f == 'UShared.pas' and 'E2003' in d for q, f, d in dichos) and
          not mc.es(r, 'SN_RENAME_HOMONIMOS_DE_SU_PROYECTO_FMT'), (dichos, j.get('warnings'), r[:400]))

    # ---- N12: un campo que se llama como una rutina de la RTL
    b = proyecto('campo_rtl', {'App/P.dpr': PROG % ('P', "System.SysUtils,\n  UCR in 'UCR.pas'", 'var\n  C: TC1;\n', "  C := TC1.Create;\n  C.Pon;\n  Writeln(C.Lee > 0, ' ', Sello > 0);"),
        'App/UCR.pas': UNI % ('UCR', 'uses\n  System.SysUtils;\ntype\n  TC1 = class\n  private\n    Now: TDateTime;\n  public\n    procedure Pon;\n    function Lee: TDateTime;\n  end;\nfunction Sello: TDateTime;',
                              'procedure TC1.Pon;\nbegin\n  Now := 5;\nend;\nfunction TC1.Lee: TDateTime;\nbegin\n  Result := Now;\nend;\nfunction Sello: TDateTime;\nbegin\n  Result := Now;\nend;')})
    j, r = renombra(b, ('App/UCR.pas', '    Now: TDateTime;', 'Now'), 'Momento')
    u = lee(b, 'App/UCR.pas')
    check('N12 un campo que se llama como una rutina de la RTL: cambian el campo y sus dos usos, el de la RTL se queda, y compila',
          j.get('applied') is True and u.count('Momento') == 3 and 'function Sello: TDateTime;\nbegin\n  Result := Now;' in u and
          arnes.compila(b, 'App/P.dpr', [])[0] == 'TRUE TRUE', (u[-260:], r[:300]))

    # ---- N13: una local de una unidad suelta, con un proyecto al lado que no compila
    b = proyecto('suelta_local', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas'", '', '  Writeln(Suma(1, 2));'),
        'App/UA.pas': UA.replace('  Result := A + B;', '  EstoNoExiste(1);\n  Result := A + B;'),
        'App/sub/ULibre.pas': UNI % ('ULibre', 'function Tres(N: Integer): Integer;',
                                     'function Tres(N: Integer): Integer;\nvar\n  Aux: Integer;\nbegin\n  Aux := N * 3;\n  Result := Aux;\nend;')})
    j, r = renombra(b, ('App/sub/ULibre.pas', 'Aux: Integer', 'Aux'), 'Tmp')
    check('N13 una local de una unidad que ningun proyecto compila: aplicada, sin compilar el proyecto de al lado (que no compila: no hay RENAME-045)',
          j.get('applied') is True and lee(b, 'App/sub/ULibre.pas').count('Tmp') == 3 and not mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT'), r[:400])

    # ---- N14: un tocayo que solo compila otro proyecto del grupo
    b = proyecto('grupo_nc', {'Uno/P1.dpr': PROG % ('P1', "UConfig in 'UConfig.pas'", '', '  Writeln(Valor);'),
        'Uno/UConfig.pas': UNI % ('UConfig', 'function Valor: Integer;', 'function Valor: Integer;\nbegin\n  Result := 1;\nend;'),
        'Uno/Sub/P3.dpr': PROG % ('P3', "UB3 in 'UB3.pas'", '', '  Writeln(Cuenta);'),
        'Uno/Sub/lib3/UA3.pas': UNI % ('UA3', 'type\n  TCfg = class\n  public\n    Valor: Integer;\n  end;', ''),
        'Uno/Sub/UB3.pas': UNI % ('UB3', 'function Cuenta: Integer;', 'uses UA3;\nfunction Cuenta: Integer;\nvar\n  C: TCfg;\nbegin\n  C := TCfg.Create;\n  C.Valor := 7;\n  Result := C.Valor;\nend;')},
        progs=(('Uno/P1.dpr', []), ('Uno/Sub/P3.dpr', ['lib3'])))
    arnes.grupo(b, 'Los2.groupproj', ['Uno/P1.dpr', 'Uno/Sub/P3.dpr'])
    j, r = renombra(b, ('Uno/UConfig.pas', 'function Valor', 'Valor'), 'Cifra')
    check('N14 un miembro del mismo nombre en un fichero que solo compila otro proyecto del grupo no niega: lo juzga su motor',
          j.get('applied') is True and lee(b, 'Uno/Sub/UB3.pas').count('C.Valor') == 2 and arnes.compila(b, 'Uno/P1.dpr', [])[0] == '1', r[:500])

    # ---- N15: de que rutina es una local, tras una con un begin en cada rama de un IFDEF y un tipo
    ulost = ('unit ULost;\ninterface\nprocedure A;\nprocedure B;\nprocedure C;\nimplementation\nprocedure A;\nbegin\n{$IFDEF MSWINDOWS}\n  if ParamCount > 0 then\n  begin\n'
             "{$ELSE}\n  if ParamCount > 1 then\n  begin\n{$ENDIF}\n    Writeln('a');\n  end;\nend;\ntype\n  TLocal = class(TObject)\n  private\n    FX: Integer;\n  end;\n"
             "procedure B;\nvar\n  Cuenta: Integer;\nbegin\n  Cuenta := 1;\n  Writeln(Cuenta);\nend;\nprocedure C;\nvar\n  Cuenta: string;\nbegin\n  Cuenta := 'c';\n  Writeln(Cuenta);\nend;\nend.\n")
    b = proyecto('ramas', {'App/P.dpr': PROG % ('P', "ULost in 'ULost.pas'", '', '  A;\n  B;\n  C;'), 'App/ULost.pas': ulost})
    j, r = renombra(b, ('App/ULost.pas', '  Cuenta: Integer;', 'Cuenta'), 'Numero')
    en = j.get('localTo') or {}
    ini = ulost[:ulost.index('procedure B;\nvar')].count('\n') + 1
    check('N15 la local de una rutina, detras de otra con un begin en cada rama de un IFDEF y de un tipo: es de la suya, y la tocaya se queda',
          j.get('applied') is True and (en.get('fromLine'), en.get('toLine')) == (ini, ini + 6) and lee(b, 'App/ULost.pas').count('Numero') == 3, (en, ini, r[:400]))

    # ---- N16: un alias de un tipo de la RTL; y con otro alias del mismo nombre en otra unidad
    alias = lambda u, f: UNI % (u, 'type\n  TIdent = Integer;\nfunction %s(A: TIdent): TIdent;' % f,
                                'function %s(A: TIdent): TIdent;\nvar\n  L: TIdent;\nbegin\n  L := A;\n  Result := L;\nend;' % f)
    b = proyecto('alias', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas'", '', '  Writeln(Dame(7));'), 'App/UA.pas': alias('UA', 'Dame')})
    j, r = renombra(b, ('App/UA.pas', '  TIdent = ', 'TIdent'), 'TClave')
    check('N16 un alias de un tipo de la RTL: cambian su declaracion y sus cinco usos, y compila',
          j.get('applied') is True and lee(b, 'App/UA.pas').count('TClave') == 6 and arnes.compila(b, 'App/P.dpr', [])[0] == '7',
          (lee(b, 'App/UA.pas')[-200:], r[:400]))
    b = proyecto('alias2', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas'", '', '  Writeln(Dame(7), Toma(8));'),
                            'App/UA.pas': alias('UA', 'Dame'), 'App/UB.pas': alias('UB', 'Toma')})
    j, r = renombra(b, ('App/UA.pas', '  TIdent = ', 'TIdent'), 'TClave')
    check('N16 ...con otro alias del mismo nombre y del mismo tipo en otra unidad: negado (RENAME-017), sin escribir nada',
          j.get('applied') is False and any(mc.es(x, 'SR_RENAME_HOMONYMS_FMT') for x in j.get('blockers', [])) and
          lee(b, 'App/UA.pas').count('TIdent') == 6 and lee(b, 'App/UB.pas').count('TIdent') == 6, (j.get('applied'), j.get('blockers')))

    # ---- N17: un form suelto, con un proyecto al lado que no compila
    b = proyecto('form_suelto', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas'", '', '  Writeln(Suma(1, 2));'),
        'App/UA.pas': UA.replace('  Result := A + B;', '  EstoNoExiste(1);\n  Result := A + B;'),
        'App/sub/UFormLibre.pas': 'unit UFormLibre;\ninterface\nuses\n  Vcl.Forms;\ntype\n  TFormLibre = class(TForm)\n  end;\nvar\n  FormLibre: TFormLibre;\nimplementation\n{$R *.dfm}\nend.\n',
        'App/sub/UFormLibre.dfm': 'object FormLibre: TFormLibre\n  Left = 0\n  Top = 0\n  Caption = \'Libre\'\nend\n'})
    j, r = renombra(b, ('App/sub/UFormLibre.pas', '  TFormLibre = class', 'TFormLibre'), 'TFormOtro')
    check('N17 la clase de un form suelto: aplicada con su form, sin compilar el proyecto de al lado (que no compila: no hay RENAME-045)',
          j.get('applied') is True and lee(b, 'App/sub/UFormLibre.dfm').startswith('object FormOtro: TFormOtro') and
          mc.es(r, 'SN_RENAME_SIN_PROYECTO_FMT') and not mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT'), r[:500])

    # ---- N18: una clase con otra del mismo nombre en otra unidad, las dos con sus metodos (la generica, sin un
    # TPar<string>.Create: de ese uso el indice no dice nada, y se niega con razon)
    par = lambda u, n: UNI % (u, 'type\n  TPar<T> = class\n    function Dame(const V: T): Integer;\n  end;\n  TSolo = class\n    function Dame: Integer;\n  end;\nfunction Prueba%d: Integer;' % n,
                              'function TPar<T>.Dame(const V: T): Integer;\nbegin\n  Result := %d;\nend;\nfunction TSolo.Dame: Integer;\nbegin\n  Result := %d;\nend;\n'
                              'function Prueba%d: Integer;\nvar\n  G: TPar<string>;\nbegin\n  G := nil;\n  Result := G.Dame(\'\') + TSolo.Create.Dame;\nend;' % (n, n * 10, n))
    b = proyecto('homonimas', {'App/P.dpr': PROG % ('P', "UHA in 'UHA.pas',\n  Otra.UHB in 'Otra.UHB.pas'", '', '  Writeln(Prueba1, Prueba2);'),
                               'App/UHA.pas': par('UHA', 1), 'App/Otra.UHB.pas': par('Otra.UHB', 2)})
    otra = lee(b, 'App/Otra.UHB.pas')
    for que, aguja, viejo, nuevo in (('una generica', '  TPar<T> = class', 'TPar', 'TDuo'), ('una clase', '  TSolo = class', 'TSolo', 'TUna')):
        j, r = renombra(b, ('App/UHA.pas', aguja, viejo), nuevo)
        u = lee(b, 'App/UHA.pas')
        check('N18 %s con otra del mismo nombre en otra unidad, las dos con sus metodos: cambia la suya (tres sitios), la otra se queda, y compila' % que,
              j.get('applied') is True and u.count(nuevo) == 3 and viejo not in u and lee(b, 'App/Otra.UHB.pas') == otra and
              arnes.compila(b, 'App/P.dpr', [])[0] == '1122', (j.get('blockers'), r[:400]))

    # ---- N19: las dos homonimas, nombradas con su unidad delante (UHA.TPieza, Otra.UHB.TPieza)
    pza = lambda u, n: UNI % (u, 'type\n  TPieza = class\n    function Dice: Integer;\n  end;', 'function TPieza.Dice: Integer;\nbegin\n  Result := %d;\nend;' % n)
    uusa = UNI % ('UUsa', 'uses\n  System.Generics.Collections, UHA, Otra.UHB;\ntype\n  THija = class(UHA.TPieza)\n  end;\n  TVarias = array of Otra.UHB.TPieza;\n'
                          'var\n  A: UHA.TPieza;\n  B: Otra.UHB.TPieza;\n  L: TList<UHA.TPieza>;\nfunction Cuenta(X: TObject): Integer;',
                  'function Cuenta(X: TObject): Integer;\nbegin\n  if X is UHA.TPieza then\n    Result := UHA.TPieza(X).Dice\n  else if X is Otra.UHB.TPieza then\n'
                  '    Result := (X as Otra . UHB . TPieza).Dice\n  else\n    Result := 0;\nend;\ninitialization\n  A := UHA.TPieza.Create;\n  B := Otra.UHB.TPieza.Create;')
    umas = UNI % ('UMas', 'uses\n  UHA, Otra.UHB;\nvar\n  M: UHA.TPieza;\n  N: Otra.UHB.TPieza;', '')
    for que, unidad, suyas, ajenas in (('la de una unidad', 'UHA', 6, 5), ('la de una unidad con punto', 'Otra.UHB', 5, 6)):
        b = proyecto('calificadas_' + unidad.replace('.', '_'), {
            'App/P.dpr': PROG % ('P', "UHA in 'UHA.pas',\n  Otra.UHB in 'Otra.UHB.pas',\n  UUsa in 'UUsa.pas',\n  UMas", '', '  Writeln(Cuenta(A), Cuenta(B), Cuenta(THija.Create));'),
            'App/UHA.pas': pza('UHA', 1), 'App/Otra.UHB.pas': pza('Otra.UHB', 2), 'App/UUsa.pas': uusa, 'Lib/UMas.pas': umas},
            progs=(('App/P.dpr', ['..\\Lib']),))
        j, r = renombra(b, ('App/%s.pas' % unidad, '  TPieza = class', 'TPieza'), 'TFicha')
        u, m = lee(b, 'App/UUsa.pas'), lee(b, 'Lib/UMas.pas')
        check('N19 %s, nombrada con su unidad delante, y otra del mismo nombre: cambian sus usos (tambien en lo que se alcanza por el search path), la otra se queda, y compila' % que,
              j.get('applied') is True and u.count('TFicha') == suyas and u.count('TPieza') == ajenas and m.count('TFicha') == 1 and
              m.count('TPieza') == 1 and unidad + '.TFicha' in m and arnes.compila(b, 'App/P.dpr', ['..\\Lib'])[0] == '121', (j.get('blockers'), u, m, r[:600]))
    # ...y el nombre de delante no se toma por el suyo: una variable que se llama como su campo
    ureg = UNI % ('UReg', 'type\n  TReg = record\n    Valor: Integer;\n  end;\nvar\n  Valor: TReg;', '')
    for que, aguja, queda in (('la variable', '  Valor: TReg;', 'Cosa.Valor'), ('el campo', '    Valor: Integer;', 'Valor.Cosa')):
        b = proyecto('como_su_campo_' + queda.replace('.', '_'), {'App/P.dpr': PROG % ('P', "UReg in 'UReg.pas'", '', '  Valor.Valor := 7;\n  Writeln(Valor.Valor);'), 'App/UReg.pas': ureg})
        antes = lee(b, 'App/P.dpr')
        j, r = renombra(b, ('App/UReg.pas', aguja, 'Valor'), 'Cosa')
        p = lee(b, 'App/P.dpr')
        check('N19 %s de Valor.Valor, que se llaman igual: cambia lo suyo y nada mas, o se niega sin escribir' % que,
              p.count(queda) == 2 and arnes.compila(b, 'App/P.dpr', [])[0] == '7' if j.get('applied') else p == antes, (j.get('blockers'), p, r[:400]))

    # ---- N20: variables en linea que se llaman como el campo
    ucaja = UNI % ('UCaja', 'type\n  TCaja = class\n  public\n    Partes: Integer;\n    function Suma: Integer;\n  end;',
                   'function TCaja.Suma: Integer;\nbegin\n  Result := Partes;\n  begin\n    var Partes := 5;\n    Result := Result + Partes;\n  end;\n  Result := Result + Partes;\nend;')
    usa = lambda k, c: 'procedure Usa%d(C: TCaja);\nbegin\n%s\nend;\n' % (k, c)
    uinl = UNI % ('UInl', 'uses\n  System.SysUtils, UCaja;\n' + ''.join('procedure Usa%d(C: TCaja);\n' % k for k in range(1, 6)),
                  usa(1, '  var Partes := 3;\n  Write(Partes, C.Partes);') + usa(2, '  var Otra, Partes: Integer;\n  Otra := 1;\n  Partes := Otra;\n  Write(Partes, C.Partes);') +
                  usa(3, '  for var Partes in [1, 2] do\n    Write(Partes, C.Partes);') + usa(4, '  const Partes = 7;\n  Write(Partes, C.Partes);') +
                  usa(5, '  var P: TProc := procedure begin var Partes := 9; Write(Partes, C.Partes); end;\n  P();\n  with C do\n    Writeln(Partes);'))
    b = proyecto('en_linea', {'App/P.dpr': PROG % ('P', "UCaja in 'UCaja.pas',\n  UInl in 'UInl.pas'", '',
                                                   '  var K := TCaja.Create;\n  K.Partes := 1;\n  Usa1(K);\n  Usa2(K);\n  Usa3(K);\n  Usa4(K);\n  Usa5(K);\n  Writeln(K.Suma);'),
                              'App/UCaja.pas': ucaja, 'App/UInl.pas': uinl})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    j, r = renombra(b, ('App/UCaja.pas', '    Partes: Integer', 'Partes'), 'Trozos')
    c, u = lee(b, 'App/UCaja.pas'), lee(b, 'App/UInl.pas')
    check('N20 un campo con variables en linea de su nombre (en otra unidad, y una que lo tapa en su clase): cambian el campo y sus usos, ellas se quedan, y escribe lo mismo',
          j.get('applied') is True and c.count('Trozos') == 3 and c.count('Partes') == 2 and u.count('C.Trozos') == 5 and 'C.Partes' not in u and
          'Writeln(Trozos)' in u and u.count('Partes') == 11 and antes.startswith('311') and arnes.compila(b, 'App/P.dpr', [])[0] == antes, (j.get('blockers'), antes, c, u, r[:400]))
    b = proyecto('en_linea_constante', {'App/P.dpr': PROG % ('P', "UTop in 'UTop.pas',\n  UInl in 'UInl.pas'", '', '  Usa;'),
                                        'App/UTop.pas': UNI % ('UTop', 'const\n  TOPE = 3;\nfunction Doble(A: Integer = TOPE): Integer;', 'function Doble(A: Integer): Integer;\nbegin\n  Result := A * 2 + TOPE;\nend;'),
                                        'App/UInl.pas': UNI % ('UInl', 'uses\n  UTop;\nprocedure Usa;', 'procedure Usa;\nbegin\n  Write(TOPE);\n  var Tope := 5;\n  Writeln(Tope, Doble);\nend;')})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    j, r = renombra(b, ('App/UTop.pas', '  TOPE = 3', 'TOPE'), 'LIMITE')
    t, u = lee(b, 'App/UTop.pas'), lee(b, 'App/UInl.pas')
    check('N20 ...y una constante, de la que dcc tampoco apunta nada: cambian ella y sus usos, y la variable en linea se queda',
          j.get('applied') is True and t.count('LIMITE') == 3 and 'TOPE' not in t and 'Write(LIMITE)' in u and u.count('Tope') == 2 and
          antes == '359' and arnes.compila(b, 'App/P.dpr', [])[0] == antes, (j.get('blockers'), antes, t, u, r[:400]))
    ugen = UNI % ('UGen', 'type\n  TGen<T> = class\n  public\n    Partes: T;\n  end;', '')
    b = proyecto('en_linea_generica', {'App/P.dpr': PROG % ('P', "UGen in 'UGen.pas'", '', '  var G := TGen<Integer>.Create;\n  var Partes := 3;\n  G.Partes := 4;\n  Writeln(Partes, G.Partes);'), 'App/UGen.pas': ugen})
    antes = lee(b, 'App/P.dpr')
    j, r = renombra(b, ('App/UGen.pas', '    Partes: T', 'Partes'), 'Trozos')
    p = lee(b, 'App/P.dpr')
    check('N20 ...y el campo de una generica por su instancia, junto a una de esas: lo cambia entero o se niega sin escribir',
          p.count('G.Trozos') == 2 and arnes.compila(b, 'App/P.dpr', [])[0] == '34' if j.get('applied') else p == antes and 'Trozos' not in lee(b, 'App/UGen.pas'), (j.get('blockers'), p, r[:400]))

    # ---- E1: el metodo de una interfaz, con cuatro tocayos declarados detras
    una = '  %s = interface\n    procedure Ejecuta;\n    function Lee: Integer;\n    property Valor: Integer read Lee;\n  end;\n'
    uitf = ('unit UItf;\ninterface\ntype\n' + ''.join(una % n for n in ('IUno', 'IDos', 'ITres', 'ICuatro', 'ICinco')) +
            'procedure Usa(const A: IUno; const E: ICinco);\nimplementation\nprocedure Usa(const A: IUno; const E: ICinco);\nbegin\n'
            '  A.Ejecuta;\n  Writeln(A.Valor);\n  E.Ejecuta;\n  Writeln(E.Valor);\nend;\nend.\n')
    b = proyecto('interfaces', {'App/P.dpr': PROG % ('P', "UItf in 'UItf.pas'", '', '  Usa(nil, nil);'), 'App/UItf.pas': uitf})
    f = os.path.join(b, 'App', 'UItf.pas')
    for que, aguja, ident in (('el metodo', '    procedure Ejecuta;', 'Ejecuta'), ('la propiedad', '    property Valor', 'Valor')):
        l, c = sitio(uitf, aguja, ident)
        d = mc.como_json(motor('delphi_definition', {'path': f, 'line': l, 'character': c})) or {}
        check('E1 %s de la PRIMERA de cinco interfaces que declaran uno igual: definition da su linea' % que,
              d.get('line') == l + 1 and d.get('name') == ident, d)

    # ---- E2: hover de un metodo con la cabecera en dos lineas
    uhov = ('unit UHov;\ninterface\nuses\n  System.SysUtils;\ntype\n  TCaja = class\n    function Saca(Cual: Integer;\n      Fuerza: Boolean): string;\n  end;\n'
            'procedure Usa(C: TCaja);\nimplementation\nfunction TCaja.Saca(Cual: Integer;\n  Fuerza: Boolean): string;\nbegin\n  Result := IntToStr(Cual);\nend;\n'
            'procedure Usa(C: TCaja);\nbegin\n  Writeln(C.Saca(6, True));\nend;\nend.\n')
    b = proyecto('cabecera', {'App/P.dpr': PROG % ('P', "UHov in 'UHov.pas'", '', '  Usa(nil);'), 'App/UHov.pas': uhov})
    l, c = sitio(uhov, 'C.Saca(6', 'Saca')
    h = motor('delphi_hover', {'path': os.path.join(b, 'App', 'UHov.pas'), 'line': l, 'character': c})
    # (y la linea, la del nombre: decia la segunda, donde el motor enlaza - la matriz del motor, esa noche -)
    check('E2 hover de la llamada a un metodo con la cabecera en dos lineas: su firma entera, en la linea de su nombre, sin LSP-067',
          'Fuerza: Boolean): string' in h and not mc.es(h, 'SN_HOVER_DE_OTRA_DECLARACION_FMT') and
          h.startswith('UHov.pas:%d ' % (sitio(uhov, 'function TCaja.Saca', 'Saca')[0] + 1)), h[:400])

    # ---- E3: definition de una rutina con un tipo que falta
    uerr = ('unit UErr;\ninterface\nuses\n  System.SysUtils;\nprocedure Llama;\nimplementation\nprocedure Pinta(Cual: TNoHay);\nbegin\nend;\n'
            'function Mide(Cuanto: Integer): TNoHay;\nbegin\nend;\nprocedure Llama;\nbegin\n  Pinta(nil);\n  Mide(1);\nend;\nend.\n')
    b = proyecto('sin_tipo', {'App/P.dpr': PROG % ('P', "UErr in 'UErr.pas'", '', '  Llama;'), 'App/UErr.pas': uerr})
    f = os.path.join(b, 'App', 'UErr.pas')
    for que, aguja, ident, cabecera in (('un parametro', '  Pinta(nil);', 'Pinta', 'procedure Pinta('), ('un resultado', '  Mide(1);', 'Mide', 'function Mide(')):
        l, c = sitio(uerr, aguja, ident)
        d = mc.como_json(motor('delphi_definition', {'path': f, 'line': l, 'character': c})) or {}
        check('E3 definition desde el uso de una rutina con %s de un tipo que falta: su cabecera' % que,
              d.get('line') == sitio(uerr, cabecera, ident)[0] + 1, d)

    # ---- N21: el alias homonimo de una unidad de fachada
    fua = UNI % ('UA', 'type\n  TPieza = class\n    function Vale: Integer;\n  end;', 'function TPieza.Vale: Integer;\nbegin\n  Result := 7;\nend;')
    fuc = UNI % ('UC', 'uses UB;\ntype\n  THija = class(TPieza)\n    F: TPieza;\n  end;\nfunction Cuenta(P: TPieza): Integer;',
                 'function Cuenta(P: TPieza): Integer;\nvar\n  X: TPieza;\n  Y: UB.TPieza;\nbegin\n  X := TPieza.Create;\n  Y := UB.TPieza(X);\n'
                 '  Result := Y.Vale + Ord(P is TPieza);\n  X.Free;\nend;')
    fud = UNI % ('UD', 'uses UB;\ntype\n  TPieza = UB.TPieza;\nvar\n  Z: TPieza;', '')
    usan = "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UC in 'UC.pas',\n  UD in 'UD.pas'"
    for que, nombre, ub, en, cambian, dice in (
            ('el alias', 'fachada_alias', 'TPieza = // la de UA\n    UA.TPieza;', 'UB', {'UA': 0, 'UB': 1, 'UC': 9, 'UD': 1, 'P': 1}, '15'),
            ('la clase de detras', 'fachada_clase', 'TPieza = UA.TPieza;', 'UA', {'UA': 2, 'UB': 1, 'UC': 0, 'UD': 0, 'P': 2}, '15'),
            ('(guarda) una clase que hereda de su homonima', 'fachada_hereda', 'TPieza = class(UA.TPieza)\n  end;', 'UB', {'UA': 0, 'UB': 1, 'UC': 9, 'UD': 1, 'P': 1}, '15')):
        b = proyecto(nombre, {'App/P.dpr': PROG % ('P', usan, 'var\n  A: UA.TPieza;\n', '  A := UA.TPieza.Create;\n  Writeln(A.Vale + Cuenta(UB.TPieza.Create));'),
                              'App/UA.pas': fua, 'App/UB.pas': UNI % ('UB', 'uses UA;\ntype\n  ' + ub, ''), 'App/UC.pas': fuc, 'App/UD.pas': fud})
        antes = arnes.compila(b, 'App/P.dpr', [])[0]
        j, r = renombra(b, ('App/%s.pas' % en, '  TPieza =', 'TPieza'), 'TFicha')
        hay = {u: lee(b, 'App/%s.%s' % (u, 'dpr' if u == 'P' else 'pas')).count('TFicha') for u in cambian}
        check('N21 %s, en una fachada con otra detras: cambian los suyos y nada mas, y compila y escribe lo mismo' % que,
              antes == dice and j.get('applied') is True and j.get('compilerChecked') is True and hay == cambian and
              arnes.compila(b, 'App/P.dpr', [])[0] == dice, (antes, hay, j.get('blockers'), r[:600]))
    b = proyecto('fachada_rtl', {'App/P.dpr': PROG % ('P', "UB in 'UB.pas',\n  UC in 'UC.pas',\n  UX in 'UX.pas'", '', '  Writeln(Cuenta);'),
                                 'App/UX.pas': UNI % ('UX', 'uses System.Classes;\nprocedure Llena(L: TStringList);', 'procedure Llena(L: TStringList);\nvar\n  M: TStringList;\nbegin\n  M := TStringList.Create;\n  M.Free;\nend;'),
                                 'App/UB.pas': UNI % ('UB', 'uses System.Classes;\ntype\n  TStringList = System.Classes.TStringList;', ''),
                                 'App/UC.pas': UNI % ('UC', 'uses UB;\nfunction Cuenta: Integer;', "function Cuenta: Integer;\nvar\n  L: TStringList;\nbegin\n  L := TStringList.Create;\n  L.Add('a');\n  Result := L.Count;\n  L.Free;\nend;")})
    j, r = renombra(b, ('App/UB.pas', '  TStringList =', 'TStringList'), 'TLineas')
    check('N21 ...y el alias de un tipo de Delphi con su mismo nombre: cambian el alias y sus dos usos, lo que usa el de Delphi se queda, y compila',
          j.get('applied') is True and lee(b, 'App/UB.pas').count('TLineas = System.Classes.TStringList;') == 1 and
          'TLineas' not in lee(b, 'App/UX.pas') and
          lee(b, 'App/UC.pas').count('TLineas') == 2 and arnes.compila(b, 'App/P.dpr', [])[0] == '1', (j.get('blockers'), lee(b, 'App/UC.pas'), r[:600]))

    # ...con una directiva que elige, y el de una rutina, que tapa al TPieza de otra unidad
    fuz = UNI % ('UZ', 'type\n  TPieza = class\n    class function Vale: Integer;\n  end;', 'class function TPieza.Vale: Integer;\nbegin\n  Result := 9;\nend;')
    ful = UNI % ('UL', 'uses UA, UZ;\nfunction Cuenta: Integer;', 'function Cuenta: Integer;\ntype\n  TPieza = UA.TPieza;\nvar\n  X: TPieza;\nbegin\n'
                 '  X := TPieza.Create;\n  Result := X.Vale * 10 + TPieza.Vale;\n  X.Free;\nend;')
    fua2 = fua.replace('    function Vale', '    class function Vale').replace('function TPieza.Vale', 'class function TPieza.Vale')
    fub2 = UNI % ('UB', 'uses UA;\ntype\n  TPieza = {$IFDEF NADIE}Integer{$ELSE}UA.TPieza{$ENDIF};', '')
    fuc2 = UNI % ('UC', 'uses UB;\nfunction Cuenta: Integer;', 'function Cuenta: Integer;\nvar\n  X: TPieza;\nbegin\n  X := TPieza.Create;\n  Result := X.Vale * 11;\n  X.Free;\nend;')
    for que, nombre, mas, usan, en, u, suyos in (
            ('con una directiva en medio, el alias', 'fachada_directiva_a', {'App/UB.pas': fub2, 'App/UC.pas': fuc2}, "UB in 'UB.pas',\n  UC in 'UC.pas'", 'UB', 'UC', 2),
            ('con una directiva en medio, la clase', 'fachada_directiva_c', {'App/UB.pas': fub2, 'App/UC.pas': fuc2}, "UB in 'UB.pas',\n  UC in 'UC.pas'", 'UA', 'UC', 0),
            ('local de una rutina, el alias', 'fachada_local_a', {'App/UZ.pas': fuz, 'App/UL.pas': ful}, "UZ in 'UZ.pas',\n  UL in 'UL.pas'", 'UL', 'UL', 4),
            ('local de una rutina, la clase', 'fachada_local_c', {'App/UZ.pas': fuz, 'App/UL.pas': ful}, "UZ in 'UZ.pas',\n  UL in 'UL.pas'", 'UA', 'UL', 1)):
        b = proyecto(nombre, dict(mas, **{'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  " + usan, '', '  Writeln(Cuenta);'), 'App/UA.pas': fua2}))
        antes = arnes.compila(b, 'App/P.dpr', [])[0]
        j, r = renombra(b, ('App/%s.pas' % en, '  TPieza =', 'TPieza'), 'TFicha')
        check('N21 %s: cambian los suyos y nada mas, compila y escribe lo mismo' % que,
              antes == '77' and j.get('applied') is True and j.get('compilerChecked') is True and lee(b, 'App/%s.pas' % u).count('TFicha') == suyos and
              arnes.compila(b, 'App/P.dpr', [])[0] == '77', (antes, j.get('blockers'), lee(b, 'App/%s.pas' % u), r[:600]))

    # ...y en un grupo, donde solo un proyecto compila la fachada: del alias habla el motor de ESE
    usa = 'uses %s;\nfunction Cuenta: Integer;\nvar\n  X: TPieza;\nbegin\n  X := TPieza.Create;\n  Result := X.Vale;\n  X.Free;\nend;'
    b = proyecto('fachada_grupo', {'Comun/UA.pas': fua, 'Comun/UB.pas': UNI % ('UB', 'uses UA;\ntype\n  TPieza = UA.TPieza;', ''),
                                   'Uno/UC.pas': UNI % ('UC', 'function Cuenta: Integer;', usa % 'UB'), 'Dos/UD.pas': UNI % ('UD', 'function Cuenta: Integer;', usa % 'UA'),
                                   'Uno/P1.dpr': PROG % ('P1', "UA in '..\\Comun\\UA.pas',\n  UB in '..\\Comun\\UB.pas',\n  UC in 'UC.pas'", '', '  Writeln(Cuenta);'),
                                   'Dos/P2.dpr': PROG % ('P2', "UA in '..\\Comun\\UA.pas',\n  UD in 'UD.pas'", '', '  Writeln(Cuenta);')},
                 progs=(('Uno/P1.dpr', []), ('Dos/P2.dpr', [])))
    arnes.grupo(b, 'Los2.groupproj', ['Uno/P1.dpr', 'Dos/P2.dpr'])
    j, r = renombra(b, ('Comun/UA.pas', '  TPieza =', 'TPieza'), 'TFicha')
    check('N21 la clase, en un grupo donde solo un proyecto usa la fachada: cambian los suyos en los dos, y los dos compilan',
          j.get('applied') is True and lee(b, 'Uno/UC.pas').count('TFicha') == 0 and lee(b, 'Dos/UD.pas').count('TFicha') == 2 and
          arnes.compila(b, 'Uno/P1.dpr', [])[0] == '7' and arnes.compila(b, 'Dos/P2.dpr', [])[0] == '7', (j.get('blockers'), lee(b, 'Uno/UC.pas'), r[:600]))

    # ---- E7: lo que E6 no puede estropear
    uno = UNI % ('UNodo', 'type\n  TNodo = class;\n  TEnlace = record\n    Sig: TNodo;\n  end;\n  TNodo = class(TObject) public Hijo: TNodo; function Vale: Integer; end;\nfunction Cuenta: Integer;',
                 'function TNodo.Vale: Integer;\nbegin\n  Result := 4;\nend;\nfunction Cuenta: Integer;\nvar\n  N: TNodo;\nbegin\n  N := TNodo.Create;\n  N.Hijo := TNodo.Create;\n  Result := N.Vale + N.Hijo.Vale;\nend;')
    uge = UNI % ('UGen', 'type\n  TCosa = class\n    function Cuenta<T>(const Datos: TArray<T> = nil): Integer;\n  end;', 'function TCosa.Cuenta<T>(const Datos: TArray<T>): Integer;\nbegin\n  Result := Length(Datos) + 4;\nend;')
    for que, nombre, u, texto, cuerpo, en, nuevo, cambian in (
            ('una clase con un solo metodo y su forward', 'e7_nodo', 'UNodo', uno, '  Writeln(Cuenta);', ('App/UNodo.pas', 'TNodo = class(TObject)', 'TNodo'), 'TRama', 8),
            ('un metodo generico con un parametro por defecto, desde su implementacion', 'e7_generico', 'UGen', uge, '  Writeln(TCosa.Create.Cuenta<Integer> + TCosa.Create.Cuenta<string>);',
             ('App/UGen.pas', 'function TCosa.Cuenta<T>', 'Cuenta'), 'Total', 2)):
        b = proyecto(nombre, {'App/P.dpr': PROG % ('P', "%s in '%s.pas'" % (u, u), '', cuerpo), 'App/%s.pas' % u: texto})
        j, r = renombra(b, en, nuevo)
        check('E7 (guarda) %s: cambia entera, y compila' % que,
              j.get('applied') is True and lee(b, 'App/%s.pas' % u).count(nuevo) == cambian and arnes.compila(b, 'App/P.dpr', [])[0] == '8',
              (j.get('blockers'), lee(b, 'App/%s.pas' % u), r[:500]))

    # ---- E8: un nombre con &
    uam = UNI % ('UAmp', 'type\n  TCosa = class\n    &Type: Integer;\n    function Doble: Integer;\n  end;', 'function TCosa.Doble: Integer;\nbegin\n  Result := &Type + Self.&Type;\nend;')
    b = proyecto('ampersand', {'App/P.dpr': PROG % ('P', "UAmp in 'UAmp.pas'", 'var\n  C: TCosa;\n', '  C := TCosa.Create;\n  C.&Type := 3;\n  Writeln(C.Doble + C.&Type);'), 'App/UAmp.pas': uam})
    l, c = sitio(uam, '&Type: Integer', 'Type')
    d = mc.como_json(motor('delphi_definition', {'path': os.path.join(b, 'App', 'UAmp.pas'), 'line': l, 'character': c})) or {}
    check('E8 definition en la declaracion de un campo &Type: su linea', d.get('line') == l + 1, d)
    j, r = renombra(b, ('App/UAmp.pas', '&Type: Integer', 'Type'), 'Clase')
    u, p = lee(b, 'App/UAmp.pas'), lee(b, 'App/P.dpr')
    check('E8 ...y se renombra, con sus cuatro usos, y compila',
          j.get('applied') is True and 'Type' not in u + p and arnes.compila(b, 'App/P.dpr', [])[0] == '9', (j.get('blockers'), u, p, r[:500]))

    # ---- E6: una propiedad que se llama como su tipo
    ues = UNI % ('UEst', 'type\n  Estado = (Parado, Andando);\n  TMotor = class\n  private\n    FEstado: Estado;\n  public\n    property Estado: Estado read FEstado write FEstado;\n  end;', '')
    b = proyecto('como_su_tipo', {'App/P.dpr': PROG % ('P', "UEst in 'UEst.pas'", 'var\n  M: TMotor;\n  E: Estado;\n', '  M := TMotor.Create;\n  E := Andando;\n  M.Estado := E;\n  Writeln(Ord(M.Estado));'),
                                  'App/UEst.pas': ues})
    l, c = sitio(ues, '    property Estado', 'Estado')
    d = mc.como_json(motor('delphi_definition', {'path': os.path.join(b, 'App', 'UEst.pas'), 'line': l, 'character': c})) or {}
    check('E6 definition en el nombre de una propiedad que se llama como su tipo: la propiedad', d.get('line') == l + 1, d)
    j, r = renombra(b, ('App/UEst.pas', '    property Estado', 'Estado'), 'Marcha')
    p, u = lee(b, 'App/P.dpr'), lee(b, 'App/UEst.pas')
    check('E6 ...y el rename desde ahi cambia la propiedad y sus usos, no el tipo, y compila',
          j.get('applied') is True and 'property Marcha: Estado read' in u and '  Estado = (' in u and p.count('M.Marcha') == 2 and '  E: Estado;' in p and
          arnes.compila(b, 'App/P.dpr', [])[0] == '1', (j.get('blockers'), u, p, r[:500]))

    b = proyecto('como_su_tipo_2', {'App/P.dpr': PROG % ('P', "UEst in 'UEst.pas'", 'var\n  M: TMotor;\n  E: Estado;\n', '  M := TMotor.Create;\n  E := Andando;\n  M.Estado := E;\n  Writeln(Ord(M.Estado));'),
                                    'App/UEst.pas': ues})
    j, r = renombra(b, ('App/P.dpr', '  M.Estado', 'Estado'), 'Marcha')
    p, u = lee(b, 'App/P.dpr'), lee(b, 'App/UEst.pas')
    check('E6 ...y desde un USO de la propiedad, lo mismo',
          j.get('applied') is True and 'property Marcha: Estado read' in u and '  Estado = (' in u and p.count('M.Marcha') == 2 and '  E: Estado;' in p, (j.get('blockers'), u, p, r[:500]))

    # ---- E5: la declaracion de lo que su unidad no usa
    udat = ('unit UDat;\ninterface\ntype\n  IServ = interface\n    procedure Arranca;\n    function Lee: Integer;\n    property Tam: Integer read Lee;\n  end;\n'
            '  TUno = class\n  private\n    FEdad: Integer;\n  public\n    property Edad: Integer read FEdad write FEdad;\n  end;\n'
            '  TDos = class\n  private\n    FEdad: Integer;\n  public\n    property Edad: Integer read FEdad write FEdad;\n  end;\nimplementation\nend.\n')
    uque = UNI % ('UQue', 'uses\n  UDat;\nprocedure Usa(const S: IServ);',
                  'procedure Usa(const S: IServ);\nvar\n  A: TUno;\n  B: TDos;\nbegin\n  if S <> nil then\n    S.Arranca;\n  A := TUno.Create;\n  B := TDos.Create;\n  A.Edad := 3;\n'
                  '  B.Edad := 5;\n  Writeln(A.Edad, B.Edad);\n  if S <> nil then\n    Writeln(S.Tam);\nend;')
    b = proyecto('sin_uso_en_su_unidad', {'App/P.dpr': PROG % ('P', "UDat in 'UDat.pas',\n  UQue in 'UQue.pas'", '', '  Usa(nil);'), 'App/UDat.pas': udat, 'App/UQue.pas': uque})
    f = os.path.join(b, 'App', 'UDat.pas')
    for que, aguja, ident in (('una propiedad', '    property Edad', 'Edad'), ('la propiedad de una interfaz', '    property Tam', 'Tam'), ('un metodo de interfaz', '    procedure Arranca', 'Arranca')):
        l, c = sitio(udat, aguja, ident)
        d = mc.como_json(motor('delphi_definition', {'path': f, 'line': l, 'character': c})) or {}
        check('E5 definition desde la declaracion de %s que su unidad no usa: su linea' % que, d.get('line') == l + 1 and d.get('name') == ident, d)
    j, r = renombra(b, ('App/UDat.pas', '    property Edad', 'Edad'), 'Anios')
    d, u = lee(b, 'App/UDat.pas'), lee(b, 'App/UQue.pas')
    check('E5 ...y la propiedad se renombra desde ahi: ella y sus dos usos, la de la otra clase se queda, y compila',
          j.get('applied') is True and d.count('property Anios:') == 1 and d.count('property Edad:') == 1 and u.count('A.Anios') == 2 and
          u.count('B.Edad') == 2 and arnes.compila(b, 'App/P.dpr', [])[0] == '35', (j.get('blockers'), r[:500]))

    # ---- E4: lo que tarda desde la declaracion, en una unidad grande donde el nombre sale como trozo de otros
    ugra = ('unit UGrande;\ninterface\ntype\n  TCaja = class\n  private\n    FValor: Integer;\n  public\n    property Valor: Integer read FValor write FValor;\n  end;\n'
            'procedure Usa(C: TCaja);\nimplementation\nprocedure Usa(C: TCaja);\nbegin\n  C.Valor := 3;\nend;\n' +
            ''.join('procedure Relleno%d;\nvar\n  ValorA, ValorB: Integer;\nbegin\n  ValorA := %d;\n  ValorB := ValorA + 1;\n  if ValorB > ValorA then\n'
                    '    ValorA := ValorB;\n  Writeln(ValorA);\nend;\n' % (k, k) for k in range(1200)) + 'end.\n')
    b = proyecto('grande', {'App/P.dpr': PROG % ('P', "UGrande in 'UGrande.pas'", '', '  Usa(nil);'), 'App/UGrande.pas': ugra})
    f = os.path.join(b, 'App', 'UGrande.pas')
    l, c = sitio(ugra, '    property Valor', 'Valor')
    motor('delphi_definition', {'path': f, 'line': l, 'character': c}) # (la primera abre el proyecto)
    t0 = time.time()
    d = mc.como_json(motor('delphi_definition', {'path': f, 'line': l, 'character': c})) or {}
    tardo = time.time() - t0
    check('E4 definition desde una declaracion en una unidad de 12.000 lineas: su linea, y en menos de 4 s',
          d.get('line') == l + 1 and tardo < 4, ('%.1f s' % tardo, d))
finally:
    s.mata()

mc.borra(BASE)
mc.fin('1.38: lo que los revisores del 25-dic encontraron en el rename con el compilador de juez')
