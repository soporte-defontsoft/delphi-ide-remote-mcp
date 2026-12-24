# -*- coding: utf-8 -*-
"""Lo que pidieron los informes de Fable (26 y 27-nov-2026, VM con la 1.29.3), de punta a punta por el protocolo.

H1  delphi_build con mas de 50 hints: su tope, la cuenta de todos y la nota de como verlos (BUILD-080). Solo
    hintsTotal no lo decia: un agente conto 50 de 59 sin saber si los 9 eran justo los suyos.
F1  delphi_build files=<mascaras>: warnings y hints solo de esos ficheros, contados los demas (BUILD-081); los
    errores siempre enteros; con quiet tambien (el log de avisos de msbuild se escribe en quiet); una mascara
    mala se niega antes de compilar (WS-005 / WS-006, que nombran files); sin files=, todo como antes.
E1  delphi_edit edits: un ancla unica en el fichero de antes del lote que aparece dos veces al tocarle, porque
    una entrada anterior escribio otra copia: la negativa (EDIT-015 de bloque, EDIT-077 de una linea) dice en que
    linea esta en el fichero de antes y como elegir; con occurrence 1 cae en la del original. Lo que ya
    funcionaba: editar lo que escribio la entrada anterior, y la repetida en el original (EDIT-130).
M1  delphi_move: un renombrado (un fichero, una carpeta a un dest que no existe) no copia nada a la papelera;
    la mezcla en una carpeta que ya existe conserva su copia (FILE-028), con su contenido.
F2  delphi_edit / delphi_textedit edits con "from": lineas del DISCO como el new de una entrada (con "new",
    en su linea {{from}}) y "replace" literal: dos metodos de una unidad CP1252 a una UTF-8, byte a byte y con
    su acento; un bloque movido dentro del mismo fichero con su borrado en UNA tanda (from lee el fichero de
    antes del lote); la linea en blanco final de lo tomado se queda; y las negativas (rango, sin marca, replace
    sin casar, con delete, replace sin from, from mal formado, una ruta fuera de la jaula) sin escribir nada.
L1  delphi_designer layout component=X: solo X y lo suyo (cajas, lo juzgado que los nombra, clean), y una X que
    el form no tiene se niega; sin component, todo como antes.
D1  delphi_list dirs=true sizes=true: ficheros, bytes y fecha por subcarpeta, con lo que esconde un listado
    (lo compilado) aparte; hash=true: el sha256 de cada fichero, el mismo para dos iguales; y cada uno solo en
    su modo (LIST-015).
B50 BUILD-050 nombra la carpeta de la biblioteca de ESTA maquina que acaba igual (la instalacion del IDE).
R20 RUN-020 dice que deploy y remote-run llegan cuando RemoteHosts nombra el host; si no lo nombra, PAS-033
    contesta antes (medido).
A1  delphi_adb double-tap, drag, type y screenshot region=, contra un adb de mentira que apunta su linea de
    ordenes cruda: el argv lo trocea WINDOWS (CommandLineToArgvW, el juez del CRT que lee adb.exe) y la orden
    del dispositivo la trocea shlex como su sh; lo que escribiria input text (su %s es un blanco) es el texto
    pedido, comillas, $, ` y barras incluidos. Lo no ASCII, negado por su nombre sin tocar nada (ADB-039); un
    fallo mudo de adb pregunta get-state y lo dice (ADB-037/038). Medido en vivo en una Tab S6 Lite el
    27-nov-2026 (dblclick, 29 movimientos, el texto entero) con la sonda sonda_adb_gestos_vivo.py del scratchpad.
A2  delphi_adb drag con holdms y via (1.38): la orden que recibe el dispositivo, sus negativas sin lanzar adb, y un
    Android cuyo input no tiene motionevent.

Usage:  python tests/test_informes_fable_130.py [path-to-DelphiLspMcp.exe]
"""
import hashlib, json, os, re, shlex, shutil, struct, zlib
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('informes-fable-130')
EXE = mc.copia_exe(BASE)
RAIZ = os.path.join(BASE, 'raiz')
os.makedirs(RAIZ)


def escribe(ruta, texto):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', newline='') as f:
        f.write(texto.replace('\n', '\r\n'))


def lee(ruta):
    with open(ruta, newline='') as f:
        return f.read()


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ}), nombre='fable-130')


def trae_nota_del_lote(t):
    # un trozo sin etiqueta: se reconoce por su formato
    return re.search(mc.patron_de_formato('SF_PATCH_OTRA_DE_ESTE_LOTE_FMT'), t or '') is not None
call = srv.call

try:
    # ---------------------------------------------------------------- H1 y F1: delphi_build
    PDIR = os.path.join(RAIZ, 'pistas')
    call('delphi_create', {'kind': 'project-console', 'name': 'Pistas', 'dir': PDIR})
    DPR = os.path.join(PDIR, 'Pistas.dpr')
    PROY = os.path.join(PDIR, 'Pistas.dproj')
    OTRA = os.path.join(PDIR, 'UOtra.pas')
    OTRA_BIEN = ('unit UOtra;\n\ninterface\n\nfunction Calcula: Integer;\nprocedure Q1;\n\nimplementation\n\n'
                 'function Calcula: Integer;\nvar\n  N: Integer;\nbegin\n  Result := N;\nend;\n\n'
                 'procedure Q1;\nvar\n  X: Integer;\nbegin\n  X := 1;\nend;\n\nend.\n')
    escribe(OTRA, OTRA_BIEN)
    t = call('delphi_config', {'command': 'add-unit', 'project': PROY, 'path': OTRA})
    check('preparacion: UOtra en el proyecto', not mc.fallo(t), t[:200])
    LIMPIO = lee(DPR)

    def con_rutinas(n):
        rutinas = ''.join('procedure P%d;\r\nvar\r\n  X: Integer;\r\nbegin\r\n  X := %d;\r\nend;\r\n\r\n' % (i, i)
                          for i in range(n))
        with open(DPR, 'w', newline='') as f:
            f.write(LIMPIO.replace('begin', rutinas + 'begin', 1))

    def compila(verbosidad, **mas):
        args = {'project': PROY, 'platform': 'Win64', 'config': 'Debug', 'verbosity': verbosidad}
        args.update(mas)
        return call('delphi_build', args, t=240)

    def de(lineas, fichero):
        return [x for x in lineas if fichero + '(' in x]

    # H1 - mas de 50 hints
    con_rutinas(60)
    j = mc.como_json(compila('normal'))
    h = j.get('hints') or []
    check('H1 su tope y la cuenta de todos (como antes)', len(h) == 50 and j.get('hintsTotal') == 61, (len(h), j.get('hintsTotal')))
    nota = j.get('hintsNote') or ''
    check('H1 ...y la nota de como verlos todos: cuantos de cuantos, out= y files=',
          mc.abre(nota, 'SN_BUILD_HINTS_CORTADOS_FMT') and '50 of 61' in nota and 'out=' in nota and 'files=' in nota, nota)
    con_rutinas(3)
    j = mc.como_json(compila('normal'))
    check('H1 control: sin corte, ni hintsTotal ni la nota', j.get('success') is True and 'hintsTotal' not in j
          and 'hintsNote' not in j and len(j.get('hints') or []) == 4, str(j)[:300])

    # F1 - files=
    todos_h, todos_w = j.get('hints') or [], j.get('warnings') or []
    check('F1 control sin files=: hints de los dos ficheros, el warning de UOtra, sin filesNote',
          len(de(todos_h, 'Pistas.dpr')) == 3 and len(de(todos_h, 'UOtra.pas')) == 1
          and len(de(todos_w, 'UOtra.pas')) == 1 and 'filesNote' not in j, str(j)[:400])
    j = mc.como_json(compila('normal', files='UOtra.pas'))
    h, w = j.get('hints') or [], j.get('warnings') or []
    check('F1 files=UOtra.pas: solo los de UOtra', j.get('success') is True and len(h) == 1 and de(h, 'UOtra.pas') == h
          and len(w) == 1 and de(w, 'UOtra.pas') == w, str(j)[:400])
    fn = j.get('filesNote') or ''
    check('F1 ...y la nota cuenta lo de otros ficheros (0 warnings, 3 hints)',
          mc.abre(fn, 'SN_BUILD_SOLO_FICHEROS_FMT') and 'UOtra.pas' in fn and '0 warnings and 3 hints' in fn, fn)
    check('F1 ...y lo dejado fuera no se cuela por la cola', 'H2077' not in (j.get('outputTail') or ''),
          (j.get('outputTail') or '')[:300])
    j = mc.como_json(compila('normal', files='*.dpr; nada*.pas'))
    h, w = j.get('hints') or [], j.get('warnings') or []
    check('F1 varias mascaras, con comodin: los del .dpr', len(h) == 3 and de(h, 'Pistas.dpr') == h and w == [],
          str(j)[:400])
    j = mc.como_json(compila('quiet', files='UOtra.pas'))
    check('F1 quiet + files=: los de ese fichero vienen (el log de avisos se escribe en quiet)',
          j.get('success') is True and len(de(j.get('hints') or [], 'UOtra.pas')) == 1
          and len(de(j.get('warnings') or [], 'UOtra.pas')) == 1, str(j)[:400])
    j = mc.como_json(compila('quiet'))
    check('F1 quiet sin files=: como antes, ni warnings ni hints', j.get('success') is True and 'hints' not in j
          and 'warnings' not in j, str(j)[:300])
    t = compila('normal', files='..\\UOtra.pas')
    check('F1 una mascara con carpeta: WS-005, que nombra files, y no se compila',
          mc.abre(t, 'SR_WS_PATTERN_DEBE_SER_MASCARA_FMT') and t.lstrip().startswith('[WS-005 INVALID_PARAM] files ')
          and '"success"' not in t, t[:200])
    t = compila('normal', files='*.{pas,dpr}')
    check('F1 llaves: WS-006, que nombra files', mc.abre(t, 'SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT')
          and ' files ' in t[:60], t[:200])
    escribe(OTRA, OTRA_BIEN.replace('  X := 1;', '  X := NoExiste;'))
    j = mc.como_json(compila('normal', files='Pistas.dpr'))
    check('F1 los errores van enteros: el de UOtra con files=Pistas.dpr', j.get('success') is False
          and len(de(j.get('errors') or [], 'UOtra.pas')) >= 1, str(j)[:400])
    escribe(OTRA, OTRA_BIEN)
    t = call('delphi_help', {'command': 'tool', 'name': 'delphi_build'})
    check('F1 el contrato lo dice: files, a cualquier verbosidad, los errores enteros',
          '"files"' in t and 'any verbosity' in t and 'errors always' in t, t[:200])

    # ---------------------------------------------------------------- E1: delphi_edit edits
    UB = os.path.join(RAIZ, 'edit', 'UBat.pas')
    ORIG = ('unit UBat;\n\ninterface\n\nimplementation\n\nprocedure A;\nbegin\n  Uno;\nend;\n\n'
            'procedure B;\nbegin\n  Dos;\n  Tres;\nend;\n\nend.\n')
    escribe(UB, ORIG)
    t = call('delphi_edit', {'path': UB, 'edits': [{'old': '  Uno;', 'new': '  Dos;\n  Tres;'},
                                                  {'old': '  Dos;\n  Tres;', 'new': '  Cuatro;'}]})
    check('E1 bloque: EDIT-015, como antes, y nada escrito', mc.es(t, 'SR_PATCH_BLOCK_AMBIGUOUS_FMT') and lee(UB) == ORIG.replace('\n', '\r\n'),
          t[:300])
    check('E1 ...con la nota: en el fichero de antes esta UNA vez, en la linea 14, y como elegir',
          trae_nota_del_lote(t) and 'at line 14' in t and '"occurrence": 1' in t, t[:600])
    t = call('delphi_edit', {'path': UB, 'edits': [{'old': '  Uno;', 'new': '  Dos;\n  Tres;'},
                                                  {'old': '  Dos;\n  Tres;', 'new': '  Cuatro;', 'occurrence': 1}]})
    check('E1 ...y con occurrence 1 cae en la del original (la de B)', not mc.fallo(t)
          and lee(UB) == ORIG.replace('  Uno;', '  Dos;\n  Tres;').replace('  Dos;\n  Tres;\nend;\n\nend.', '  Cuatro;\nend;\n\nend.').replace('\n', '\r\n'),
          (t[:300], lee(UB)))
    escribe(UB, ORIG)
    t = call('delphi_edit', {'path': UB, 'edits': [{'old': '  Uno;', 'new': '  Dos;'},
                                                  {'old': '  Dos;', 'new': '  Cinco;'}]})
    check('E1 una linea: EDIT-077 con la misma nota (linea 14)', mc.es(t, 'SR_EDIT_ANCLA_NO_UNICA_FMT')
          and trae_nota_del_lote(t) and 'at line 14' in t and lee(UB) == ORIG.replace('\n', '\r\n'), t[:600])
    t = call('delphi_edit', {'path': UB, 'edits': [{'old': '  Uno;', 'new': '  Nuevo;'},
                                                  {'old': '  Nuevo;', 'new': '  Nuevo2;'}]})
    check('E1 lo que ya funcionaba: editar lo que escribio la entrada anterior', not mc.fallo(t)
          and '  Nuevo2;' in lee(UB) and '  Uno;' not in lee(UB), t[:300])
    escribe(UB, ORIG.replace('  Uno;', '  Tres;'))
    t = call('delphi_edit', {'path': UB, 'edits': [{'old': '  Dos;', 'new': '  Dos2;'},
                                                  {'old': '  Tres;', 'new': '  Tres2;'}]})
    check('E1 lo que ya funcionaba: repetida en el fichero de antes, EDIT-130 y sin la nota nueva',
          mc.es(t, 'SR_PATCH_ANCLA_REPETIDA_FMT') and not trae_nota_del_lote(t), t[:300])

    # ---------------------------------------------------------------- M1: delphi_move
    W = os.path.join(RAIZ, 'mueve')
    escribe(os.path.join(W, 'src', 'a.txt'), 'A\n')
    escribe(os.path.join(W, 'src', 'sub', 'b.txt'), 'B\n')
    t = call('delphi_move', {'path': os.path.join(W, 'src'), 'dest': os.path.join(W, 'dst')})
    check('M1 carpeta a un dest que no existe: movida, entera', mc.abre(t, 'SK_MOVE_MOVIDO_FMT')
          and lee(os.path.join(W, 'dst', 'sub', 'b.txt')) == 'B\r\n' and not os.path.exists(os.path.join(W, 'src')), t[:300])
    check('M1 ...sin copia en la papelera ni FILE-028', not mc.copias(W, 'src', 'CAJON_BORRADOS')
          and not mc.es(t, 'SN_FILE_COPIA_SEGURIDAD_EN_FMT'), (t[:300], mc.copias(W, 'src', 'CAJON_BORRADOS')))
    # el dirigido de Hermes (29-nov-2026): MOVE-013 no decia que no hay copia ni como deshacerlo
    check('M1 ...y lo dice: un renombrado, sin copia, y se deshace moviendolo de vuelta (MOVE-028)',
          mc.es(t, 'SN_MOVE_RENOMBRADO_SIN_COPIA'), t[:300])
    t = call('delphi_move', {'path': os.path.join(W, 'dst', 'a.txt'), 'dest': os.path.join(W, 'a2.txt')})
    check('M1 un fichero: movido y sin copia', mc.abre(t, 'SK_MOVE_MOVIDO_FMT') and lee(os.path.join(W, 'a2.txt')) == 'A\r\n'
          and not mc.copias(os.path.join(W, 'dst'), 'a.txt', 'CAJON_BORRADOS') and not mc.es(t, 'SN_FILE_COPIA_SEGURIDAD_EN_FMT'), t[:300])
    escribe(os.path.join(W, 'src2', 'c.txt'), 'C\n')
    escribe(os.path.join(W, 'dst', 'otro.txt'), 'O\n')
    t = call('delphi_move', {'path': os.path.join(W, 'src2'), 'dest': os.path.join(W, 'dst')})
    copias = mc.copias(W, 'src2', 'CAJON_BORRADOS')
    check('M1 lo que ya funcionaba: la mezcla en una carpeta que existe conserva su copia (FILE-028)',
          mc.abre(t, 'SK_MOVE_MOVIDO_FMT') and mc.es(t, 'SN_FILE_COPIA_SEGURIDAD_EN_FMT') and len(copias) == 1
          and lee(os.path.join(copias[0], 'c.txt')) == 'C\r\n' and lee(os.path.join(W, 'dst', 'c.txt')) == 'C\r\n', (t[:300], copias))
    check('M1 ...y una mezcla no lleva la nota del renombrado', not mc.es(t, 'SN_MOVE_RENOMBRADO_SIN_COPIA'), t[:300])
    t = call('delphi_help', {'command': 'tool', 'name': 'delphi_move'})
    check('M1 el contrato lo dice', 'is a rename and takes no copy' in t and 'one into a folder that exists copies' in t, t[:200])

    # ---------------------------------------------------------------- F2: edits con from
    MC = os.path.join(RAIZ, 'mueve_codigo')
    os.makedirs(MC)
    UA, UBF = os.path.join(MC, 'UA.pas'), os.path.join(MC, 'UB.pas')
    UA_L = ['unit UA;', '', 'interface', '', 'implementation', '', 'procedure TOld.Uno;', 'begin',
            "  Writeln('gestoría');", 'end;', '', 'procedure TOld.Dos;', 'begin', 'end;', '', 'end.']
    UB_L = ['unit UB;', '', 'interface', '', 'implementation', '', 'end.']

    def pon(ruta, lineas, cod):
        with open(ruta, 'wb') as f:
            f.write(('\r\n'.join(lineas) + '\r\n').encode(cod))

    def lineas_de(ruta, cod):
        return open(ruta, 'rb').read().decode(cod).split('\r\n')[:-1]

    pon(UA, UA_L, 'cp1252')
    pon(UBF, UB_L, 'utf-8-sig')
    t = call('delphi_edit', {'path': UBF, 'edits': [{'old': 'implementation', 'new': 'implementation\n{{from}}',
                                                    'from': {'path': UA, 'fromline': 7, 'toline': 15},
                                                    'replace': [['TOld.', 'TNew.']]}]})
    esperado = UB_L[:5] + [l.replace('TOld.', 'TNew.') for l in UA_L[6:15]] + UB_L[5:]
    check('F2 dos metodos de UA (CP1252) a UB (UTF-8): las lineas tal cual, con su acento y el replace',
          not mc.fallo(t) and mc.bytes_de(UBF) == ('\r\n'.join(esperado) + '\r\n').encode('utf-8-sig'),
          (t[:300], mc.bytes_de(UBF)[:60], lineas_de(UBF, 'utf-8-sig')))
    check('F2 ...la respuesta dice lo que tomo y cuantas sustituciones', mc.es(t, 'SN_PATCH_FROM_TOMADAS_FMT')
          and 'lines 7-15' in t and '(9 lines)' in t and '"TOld." with "TNew." 2 times' in t, t[-400:])
    # (en vivo por produccion, 27-nov: delphi_edit es una tool de eco, su respuesta de exito no
    # pasa por el filtro de salida, y la nota daba la ruta con la letra real)
    check('F2 ...y la ruta que nombra va con su unidad virtual, sin la letra real',
          not mc.fuga_de_letra(t) and mc.virtual(UA) in t, t[-400:])
    check('F2 ...y el origen ni se toca', lineas_de(UA, 'cp1252') == UA_L, lineas_de(UA, 'cp1252'))
    t = call('delphi_edit', {'path': UA, 'edits': [
        {'old': 'procedure TOld.Uno;', 'new': '{{from}}\nprocedure TOld.Uno;', 'from': {'path': UA, 'fromline': 12, 'toline': 15}},
        {'old': 'procedure TOld.Dos;', 'occurrence': 1, 'toline': 15, 'delete': True}]})
    check('F2 un bloque movido dentro del mismo fichero, con su borrado, en UNA tanda (CP1252 sigue)',
          not mc.fallo(t) and lineas_de(UA, 'cp1252') == UA_L[:6] + UA_L[11:15] + UA_L[6:11] + UA_L[15:],
          (t[:300], lineas_de(UA, 'cp1252')))
    pon(UA, UA_L, 'cp1252')
    pon(UBF, UB_L, 'utf-8-sig')
    malos = [
        ('SR_PATCH_FROM_RANGO_FMT', {'old': 'implementation', 'from': {'path': UA, 'fromline': 10, 'toline': 99}}),
        ('SR_PATCH_FROM_SIN_MARCA_FMT', {'old': 'implementation', 'new': 'implementation', 'from': {'path': UA, 'fromline': 7}}),
        ('SR_PATCH_FROM_REPLACE_NADA_FMT', {'old': 'implementation', 'from': {'path': UA, 'fromline': 7, 'toline': 8},
                                            'replace': [['ZZZ', 'Y']]}),
        ('SR_PATCH_FROM_NO_VA_FMT', {'old': 'implementation', 'delete': True, 'from': {'path': UA, 'fromline': 7}}),
        ('SR_PATCH_FROM_REPLACE_FMT', {'old': 'implementation', 'new': 'x', 'replace': [['a', 'b']]}),
        ('SR_PATCH_FROM_FORMA_FMT', {'old': 'implementation', 'from': 'UA.pas:7-15'}),
    ]
    for nombre, entrada in malos:
        t = call('delphi_edit', {'path': UBF, 'edits': [entrada]})
        check('F2 %s, y nada escrito' % nombre, mc.es(t, nombre) and lineas_de(UBF, 'utf-8-sig') == UB_L, t[:200])
    FUERA = os.path.join(BASE, 'fuera.pas')
    pon(FUERA, UA_L, 'cp1252')
    t = call('delphi_edit', {'path': UBF, 'edits': [{'old': 'implementation', 'from': {'path': FUERA, 'fromline': 1}}]})
    check('F2 from de un fichero fuera de la jaula: la puerta de leer lo niega, nada escrito',
          mc.rechazado(t) and lineas_de(UBF, 'utf-8-sig') == UB_L, t[:200])
    t = call('delphi_edit', {'path': UBF, 'edits': [{'old': 'implementation', 'new': 'implementation\n{{from}}',
                                                    'from': {'path': UA, 'fromline': 10, 'toline': 11}}]})
    check('F2 la linea en blanco final de lo tomado se queda', not mc.fallo(t)
          and lineas_de(UBF, 'utf-8-sig') == UB_L[:5] + ['end;', ''] + UB_L[5:], lineas_de(UBF, 'utf-8-sig'))
    MD1, MD2 = os.path.join(MC, 'a.md'), os.path.join(MC, 'b.md')
    pon(MD1, ['# A', 'uno', 'dos'], 'utf-8')
    pon(MD2, ['# B', 'fin'], 'utf-8')
    t = call('delphi_textedit', {'path': MD2, 'edits': [{'old': '# B', 'new': '# B\n{{from}}',
                                                        'from': {'path': MD1, 'fromline': 2, 'toline': 3}}]})
    check('F2 delphi_textedit tambien (el mismo lote)', not mc.fallo(t)
          and lineas_de(MD2, 'utf-8') == ['# B', 'uno', 'dos', 'fin'], (t[:200], lineas_de(MD2, 'utf-8')))
    for tool in ('delphi_edit', 'delphi_textedit'):
        t = call('delphi_help', {'command': 'tool', 'name': tool})
        check('F2 el contrato de %s lo dice: from, {{from}} y replace' % tool,
              '\\"from\\"' in t and '{{from}}' in t and '\\"replace\\"' in t, t[:200])

    # ---------------------------------------------------------------- L1: layout component=
    LD = os.path.join(RAIZ, 'layout')
    os.makedirs(LD)
    DFM = os.path.join(LD, 'ULay.dfm')
    bloque = ('  object Panel%d: TPanel\n    Left = %d\n    Top = 0\n    Width = 200\n    Height = 100\n'
              '    object Button%d: TButton\n      Left = 10\n      Top = 10\n      Width = 0\n      Height = 25\n'
              '    end\n  end\n')
    escribe(DFM, 'object Form1: TForm1\n  Left = 0\n  Top = 0\n  ClientHeight = 300\n  ClientWidth = 400\n' +
            bloque % (1, 0, 1) + bloque % (2, 200, 2) + 'end\n')
    escribe(os.path.join(LD, 'ULay.pas'), 'unit ULay;\n\ninterface\n\nuses\n  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;\n\n'
            'type\n  TForm1 = class(TForm)\n    Panel1: TPanel;\n    Button1: TButton;\n    Panel2: TPanel;\n'
            '    Button2: TButton;\n  end;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n')

    def cajas(j):
        return sorted(b.get('name', '') for b in j.get('boxes', []))

    j = mc.como_json(call('delphi_designer', {'command': 'layout', 'path': DFM}, t=120))
    check('L1 control: sin component, las cajas y lo juzgado de los dos paneles',
          {'Panel1', 'Button1', 'Panel2', 'Button2'} <= set(cajas(j))
          and any('Button1' in z for z in j.get('zeroSize', [])) and any('Button2' in z for z in j.get('zeroSize', [])),
          str(j)[:400])
    j = mc.como_json(call('delphi_designer', {'command': 'layout', 'path': DFM, 'component': 'Panel1'}, t=120))
    zs = j.get('zeroSize', [])
    check('L1 component=Panel1: solo Panel1 y lo suyo', cajas(j) == ['Button1', 'Panel1'], str(j)[:400])
    check('L1 ...y de lo juzgado, lo que los nombra (Button1, no Button2); clean de lo que queda',
          any('Button1' in z for z in zs) and not any('Button2' in z for z in zs) and j.get('clean') is False, zs)
    check('L1 ...y lo dice', j.get('component') == 'Panel1' and mc.abre(j.get('componentNote', ''), 'SN_DESIGNER_LAYOUT_COMPONENTE_FMT'),
          str(j)[:300])
    t = call('delphi_designer', {'command': 'layout', 'path': DFM, 'component': 'NoEsta'}, t=120)
    check('L1 un componente que el form no tiene: la negativa de get, sin layout', mc.rechazado(t) and '"boxes"' not in t, t[:200])
    # L1b (S8 de la revision del preview, 7-dic-2026): lo juzgado se filtra por los nombres que da quien lo
    # escribe, no con una regex sobre su texto: un TShape que se llama Line casaba con el "line N" de cualquier
    # aviso, y layout component=Line se quedaba con el Button2 de lado cero de otro panel
    DFM2 = os.path.join(LD, 'ULine.dfm')
    escribe(DFM2, 'object Form2: TForm2\n  Left = 0\n  Top = 0\n  ClientHeight = 300\n  ClientWidth = 400\n'
            '  object Line: TShape\n    Left = 0\n    Top = 200\n    Width = 400\n    Height = 2\n  end\n' +
            bloque % (2, 200, 2) + 'end\n')
    escribe(os.path.join(LD, 'ULine.pas'), 'unit ULine;\n\ninterface\n\nuses\n  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;\n\n'
            'type\n  TForm2 = class(TForm)\n    Line: TShape;\n    Panel2: TPanel;\n    Button2: TButton;\n  end;\n\n'
            'implementation\n\n{$R *.dfm}\n\nend.\n')
    j = mc.como_json(call('delphi_designer', {'command': 'layout', 'path': DFM2}, t=120))
    check('L1b control: sin component, el lado cero de Button2, con su "line N"',
          any('Button2' in z and 'line' in z for z in j.get('zeroSize', [])), str(j)[:400])
    j = mc.como_json(call('delphi_designer', {'command': 'layout', 'path': DFM2, 'component': 'Line'}, t=120))
    check('L1b component=Line: su caja, y de lo juzgado nada de Button2 (su aviso dice "line N", no nombra a Line). '
          'ROJO contra e109b1cd',
          cajas(j) == ['Line'] and not any('Button2' in z for z in j.get('zeroSize', [])) and j.get('clean') is True,
          str(j)[:500])

    # ---------------------------------------------------------------- D1: delphi_list sizes / hash
    TAM = os.path.join(RAIZ, 'tam')
    for rel, datos in (('a\\f1.txt', b'abc'), ('a\\f2.txt', b'abc'), ('a\\g.txt', b'abcd'),
                       ('a\\Win64\\Debug\\x.dcu', b'x' * 100), ('b\\h.txt', b'z')):
        os.makedirs(os.path.dirname(os.path.join(TAM, rel)), exist_ok=True)
        with open(os.path.join(TAM, rel), 'wb') as f:
            f.write(datos)
    j = mc.como_json(call('delphi_list', {'root': TAM, 'dirs': True, 'sizes': True}))
    ds = {d.get('name'): d for g in j.get('folders', []) for d in g.get('dirs', []) if isinstance(d, dict)}
    a, b = ds.get('a', {}), ds.get('b', {})
    check('D1 sizes: cada subcarpeta con sus ficheros y bytes, TODO lo de dentro',
          a.get('files') == 4 and a.get('bytes') == 110 and b.get('files') == 1 and b.get('bytes') == 1, str(j)[:400])
    check('D1 ...lo que un listado esconde (lo compilado), aparte, y la fecha del mas reciente',
          a.get('hiddenFiles') == 1 and a.get('hiddenBytes') == 100 and 'hiddenFiles' not in b and bool(a.get('modified')),
          str(a))
    check('D1 ...y la nota de que cuenta cada cifra', mc.abre(j.get('sizesNote', ''), 'SN_LIST_SIZES'), str(j)[:300])
    j = mc.como_json(call('delphi_list', {'root': os.path.join(TAM, 'a'), 'pattern': '*.txt', 'hash': True}))
    sh = {f.get('name'): f.get('sha256') for g in j.get('folders', []) for f in g.get('files', [])}
    check('D1 hash: el sha256 de cada fichero, el mismo para dos iguales',
          (sh.get('f1.txt') or '').lower() == (sh.get('f2.txt') or '').lower() == hashlib.sha256(b'abc').hexdigest(), sh)
    check('D1 ...y el distinto, distinto', sh.get('g.txt') not in (None, sh.get('f1.txt')), sh)
    t = call('delphi_list', {'root': TAM, 'sizes': True})
    check('D1 sizes sin dirs=true: no va con ese modo (LIST-015)', mc.abre(t, 'SR_LIST_NO_VA_CON_MODO_FMT'), t[:200])
    t = call('delphi_list', {'root': TAM, 'dirs': True, 'hash': True})
    check('D1 hash con dirs=true: no va con ese modo (LIST-015)', mc.abre(t, 'SR_LIST_NO_VA_CON_MODO_FMT'), t[:200])

    # ---------------------------------------------------------------- B50: la carpeta equivalente
    IDE = mc.raiz_ide(call)
    if not IDE:
        print('NOTA: B50 no se mide: sin instalacion activa')
    else:
        cola = IDE.rstrip('\\').split('\\')[-3:]  # las tres ultimas carpetas de la instalacion
        OTRA = 'C:\\NoExisteEnEstaMaquina\\' + '\\'.join(cola)
        BP = os.path.join(RAIZ, 'b50')
        call('delphi_create', {'kind': 'project-console', 'name': 'B50', 'dir': BP})
        PB = os.path.join(BP, 'B50.dproj')
        t = call('delphi_config', {'command': 'set-property', 'project': PB, 'name': 'DCC_UnitSearchPath', 'value': OTRA})
        check('B50 fixture: el search path de otra maquina puesto', not mc.fallo(t), t[:200])
        t = call('delphi_build', {'project': PB, 'platform': 'Win64', 'config': 'Debug'}, t=240)
        check('B50 BUILD-050, y nombra la carpeta de la biblioteca de aqui que acaba igual (la instalacion)',
              mc.es(t, 'SR_BUILD_LECTURA_FUERA_FMT') and 'ends the same' in t
              and '\\'.join(cola) in t.split('ends the same', 1)[-1], t[:600])

    # ---------------------------------------------------------------- R20: RUN-020 dice lo que si llega
    AD20, _ = mc.appdata_perfil(os.path.join(BASE, 'r20'), 'nada', '192.0.2.12')
    for remotos, dice in (('192.0.2.12', True), ('192.0.2.99', False)):
        s20 = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ, 'APPDATA': AD20, 'DELPHI_MCP_REMOTE_HOSTS': remotos,
                                        'DELPHI_MCP_ALLOW_REMOTE_RUN': '1',
                                        'DELPHI_MCP_PACLIENT': mc.paclient_falso('informes_fable_130')}),
                       nombre='fable-130-r20', t=120)
        try:
            t = s20.call('delphi_desktop', {'command': 'status', 'profile': 'nada'}, 120)
        finally:
            s20.cierra()
        if dice:
            check('R20 RemoteHosts nombra el host: RUN-020 dice que deploy y remote-run llegan',
                  mc.abre(t, 'SR_DESKTOP_HOST_DENIED_FMT') and 'may still reach' in t, t[:400])
        else:
            # (medido: sin el host en RemoteHosts contesta PAS-033 ANTES, y RUN-020 no llega a salir; la
            # pregunta del servidor queda de segunda barrera)
            check('R20 RemoteHosts no lo nombra: PAS-033 contesta antes, sin RUN-020 ni la nota',
                  mc.abre(t, 'SR_PASERVER_HOST_DENIED_FMT') and 'may still reach' not in t, t[:400])

    # ---------------------------------------------------------------- A1: delphi_adb
    ADB_IN = mc.de_mentira(call, os.path.join(RAIZ, 'stubs'), 'AdbApunta',
        "  var Aqui := ExtractFilePath(ParamStr(0));\n"
        "  var A: TArray<string> := [];\n"
        "  for var I := 1 to ParamCount do\n"
        "    A := A + [ParamStr(I)];\n"
        "  if (Length(A) >= 1) and (A[0] = 'start-server') then\n"
        "    Exit;\n"
        "  TFile.AppendAllText(TPath.Combine(Aqui, 'lineas.txt'), string(GetCommandLine) + #13#10, TEncoding.UTF8);\n"
        "  var Dev := TPath.Combine(Aqui, 'Dev');\n"
        "  ForceDirectories(Dev);\n"
        "  var Mudo := TFile.Exists(TPath.Combine(Aqui, 'mudo'));\n"
        "  if (Length(A) >= 2) and (A[0] = '-s') then\n"
        "    A := Copy(A, 2, MaxInt);\n"
        "  if (Length(A) >= 1) and (A[0] = 'get-state') then\n"
        "  begin\n"
        "    if Mudo then Writeln('offline') else Writeln('device');\n"
        "  end\n"
        "  else if (Length(A) >= 4) and (A[0] = 'shell') and (A[1] = 'screencap') then\n"
        "    TFile.Copy(TPath.Combine(Aqui, 'base.png'), TPath.Combine(Dev, TPath.GetFileName(A[3])), True)\n"
        "  else if (Length(A) >= 3) and (A[0] = 'pull') then\n"
        "    TFile.Copy(TPath.Combine(Dev, TPath.GetFileName(A[1])), A[2], True)\n"
        "  else if (Length(A) >= 3) and (A[0] = 'shell') and (A[1] = 'rm') then\n"
        "  begin\n"
        "    if TFile.Exists(TPath.Combine(Dev, TPath.GetFileName(A[2]))) then\n"
        "      TFile.Delete(TPath.Combine(Dev, TPath.GetFileName(A[2])));\n"
        "  end\n"
        "  else if (Length(A) >= 3) and (A[0] = 'shell') and (A[1] = 'wm') and (A[2] = 'size') then\n"
        "    Writeln('Physical size: 40x20')\n"
        "  else if (Length(A) >= 3) and (A[0] = 'shell') and (A[1] = 'wm') then\n"
        "    Writeln('Physical density: 160')\n"
        "  else if TFile.Exists(TPath.Combine(Aqui, 'viejo')) and string(GetCommandLine).Contains('motionevent') then\n"
        "    Writeln('Error: Unknown command: motionevent')\n"
        "  else if Mudo then\n"
        "    Halt(255);\n")
    # el adb que nombra el SDK va FUERA de la jaula: uno en una carpeta que la sesion escribe no se lanza (ADB-035)
    ADB = os.path.join(mc.fuera_de_la_jaula('informes-fable-130'), 'AdbApunta.exe')
    shutil.copy(ADB_IN, ADB)
    LINEAS = os.path.join(os.path.dirname(ADB), 'lineas.txt')
    MUDO = os.path.join(os.path.dirname(ADB), 'mudo')
    VIEJO = os.path.join(os.path.dirname(ADB), 'viejo')  # el input de un Android sin motionevent: lo dice y sale con 0

    def trozo(tipo, datos):
        return struct.pack('>I', len(datos)) + tipo + datos + struct.pack('>I', zlib.crc32(tipo + datos) & 0xffffffff)

    with open(os.path.join(os.path.dirname(ADB), 'base.png'), 'wb') as f:  # 40x20, RGB
        filas = b''.join(b'\x00' + b''.join(bytes([y * 10, x * 6, 90]) for x in range(40)) for y in range(20))
        f.write(b'\x89PNG\r\n\x1a\n' + trozo(b'IHDR', struct.pack('>IIBBBBB', 40, 20, 8, 2, 0, 0, 0)) +
                trozo(b'IDAT', zlib.compress(filas)) + trozo(b'IEND', b''))
    APPD, _ = mc.appdata_perfil(os.path.join(BASE, 'adb-ad'), 'mcp-fable-130', '127.0.0.1')
    mc.apunta_adb(APPD, ADB)
    sa = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ, 'APPDATA': APPD, 'DELPHI_MCP_ADB_DEVICES': 'FALSO1'}),
                  nombre='fable-130-adb', t=120)

    def adb(**kw):
        kw.setdefault('device', 'FALSO1')
        return sa.call('delphi_adb', kw, t=60)

    def ordenes():
        """Las ordenes que recibio el adb de mentira desde la ultima vez, troceadas por Windows; sin las de
        start-server, que la tool lanza antes de cada una."""
        if not os.path.exists(LINEAS):
            return []
        ls = open(LINEAS, encoding='utf-8-sig').read().splitlines()
        os.remove(LINEAS)
        return [a[1:] for a in (mc.argv_de_windows(l) for l in ls if l.strip()) if 'start-server' not in a]

    # lo que input text lee como un blanco (medido en la tablet: 'hola%smundo' escribio 'hola mundo'); no es un
    # formato del catalogo del servidor
    BLANCO_DE_INPUT_TEXT = '%s'

    def lo_que_escribe(orden):
        """Lo que escribiria en el campo la orden del dispositivo: su sh (shlex, POSIX) parte las ordenes por
        ';' y quita las comillas; input text cambia su %s por un blanco (medido en la tablet); Enter y Tab, las
        teclas."""
        lx = shlex.shlex(orden, posix=True, punctuation_chars=';')
        lx.whitespace_split = True
        texto, cmd = '', []
        for tok in list(lx) + [';']:
            if tok != ';':
                cmd.append(tok)
                continue
            if cmd[:2] == ['input', 'text']:
                texto += cmd[2].replace(BLANCO_DE_INPUT_TEXT, ' ')
            elif cmd == ['input', 'keyevent', 'KEYCODE_ENTER']:
                texto += '\n'
            elif cmd == ['input', 'keyevent', 'KEYCODE_TAB']:
                texto += '\t'
            cmd = []
        return texto

    try:
        ordenes()
        t = adb(command='double-tap', x=10, y=5)
        o = ordenes()
        check('A1 double-tap: los dos tap en UNA orden del dispositivo, un argumento de adb',
              mc.abre(t, 'SK_ADB_DOBLE_TOQUE_FMT') and o == [['-s', 'FALSO1', 'shell', 'input tap 10 5; input tap 10 5']], (t[:200], o))
        t = adb(command='drag', x=1, y=2, tox=30, toy=15)
        o = ordenes()
        check('A1 drag: input swipe con su duracion', mc.abre(t, 'SK_ADB_ARRASTRE_FMT')
              and o == [['-s', 'FALSO1', 'shell', 'input swipe 1 2 30 15 500']], (t[:200], o))
        TEXTO = 'a\'b"c & $HOME `id` $(id) %s 50% x\\y\\\nl2\tfin'
        t = adb(command='type', text=TEXTO, x=3, y=4)
        o = ordenes()
        check('A1 type: un argumento de adb, que empieza pulsando en x,y', mc.abre(t, 'SK_ADB_ESCRITO_EN_FMT')
              and len(o) == 1 and o[0][:3] == ['-s', 'FALSO1', 'shell'] and len(o[0]) == 4
              and o[0][3].startswith('input tap 3 4; '), (t[:200], o))
        check('A1 ...y lo que escribiria el dispositivo es el texto pedido, tal cual',
              bool(o) and lo_que_escribe(o[0][3]) == TEXTO, (o, lo_que_escribe(o[0][3]) if o else None))
        t = adb(command='type', text='niño')
        check('A1 type con una letra no ASCII: ADB-039 por su nombre, y adb ni se lanza',
              mc.abre(t, 'SR_ADB_TEXTO_FMT') and 'U+00F1' in t and ordenes() == [], t[:200])
        t = adb(command='type')
        check('A1 type sin text: ADB-044', mc.abre(t, 'SR_ADB_NEED_TEXT'), t[:200])
        t = adb(command='drag', x=1, y=2)
        check('A1 drag sin tox/toy: ADB-043', mc.abre(t, 'SR_ADB_DRAG_NEED_TO'), t[:200])
        # A2 de la 1.36 (1.38): holdms, lo quieto tras apretar, y via, los puntos por los que pasa sin soltar. Medido en
        # vivo en la Tab S6 Lite el 24-dic-2026: input swipe no da pulsacion larga, y una app no lo toma por arrastre
        t = adb(command='drag', x=1, y=2, tox=31, toy=12, holdms=600)
        o = ordenes()
        partes = o[0][3].split('; ') if len(o) == 1 and len(o[0]) == 4 else []
        check('A2 drag holdms=600: aprieta, espera 0.600 s, se mueve en pasos hasta tox,toy y suelta, en UNA orden',
              mc.abre(t, 'SK_ADB_ARRASTRE_FMT') and partes[:2] == ['input motionevent DOWN 1 2', 'sleep 0.600']
              and partes[2:-1] == ['input motionevent MOVE %d %d' % (1 + 6 * i, 2 + 2 * i) for i in range(1, 6)]
              and partes[-1] == 'input motionevent UP 31 12', (t[:200], o))
        t = adb(command='drag', x=1, y=2, tox=5, toy=6, via='10,15; 30,2')
        o = ordenes()
        partes = o[0][3].split('; ') if len(o) == 1 and len(o[0]) == 4 else []
        sitios = [p.split(' ', 3)[3] for p in partes if ' MOVE ' in p]
        check('A2 drag via: pasa por cada punto en su orden, sin soltar hasta el final, y sin espera',
              mc.abre(t, 'SK_ADB_ARRASTRE_FMT') and '(10,15) (30,2)' in t and 'sleep' not in str(partes)
              and len(sitios) == 15 and sitios[4::5] == ['10 15', '30 2', '5 6']
              and [p for p in partes if ' UP ' in p or ' DOWN ' in p] == ['input motionevent DOWN 1 2', 'input motionevent UP 5 6'],
              (t[:200], o))
        t = adb(command='drag', x=10, y=5, tox=1, toy=1, via='5,5', holdms=1500, frame='20x10@40x20+0+0')
        o = ordenes()
        check('A2 ...y con frame, via es de esa imagen, como x,y', len(o) == 1 and 'DOWN 20 10; sleep 1.500' in o[0][3]
              and 'MOVE 10 10' in o[0][3] and o[0][3].endswith('UP 2 2'), (t[:200], o))
        for via in ('1,2,3', '1', 'a,b', '1,2;;3,4', '-1,2', ';'.join(['1,1'] * 11)):
            t = adb(command='drag', x=1, y=2, tox=5, toy=6, via=via)
            check('A2 via=%s: CAPT-020, y adb ni se lanza' % via[:12], mc.abre(t, 'SR_CAPTURE_VIA_FMT') and ordenes() == [], t[:200])
        t = adb(command='drag', x=1, y=2, tox=5, toy=6, holdms=5001)
        check('A2 holdms por encima del tope: CAPT-021, y adb ni se lanza', mc.abre(t, 'SR_CAPTURE_HOLDMS_FMT') and ordenes() == [], t[:200])
        t = adb(command='drag', x=1, y=2, tox=5, toy=6, via='1,1', frame='4x4@40x20+0+0')
        check('A2 un punto fuera de la imagen de su frame: CAPT-005', mc.abre(t, 'SR_CAPTURE_FRAME_OUT_FMT') and ordenes() == [], t[:200])
        t = adb(command='tap', x=1, y=2, holdms=600)
        check('A2 holdms con tap: no va con el (ADB-028)', mc.abre(t, 'SR_ADB_NO_VA_CON_COMANDO_FMT') and ordenes() == [], t[:200])
        open(VIEJO, 'w').close()
        t = adb(command='drag', x=1, y=2, tox=5, toy=6, holdms=600)
        check('A2 un Android sin motionevent: ADB-049, que dice que sin ellos si', mc.abre(t, 'SR_ADB_SIN_MOTIONEVENT'), t[:300])
        t = adb(command='drag', x=1, y=2, tox=5, toy=6)
        check('A2 ...y ahi el drag de siempre sigue', mc.abre(t, 'SK_ADB_ARRASTRE_FMT'), t[:300])
        os.remove(VIEJO)
        ordenes()
        t = adb(command='double-tap', tox=3, toy=3, x=1, y=1)
        check('A1 tox con double-tap: no va con el (ADB-028)', mc.abre(t, 'SR_ADB_NO_VA_CON_COMANDO_FMT'), t[:200])
        j = mc.como_json(adb(command='screenshot', region='10,5,20,10'))
        check('A1 screenshot region=: el recorte, con su origen, su region y la pantalla entera',
              j.get('origin') == {'x': 10, 'y': 5} and j.get('region') == '10,5,20,10' and j.get('croppedFrom') == '40x20'
              and j.get('image') == '40x20' and j.get('frame') == '20x10@20x10+10+5', str(j)[:400])
        ordenes()
        t = adb(command='tap', x=0, y=0, frame=j.get('frame', ''))
        o = ordenes()
        check('A1 ...y un tap medido sobre el recorte cae en la pantalla (10,5); tap, como siempre (lo que ya funcionaba)',
              o == [['-s', 'FALSO1', 'shell', 'input', 'tap', '10', '5']], (t[:200], o))
        t = adb(command='screenshot', region='1,2,3')
        check('A1 region mal escrita: ADB-040, antes de capturar', mc.abre(t, 'SR_ADB_REGION_BAD') and ordenes() == [], t[:200])
        open(MUDO, 'w').close()
        t = adb(command='double-tap', x=1, y=1)
        check('A1 adb falla sin decir nada: ADB-037, y lo que dice get-state justo despues (ADB-038)',
              mc.abre(t, 'SR_ADB_FALLO_SIN_TEXTO_FMT') and mc.es(t, 'SN_ADB_ESTADO_AHORA_FMT') and 'says: offline' in t, t[:400])
        os.remove(MUDO)
        t = sa.call('delphi_help', {'command': 'tool', 'name': 'delphi_adb'})
        check('A1 el contrato lo dice: los gestos, region y lo que type escribe',
              # el CONTRATO, no la letra: "Plain ASCII only" (1.33, descripciones medidas) lo dice igual
              'double-tap' in t and '"tox"' in t and '"text"' in t and '"region"' in t and 'plain ascii' in t.lower(),
              t[:200])
    finally:
        sa.cierra()
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('informes de Fable 1.30 battery')
