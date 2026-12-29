# -*- coding: utf-8 -*-
"""E2E battery for v1.0.4-beta - lo que encontraron tres agentes usando el
servidor como cliente, no testeandolo.

El hilo comun de casi todo: el servidor contestaba "no esta ahi" cuando la
verdad era "no es de ese tipo", y contaba cosas en vez de decirlas.

  R1  delphi_references preguntado DESDE EL CUERPO de una rutina encuentra
      sus llamadas. Una rutina Pascal tiene DOS lineas de definicion
      (declaracion adelantada e implementacion) y solo se aceptaba una: el
      flujo natural (delphi_symbols da la declaracion -> "quien la usa")
      contestaba "nadie" sobre una rutina con llamantes. Respuesta
      EQUIVOCADA, no ausente.
  R1b los descartes se LISTAN, no solo se cuentan (la descripcion de la tool
      promete que nunca se tiran en silencio)
  R2  delphi_search devuelve el texto del fichero VERBATIM - el filtro de
      salida reescribia "D:\\" a "srvd:\\" DENTRO de la linea, asi que un
      ancla copiada de un resultado no casaba nunca - mientras que el campo
      "path" SI sale enmascarado
  R3  delphi_build sobre algo que no es un proyecto se niega por su motivo
      real, sin inventarse una tarea <exec> ni nombrar AllowBuildScripts
  R4  delphi_read sobre una CARPETA lo dice; sobre un fichero que falta usa
      "error:" (corrige y repite), no "RECHAZADO:" (no insistas)
  R5  delphi_list sobre un FICHERO lo dice
  R6  una negativa que viaja dentro de un objeto JSON no dice "ok": true
  R6d (rondas de Hermes de la 1.31.1) la cuarentena de UPLOAD-011 no se repite en SYS-045
  R7  la coletilla del buzon no anuncia el correo de OTROS agentes

Usage:  python tests/python/test_round31.py [path-to-DelphiLspMcp.exe]
"""
import json
import os
import time
import mcp_cliente as mc
from mcp_cliente import check

REPO = mc.REPO
BASE = mc.carpeta('round31')
EXEDIR = os.path.join(BASE, 'srv')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(EXEDIR)

# Fichero con una letra de unidad REAL dentro: es lo que el filtro de salida
# reescribia. Se escribe aqui y no se busca en el README para que la bateria
# no dependa de lo que diga la documentacion ese dia.
CEBO = 'Roots=D:\\Projects\\App;D:\\Projects\\Shared'
open(os.path.join(JAIL, 'cebo.md'), 'w').write(
    'linea uno\n%s\nlinea tres\n' % CEBO)

# Un proyecto con una COPIA de si mismo en la papelera del servidor. La copia
# no es un proyecto que se pueda abrir, asi que no debe declararse - pero
# tampoco debe desaparecer sin decir nada.
PROY = os.path.join(JAIL, 'proy')
# Con la fecha de HOY (v1.0.14): el recorredor purga al pasar las carpetas de
# dia caducadas (>15 dias), y una fija como '20260101' desaparecia -con razon-
# antes de que R8b/R8c pudieran contarla. Lo que se mide aqui es que la
# papelera se ESCONDE y se CUENTA, no cuanto dura.
BASURA = os.path.join(PROY, mc.PAPELERA, mc.dia_de_papelera())
os.makedirs(BASURA)
DPROJ_MIN = ('<?xml version="1.0" encoding="utf-8"?>\n'
             '<Project><PropertyGroup><MainSource>App.dpr</MainSource>'
             '</PropertyGroup></Project>\n')
open(os.path.join(PROY, 'App.dproj'), 'w').write(DPROJ_MIN)
open(os.path.join(BASURA, 'App.dproj'), 'w').write(DPROJ_MIN)

# Correo dirigido a OTRO agente: no es nuestro, no podemos leerlo ni
# limpiarlo, y no tiene por que salir en nuestras respuestas.
BUZON = mc.buzon(os.path.join(EXEDIR, 'messages'), 'otro-agente', ws='R26')
os.makedirs(BUZON)
open(os.path.join(BUZON, '20260920_000000_algo.md'), 'w').write(
    '# Para otro agente\n\nEsto no es para quien lee.\n')

TOK = 'r26'
PORT = mc.puerto_libre()

open(os.path.join(EXEDIR, 'settings.ini'), 'w').write('\n'.join([
    '[Server]', 'BindIP=127.0.0.1', '',
    '[Workspace.R26]',
    'Token=%s' % TOK,
    # el repo, de SOLO LECTURA: R1 lo lee y nada mas; con escritura, el recorredor que purga
    # papeleras caducadas al pasar podia tocar las del repo (revisor de baterias de la 1.27)
    'Roots=%s' % JAIL,
    'ReadOnlyRoots=%s' % REPO,
    '',
]))

proc = mc.lanza_http(EXE, PORT, mc.entorno())
# sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
cli = mc.Http(PORT, TOK, t=180, respaldo_json=True)
cli.session('r26')
call = cli.call

try:
    # ------------------------------------------------------------ R1 / R1b
    # Se localizan las apariciones reales con delphi_search en vez de fijar
    # numeros de linea: el fichero se edita y la bateria no debe envejecer.
    ayuda = os.path.join(REPO, 'src', 'Server', 'Mcp.Tools.Help.pas')
    hits = json.loads(call('delphi_search', {
        'root': ayuda, 'query': 'OneTool', 'wholeword': True}))
    hits = mc.aciertos(hits)
    lineas = sorted(h['line0'] for h in hits)
    check('R1 preparacion: OneTool aparece >=3 veces en Mcp.Tools.Help.pas',
          len(lineas) >= 3, lineas)

    if len(lineas) >= 3:
        # La ULTIMA aparicion es una llamada; la del CUERPO es la que fallaba.
        # El cuerpo es la 2a (declaracion adelantada, cuerpo, llamadas...).
        cuerpo = lineas[1]
        col = hits[[h['line0'] for h in hits].index(cuerpo)][
            'character0']
        refs = json.loads(call('delphi_references', {
            'path': ayuda, 'line': cuerpo, 'character': col + 1}))
        # line0, como las de search (desde la 1.15.0 'line' es la 1-based)
        confirmadas = sorted(c['line0'] for c in mc.aciertos(refs, 'confirmed'))
        check('R1 preguntando DESDE EL CUERPO salen las llamadas, no solo '
              'ella misma (%s de %s)' % (len(confirmadas), len(lineas)),
              len(confirmadas) >= 3,
              'confirmed=%s reales=%s' % (confirmadas, lineas))

    # ---------------------------------------------------------------- R1b
    # Los descartes se LISTAN, medido sobre un fixture que TIENE descartes.
    # OneTool no tiene homonimos en Mcp.Tools.Help.pas (rejectedHomonyms 0,
    # rejected []) y "0 >= 0" pasaba sin medir nada (2026-09-26). Aqui, dos
    # units con su propio Saluda y un .dpr que llama a las dos: preguntando
    # desde UUno, los TRES Saluda de UDos (declaracion, cuerpo y llamada) son
    # homonimos, y cada uno tiene que salir LISTADO, diciendo a donde resolvio.
    HOMO = os.path.join(JAIL, 'homo')
    call('delphi_create', {'kind': 'project-console', 'name': 'Homo', 'dir': HOMO})
    UNIDAD = ('unit %s;\r\n\r\ninterface\r\n\r\nprocedure Saluda;\r\n\r\n'
              'implementation\r\n\r\nprocedure Saluda;\r\nbegin\r\n  Writeln(%s);\r\n'
              'end;\r\n\r\nend.\r\n')
    UUNO = os.path.join(HOMO, 'UUno.pas')
    open(UUNO, 'w', newline='').write(UNIDAD % ('UUno', "'uno'"))
    open(os.path.join(HOMO, 'UDos.pas'), 'w', newline='').write(UNIDAD % ('UDos', "'dos'"))
    # (R1d) una unidad con una rutina ANIDADA y dos llamadas, en el mismo proyecto
    UANI = os.path.join(HOMO, 'UAnidada.pas')
    open(UANI, 'w', newline='').write(
        'unit UAnidada;\r\n\r\ninterface\r\n\r\nprocedure Externa;\r\n\r\nimplementation\r\n\r\n'
        'procedure Externa;\r\n\r\n  function Interna(A: Integer): Integer;\r\n  begin\r\n'
        '    Result := A + 1;\r\n  end;\r\n\r\nbegin\r\n  Writeln(Interna(1));\r\n'
        '  Writeln(Interna(2));\r\nend;\r\n\r\nend.\r\n')
    # (R1f-R1i) la homonima HERMANA de una anidada: el Ayuda de Baz, sin llamadas, y
    # el otro overload de Interna2. El motor lleva la cabecera de cada una a la rutina
    # que la contiene: corregido solo el cursor, el gemelo salia esa rutina y la
    # hermana se confirmaba (y rename la renombraba; revisor de version de la 1.18.1)
    UHER = os.path.join(HOMO, 'UHermanas.pas')
    open(UHER, 'w', newline='').write(
        'unit UHermanas;\r\n\r\ninterface\r\n\r\ntype\r\n  TFoo = class\r\n    procedure Bar;\r\n'
        '    procedure Baz;\r\n  end;\r\n\r\nprocedure Externa2;\r\n\r\nimplementation\r\n\r\n'
        'procedure TFoo.Bar;\r\n\r\n  procedure Ayuda;\r\n  begin\r\n    Writeln(1);\r\n  end;\r\n\r\n'
        'begin\r\n  Ayuda;\r\n  Ayuda;\r\nend;\r\n\r\n'
        'procedure TFoo.Baz;\r\n\r\n  procedure Ayuda;\r\n  begin\r\n    Writeln(2);\r\n  end;\r\n\r\n'
        'begin\r\nend;\r\n\r\n'
        'procedure Externa2;\r\n\r\n  function Interna2(A: Integer): Integer; overload;\r\n  begin\r\n'
        '    Result := A;\r\n  end;\r\n\r\n  function Interna2(const S: string): Integer; overload;\r\n'
        '  begin\r\n    Result := Length(S);\r\n  end;\r\n\r\nbegin\r\n  Writeln(Interna2(1));\r\nend;\r\n\r\n'
        'end.\r\n')
    # (R1j) ...y un METODO de la misma familia con el nombre de la anidada: con el
    # gemelo en la rutina de fuera, la clase objetivo salia la del metodo que la
    # contiene, y los Ayuda de TBase y TFoo se confirmaban "via override"
    UMET = os.path.join(HOMO, 'UMetodo.pas')
    open(UMET, 'w', newline='').write(
        'unit UMetodo;\r\n\r\ninterface\r\n\r\ntype\r\n  TBase = class\r\n    procedure Ayuda; virtual;\r\n'
        '  end;\r\n\r\n  TFoo = class(TBase)\r\n    procedure Bar;\r\n    procedure Ayuda; override;\r\n'
        '  end;\r\n\r\nimplementation\r\n\r\nprocedure TBase.Ayuda;\r\nbegin\r\nend;\r\n\r\n'
        'procedure TFoo.Ayuda;\r\nbegin\r\nend;\r\n\r\nprocedure TFoo.Bar;\r\n\r\n  procedure Ayuda;\r\n'
        '  begin\r\n    Writeln(3);\r\n  end;\r\n\r\nbegin\r\n  Ayuda;\r\nend;\r\n\r\nend.\r\n')
    # (R1l) ...con un nombre de UNA letra: el gemelo y los candidatos se preguntan uno
    # dentro, y detras de una letra la correccion no la veia - rename renombraba la Q
    # hermana (revisor de version de la 1.18.1, segunda ronda)
    UUNA = os.path.join(HOMO, 'UUnaLetra.pas')
    open(UUNA, 'w', newline='').write(
        # ...con un descendiente que tiene un METODO Q: sin la correccion del gemelo, la
        # clase objetivo salia TQ y sus Q se confirmaban "via override" (revisor acotado)
        'unit UUnaLetra;\r\n\r\ninterface\r\n\r\ntype\r\n  TQ = class\r\n    procedure A1;\r\n    procedure A2;\r\n'
        '  end;\r\n\r\n  TQHija = class(TQ)\r\n    procedure Q;\r\n  end;\r\n\r\nvar\r\n  H: TQHija;\r\n\r\n'
        'implementation\r\n\r\nprocedure TQ.A1;\r\n\r\n  procedure Q;\r\n  begin\r\n'
        '    Writeln(5);\r\n  end;\r\n\r\nbegin\r\n  Q;\r\nend;\r\n\r\nprocedure TQ.A2;\r\n\r\n'
        '  procedure Q;\r\n  begin\r\n    Writeln(6);\r\n  end;\r\n\r\nbegin\r\nend;\r\n\r\n'
        'procedure TQHija.Q;\r\nbegin\r\n  H.Q;\r\nend;\r\n\r\nend.\r\n')
    # (R1m) ...y una clase GENERICA: el lector de cabeceras no cruzaba '<T>.' y en
    # 'function TGen<T>.Bar' tomaba TGen por el nombre: sus cabeceras salian homonimas
    # de si mismas en references de TGen (revisor de version de la 1.18.1)
    UGEN = os.path.join(HOMO, 'UGen.pas')
    open(UGEN, 'w', newline='').write(
        'unit UGen;\r\n\r\ninterface\r\n\r\ntype\r\n  TGen<T> = class\r\n    function Bar: T;\r\n'
        '    constructor Create;\r\n  end;\r\n\r\n  TDic<K, V> = class\r\n    function Get(const AK: K): V;\r\n  end;\r\n\r\n'
        'var\r\n  G: TGen<Integer>;\r\n  D: TDic<string, Integer>;\r\n\r\nimplementation\r\n\r\n'
        'function TGen<T>.Bar: T;\r\nbegin\r\n  Result := Default(T);\r\nend;\r\n\r\n'
        'constructor TGen<T>.Create;\r\nbegin\r\nend;\r\n\r\n'
        # ...y uno de DOS parametros (TDic<K, V>.Get salia homonima de si misma tambien)
        'function TDic<K, V>.Get(const AK: K): V;\r\nbegin\r\n  Result := Default(V);\r\nend;\r\n\r\nend.\r\n')
    open(os.path.join(HOMO, 'Homo.dpr'), 'w', newline='').write(
        "program Homo;\r\n\r\n{$APPTYPE CONSOLE}\r\n\r\nuses\r\n  System.SysUtils,\r\n"
        "  UUno in 'UUno.pas',\r\n  UDos in 'UDos.pas',\r\n  UAnidada in 'UAnidada.pas',\r\n"
        "  UHermanas in 'UHermanas.pas',\r\n  UMetodo in 'UMetodo.pas',\r\n  UUnaLetra in 'UUnaLetra.pas',\r\n"
        "  UGen in 'UGen.pas';\r\n\r\n"
        "begin\r\n  UUno.Saluda;\r\n  UDos.Saluda;\r\n  UAnidada.Externa;\r\nend.\r\n")
    _uno = open(UUNO).read().split('\n')
    _decl = [i for i, x in enumerate(_uno) if x.strip() == 'procedure Saluda;'][0]
    hom = mc.como_json(call('delphi_references', {
        'path': UUNO, 'line': _decl, 'character': _uno[_decl].index('Saluda') + 1}))
    rej = mc.aciertos(hom, 'rejected')
    check('R1b los descartes se listan, no solo se cuentan',
          hom.get('rejectedHomonyms') == 3 and len(rej) == 3 and
          all(x.get('resolvedTo', '').lower().endswith('udos.pas') for x in rej) and
          any(x.get('text', '').strip() == 'UDos.Saluda;' and
              x.get('path', '').lower().endswith('homo.dpr') for x in rej),
          'rejectedHomonyms=%s rejected=%s' % (hom.get('rejectedHomonyms'), [
              (os.path.basename(x.get('path', '')), x.get('line'),
               os.path.basename(x.get('resolvedTo', ''))) for x in rej]))
    # resolvedLine cambio de base con la MISMA clave en la 1.15.0 (0-based ->
    # 1-based, y nace resolvedLine0): se fija contra la linea de disco de UDos,
    # que es la de 'procedure Saluda;' (revisor de baterias)
    _dos = open(os.path.join(HOMO, 'UDos.pas'), newline='').read().split('\r\n')
    check('R1b ...resolvedLine es la 1-based de disco donde resolvio (y resolvedLine0 la 0-based)',
          bool(rej) and all(x.get('resolvedLine0') == x.get('resolvedLine', 0) - 1
                            and _dos[x['resolvedLine'] - 1].strip() == 'procedure Saluda;' for x in rej),
          [(x.get('resolvedLine'), x.get('resolvedLine0')) for x in rej])
    # R1c el rename los da como lookalikes, agrupados como todas las listas:
    # ninguna bateria leia esa lista (revisor de baterias de la 1.15.0)
    rn = mc.como_json(call('delphi_rename_symbol', {
        'path': UUNO, 'line': _decl, 'character': _uno[_decl].index('Saluda') + 1, 'newname': 'SaludaX'}))
    look = mc.aciertos(rn, 'lookalikes')
    # (desde la 1.38 el compilador dice de los tres que son otro simbolo: ya no lo niegan, y siguen listados)
    check('R1c rename: los homonimos en lookalikes, por carpeta y fichero (cada uno una vez); el compilador los da por otro '
          'simbolo y no lo niegan (RENAME-046)',
          rn.get('applicable') is True and mc.es(str(rn.get('warnings')), 'SN_RENAME_RESUELTOS_FMT')
          and len(look) == 3 and mc.unicos(rn, 'lookalikes')
          and all(x.get('line0') == x.get('line', 0) - 1 and 'character0' in x for x in look),
          json.dumps(rn.get('lookalikes'))[:300])
    # R1d (1.18.1) preguntando desde la CABECERA de una rutina ANIDADA salen sus
    # llamadas: el motor contesta ahi la rutina que la contiene (Externa), y las
    # dos llamadas reales, que resuelven a Interna, salian homonimas (medido el
    # 10-oct-2026 con Comprueba en Lsp.FormRender). R1e: el rename las renombra.
    _ani = open(UANI).read().split('\n')
    _cab = [i for i, x in enumerate(_ani) if 'function Interna(' in x][0]
    _llamadas = [i for i, x in enumerate(_ani) if 'Writeln(Interna(' in x]
    ani = mc.como_json(call('delphi_references', {
        'path': UANI, 'line': _cab, 'character': _ani[_cab].index('Interna') + 1}))
    conf = sorted(c['line0'] for c in mc.aciertos(ani, 'confirmed'))
    check('R1d references desde la cabecera de una rutina ANIDADA: la cabecera y sus dos llamadas, sin '
          'homonimos (la definicion era la rutina de fuera)',
          conf == sorted([_cab] + _llamadas) and ani.get('rejectedHomonyms') == 0,
          'confirmed=%s esperadas=%s definition=%s rejected=%s' % (
              conf, sorted([_cab] + _llamadas), ani.get('definition'), ani.get('rejectedHomonyms')))
    rn = mc.como_json(call('delphi_rename_symbol', {
        'path': UANI, 'line': _cab, 'character': _ani[_cab].index('Interna') + 1, 'newname': 'InternaX'}))
    check('R1e ...y el rename de la anidada cambia las tres (aplicable)',
          rn.get('applicable') is True and len(mc.aciertos(rn, 'changes')) == 3,
          json.dumps(rn)[:400])
    def lineas(j, campo, fichero):
        """Las line0 de un campo de references que son de ESE fichero."""
        return sorted(c['line0'] for c in mc.aciertos(j, campo) if c.get('path', '').endswith(fichero))
    _her = open(UHER).read().split('\n')
    _ayudas = [i for i, x in enumerate(_her) if x.strip() == 'procedure Ayuda;']   # la de Bar, la de Baz
    _llam = [i for i, x in enumerate(_her) if x.strip() == 'Ayuda;']
    her = mc.como_json(call('delphi_references', {
        'path': UHER, 'line': _ayudas[0], 'character': _her[_ayudas[0]].index('Ayuda') + 1}))
    conf = lineas(her, 'confirmed', 'UHermanas.pas')
    rej = lineas(her, 'rejected', 'UHermanas.pas')
    # Desde V40 (1.25) una anidada se busca solo en su rutina: el Ayuda de Baz ya no es ni
    # candidato, y lo que se vigila es que no se confirme (se confirmaba, via la rutina de fuera)
    check('R1f references desde el Ayuda anidado de Bar: el y sus dos llamadas, solo en su rutina; el Ayuda de Baz, no',
          conf == sorted([_ayudas[0]] + _llam) and _ayudas[1] not in conf + rej
          and (her.get('localTo') or {}).get('routine') == 'TFoo.Bar'
          and not any(c.get('via') for c in mc.aciertos(her, 'confirmed')),
          'confirmed=%s rejected=%s esperadas=%s' % (conf, rej, sorted([_ayudas[0]] + _llam)))
    rn = mc.como_json(call('delphi_rename_symbol', {
        'path': UHER, 'line': _ayudas[0], 'character': _her[_ayudas[0]].index('Ayuda') + 1, 'newname': 'AyudaX'}))
    check('R1g ...y el rename no renombra el de Baz: aplicable, y sus cambios son los tres de Bar',
          rn.get('applicable') is True and sorted(c.get('line0') for c in mc.aciertos(rn, 'changes')) == sorted([_ayudas[0]] + _llam),
          json.dumps(rn)[:400])
    check('R1g ...y cada fila de changes, la de la definicion tambien, trae su character0',
          all('character0' in c for c in mc.aciertos(rn, 'changes')), json.dumps(rn)[:600])
    _ovl = [i for i, x in enumerate(_her) if 'function Interna2(' in x]
    _call2 = [i for i, x in enumerate(_her) if 'Writeln(Interna2(1))' in x]
    ovl = mc.como_json(call('delphi_references', {
        'path': UHER, 'line': _ovl[0], 'character': _her[_ovl[0]].index('Interna2') + 1}))
    conf = lineas(ovl, 'confirmed', 'UHermanas.pas')
    rej = lineas(ovl, 'rejected', 'UHermanas.pas')
    check('R1h el otro overload anidado es homonimo: references da el primero y su llamada',
          conf == sorted([_ovl[0]] + _call2) and rej == [_ovl[1]], 'confirmed=%s rejected=%s' % (conf, rej))
    d = mc.como_json(call('delphi_definition', {
        'path': UHER, 'line': _ayudas[0], 'character': _her[_ayudas[0]].index('Ayuda') + 1}))
    dl = d.get('line0', d.get('range', {}).get('start', {}).get('line'))
    check('R1i delphi_definition sobre la cabecera de una anidada la da a ella, no la rutina de fuera',
          dl == _ayudas[0], json.dumps(d)[:300])
    _met = open(UMET).read().split('\n')
    _anid = [i for i, x in enumerate(_met) if x == '  procedure Ayuda;'][0]
    _llam = [i for i, x in enumerate(_met) if x.strip() == 'Ayuda;']
    met = mc.como_json(call('delphi_references', {
        'path': UMET, 'line': _anid, 'character': _met[_anid].index('Ayuda') + 1}))
    conf = mc.aciertos(met, 'confirmed')
    check('R1j ...con un metodo Ayuda en la familia (TBase, TFoo): la anidada y su llamada, y ningun '
          'metodo "via override"',
          all(c.get('path', '').endswith('UMetodo.pas') for c in conf)
          and lineas(met, 'confirmed', 'UMetodo.pas') == sorted([_anid] + _llam) and not any(c.get('via') for c in conf),
          json.dumps(conf)[:400])
    _una = open(UUNA).read().split('\n')
    _qs = [i for i, x in enumerate(_una) if x == '  procedure Q;']   # la de A1, la de A2
    _llq = [i for i, x in enumerate(_una) if x.strip() == 'Q;']
    una = mc.como_json(call('delphi_references', {
        'path': UUNA, 'line': _qs[0], 'character': _una[_qs[0]].index('Q')}))
    rn = mc.como_json(call('delphi_rename_symbol', {
        'path': UUNA, 'line': _qs[0], 'character': _una[_qs[0]].index('Q'), 'newname': 'QQ'}))
    _hija = [i for i, x in enumerate(_una) if x in ('    procedure Q;', 'procedure TQHija.Q;', '  H.Q;')]
    check('R1l una anidada de UNA letra: references da ella y su llamada; la Q hermana y el metodo Q de la '
          'hija, no (ningun "via override"); y rename solo cambia esas dos',
          lineas(una, 'confirmed', 'UUnaLetra.pas') == sorted([_qs[0]] + _llq) and len(_hija) == 3
          and not set([_qs[1]] + _hija) & set(lineas(una, 'confirmed', 'UUnaLetra.pas'))
          and not any(c.get('via') for c in mc.aciertos(una, 'confirmed'))
          and rn.get('applicable') is True and sorted(c.get('line0') for c in mc.aciertos(rn, 'changes')) == sorted([_qs[0]] + _llq),
          'confirmed=%s rejected=%s rename=%s' % (lineas(una, 'confirmed', 'UUnaLetra.pas'),
                                                  lineas(una, 'rejected', 'UUnaLetra.pas'), json.dumps(rn)[:200]))
    _gen = open(UGEN).read().split('\n')
    _uso = [i for i, x in enumerate(_gen) if 'G: TGen<Integer>;' in x][0]
    _cabs = [i for i, x in enumerate(_gen) if x.startswith(('function TGen<T>.', 'constructor TGen<T>.'))]
    _cabd = [i for i, x in enumerate(_gen) if x.startswith('function TDic<K, V>.')]
    _usod = [i for i, x in enumerate(_gen) if 'D: TDic<string, Integer>;' in x][0]
    dic = mc.como_json(call('delphi_references', {
        'path': UGEN, 'line': _usod, 'character': _gen[_usod].index('TDic') + 1}))
    gen = mc.como_json(call('delphi_references', {
        'path': UGEN, 'line': _uso, 'character': _gen[_uso].index('TGen') + 1}))
    check('R1m references de una clase GENERICA: sus cabeceras TGen<T>.Bar y .Create no salen homonimas de si mismas',
          len(_cabs) == 2 and not set(_cabs) & set(lineas(gen, 'rejected', 'UGen.pas'))
          and set(_cabs) <= set(lineas(gen, 'confirmed', 'UGen.pas'))
          and len(_cabd) == 1 and not set(_cabd) & set(lineas(dic, 'rejected', 'UGen.pas')),
          'TGen confirmed=%s rejected=%s cabeceras=%s | TDic rejected=%s cabecera=%s' % (
              lineas(gen, 'confirmed', 'UGen.pas'), lineas(gen, 'rejected', 'UGen.pas'), _cabs,
              lineas(dic, 'rejected', 'UGen.pas'), _cabd))
    # R1k (1.18.1) un proyecto bajo una carpeta con una ENYE: DelphiLSP contesta con
    # la enye SIN escapar en la uri y UriToPath la pasaba por la pagina ANSI -
    # SYS-006 'No mapping for the Unicode character' en definition, references y
    # hover (revisor de version de la 1.18.1; medido el 10-oct-2026)
    ENYE = os.path.join(JAIL, 'año', 'prb')
    call('delphi_create', {'kind': 'project-console', 'name': 'Prb', 'dir': ENYE})
    UPRB = os.path.join(ENYE, 'UPrb.pas')
    open(UPRB, 'w', newline='').write(
        'unit UPrb;\r\n\r\ninterface\r\n\r\nprocedure Externa;\r\n\r\nimplementation\r\n\r\n'
        'procedure Uno;\r\nbegin\r\nend;\r\n\r\nprocedure Externa;\r\nbegin\r\n  Uno;\r\n  Uno;\r\nend;\r\n\r\nend.\r\n')
    open(os.path.join(ENYE, 'Prb.dpr'), 'w', newline='').write(
        "program Prb;\r\n\r\n{$APPTYPE CONSOLE}\r\n\r\nuses\r\n  UPrb in 'UPrb.pas';\r\n\r\nbegin\r\n  Externa;\r\nend.\r\n")
    # ...y los diagnosticos: se esperaban por la uri escrita por PathToUri y el motor
    # la notifica con la enye tal cual: no llegaban nunca (41 s y in-progress)
    dg = call('delphi_diagnostics', {'path': UPRB}, t=300)
    check('R1k los diagnosticos de una unit bajo una carpeta con enye llegan (se esperaban sin fin)',
          mc.como_json(dg).get('errors') == 0 and 'in-progress' not in dg, dg[:300])
    respuestas = []
    for tool in ('delphi_definition', 'delphi_references', 'delphi_hover'):
        for _ in range(10):
            r = call(tool, {'path': UPRB, 'line': 14, 'character': 3})
            if mc.abre(r, 'SR_REFS_WARMING_FMT') or mc.abre(r, 'SR_LSP_WARMING'):  # el motor aun calienta
                time.sleep(4)
                continue
            break
        respuestas.append(r)
    d, rf, h = respuestas
    check('R1k un proyecto bajo una carpeta con enye: definition, references y hover contestan (daban SYS-006)',
          mc.como_json(d).get('line0') == 8 and len(mc.aciertos(mc.como_json(rf), 'confirmed')) == 3
          and 'Uno' in h and not mc.fallo(h) and not any(mc.es(x, 'SR_SYS_TOOL_FAILED_FMT') for x in respuestas),
          'definition line0=%s | references confirmed=%s rejected=%s unverified=%s | hover=%s' % (
              mc.como_json(d).get('line0'), [c.get('line0') for c in mc.aciertos(mc.como_json(rf), 'confirmed')],
              mc.como_json(rf).get('rejectedHomonyms'), len(mc.aciertos(mc.como_json(rf), 'unverified')), h[:200]))

    # ----------------------------------------------------------------- R2
    r = json.loads(call('delphi_search', {
        'root': JAIL, 'query': 'Roots=', 'pattern': '*.md'}))
    linea = mc.aciertos(r)[0]['text'] if mc.aciertos(r) else ''
    ruta = mc.aciertos(r)[0]['path'] if mc.aciertos(r) else ''
    check('R2 el texto del fichero llega VERBATIM (un ancla copiada de aqui '
          'casa con el disco)', linea.strip() == CEBO, repr(linea))
    check('R2b la RUTA si sale enmascarada como unidad virtual',
          mc.es_virtual(ruta), ruta)

    # ----------------------------------------------------------------- R3
    # un .md de SU jaula: el del repo, ahora de solo lectura, lo para antes la regla de
    # un proyecto de referencia (GUARD-016), y R3 mide la de "no es un proyecto"
    md = os.path.join(JAIL, 'NOTAS.md')
    open(md, 'w', encoding='utf-8').write('# notas\n')
    t = call('delphi_build', {'project': md, 'platform': 'Win64'})
    check('R3 build sobre un .md se niega por no ser un proyecto',
          mc.es(t, 'SR_BUILD_NOT_A_PROJECT_FMT'), t[:200])
    # Ojo con buscar 'exec' a secas: el envoltorio "Error executing tool:"
    # lo contiene, y el primer intento de este check dio un falso rojo.
    # R3b/R3c miran la negativa CONCRETA ("no es un proyecto" como error de
    # la tool): lo que no dice NO vale nada si no ha dicho eso.
    check('R3b y NO se inventa una tarea <exec> ni nombra AllowBuildScripts',
          mc.es(t, 'SR_BUILD_NOT_A_PROJECT_FMT') and
          'AllowBuildScripts' not in t and '<exec>' not in t.lower(), t[:200])
    check('R3c la negativa no se disfraza de fallo interno del servidor',
          mc.resultado(t) in ('INVALID_PARAM', 'NOT_FOUND') and mc.es(t, 'SR_BUILD_NOT_A_PROJECT_FMT'), t[:200])

    # ----------------------------------------------------------------- R4
    t = call('delphi_read', {'path': os.path.join(REPO, 'src')})
    check('R4 delphi_read sobre una CARPETA lo dice',
          mc.es(t, 'SR_LSP_IS_FOLDER_FMT') and 'delphi_list' in t, t[:200])
    t = call('delphi_read', {
        'path': os.path.join(REPO, 'src', 'Server', 'NoExisteJamas.pas')})
    check('R4b un fichero que falta es "error:", no "RECHAZADO:" (regla 11)',
          mc.resultado(t) in ('INVALID_PARAM', 'NOT_FOUND') and mc.es(t, 'SR_LSP_NO_FILE_FMT'), t[:200])

    # ----------------------------------------------------------------- R5
    t = call('delphi_list', {
        'root': os.path.join(REPO, 'README.md')})
    check('R5 delphi_list sobre un FICHERO lo dice',
          mc.es(t, 'SR_LIST_IS_FILE_FMT') and 'delphi_read' in t, t[:200])

    # ----------------------------------------------------------------- R6
    # una negativa DENTRO de un objeto JSON con mas campos que su error va por la rama del objeto de
    # ToolsManager: delphi_upload con el sha256 de lo ensamblado que no cuadra (path, size, nextOffset,
    # quarantined + error). Hasta la 1.31.1 era discover de una carpeta que no existe, un objeto con SOLO su
    # error, que desde entonces viaja como la negativa en prosa (R6c). Antes aun, run sin AllowTests, que se
    # niega en PROSA y la rama del objeto no corria nunca (revisor de baterias de la 1.27)
    R6F = os.path.join(JAIL, 'r6-upload.txt')
    cli.call_msg('delphi_upload', {'path': R6F, 'chunkbase64': 'aG9sYQ==', 'offset': 0})
    r = cli.call_msg('delphi_upload', {'path': R6F, 'chunkbase64': 'aG9sYQ==', 'offset': 4, 'sha256': '0' * 64})
    sc = r.get('result', {}).get('structuredContent', {})
    t6 = mc.texto(r)
    check('R6 preparacion: la negativa viaja DENTRO de un objeto JSON con mas campos (su campo error)',
          t6.lstrip().startswith('{') and mc.abre(t6, 'SR_UPLOAD_SHA_MISMATCH_FMT') and 'text' not in sc,
          t6[:200])
    check('R6 una negativa dentro de un objeto JSON no dice ok:true',
          sc.get('ok') is False, json.dumps(sc)[:200])
    check('R6b y lleva el code de SU etiqueta, legible por maquina',
          # la clase, de la etiqueta de SU constante, no a mano (revisor del diff de la cola de la 1.27)
          sc.get('code') == mc.resultado(mc.catalogo()['SR_UPLOAD_SHA_MISMATCH_FMT']) != '', json.dumps(sc)[:200])
    # R6d (rondas de Hermes de la 1.31.1): la copia en cuarentena ya la nombra "quarantined"; SYS-045 la repetia
    # como copia "tomada antes de escribir" (la nota no veia la ruta cruda escapada como JSON)
    check('R6d la cuarentena de UPLOAD-011 no sale otra vez en SYS-045 (ROJO contra la r3)',
          sc.get('quarantined') and 'backups' not in sc and not mc.es(t6, 'SN_COPIAS_DE_LA_LLAMADA_FMT'),
          json.dumps(sc)[:400])
    # R6c (1.31.1; completo de Hermes con qwen4-35b-a3b-nvfp4, 6-dic-2026): un objeto con SOLO su error con
    # etiqueta ES esa negativa: sale como la de prosa. Viajaba el objeto entero como texto del error, con el ok y
    # el code pegados, y el cliente lo escapaba otra vez dentro de su propio "error"
    r = cli.call_msg('delphi_test', {
        'command': 'discover',
        'path': os.path.join(JAIL, 'NoExisteEstaCarpeta')})
    sc = r.get('result', {}).get('structuredContent', {})
    t6 = mc.texto(r)
    check('R6c un objeto con SOLO su error sale como la negativa en prosa: su etiqueta abre el texto y '
          'structuredContent es {text, ok:false, code} (ROJO contra a36b5fef: el objeto entero como texto)',
          mc.abre(t6, 'SR_TEST_NOPATH_FMT') and not t6.lstrip().startswith('{')
          and mc.abre(sc.get('text', ''), 'SR_TEST_NOPATH_FMT') and sc.get('ok') is False
          and sc.get('code') == mc.resultado(mc.catalogo()['SR_TEST_NOPATH_FMT']) != '', (t6[:200], json.dumps(sc)[:200]))

    # ----------------------------------------------------------------- R7
    t = call('delphi_help', {'command': 'tasks'})
    # la respuesta de VERDAD (la tabla de tasks), y sin el correo ajeno
    check('R7 la respuesta no anuncia el correo de otros agentes',
          mc.abre(t, 'SN_HELP_TASKS') and
          not mc.es(t, 'SN_MESSAGES_PENDING_FMT') and 'otro-agente' not in t, t[-200:])
    w = json.loads(call('delphi_workspace', {}))
    check('R7b ese correo se cuenta en delphi_workspace, que es la llamada '
          'de orientacion', w.get('server', {}).get('mailboxes') == 1,
          json.dumps(w.get('server', {}))[:200])

    # ----------------------------------------------------------------- R8
    # Las copias de la papelera no son proyectos que puedas abrir, asi que no
    # se declaran - pero desaparecer en silencio es la misma mentira que todo
    # lo de arriba: apuntar a __delphi-patch contestaba total 0 teniendo un
    # .dproj dentro. delphi_list ya lo hacia bien; el arreglo no habia viajado.
    r = json.loads(call('delphi_projects', {'root': PROY}))
    nombres = [p['path'] for p in mc.ficheros(r, 'projects')]
    check('R8 un barrido normal NO declara la copia de la papelera',
          r.get('total') == 1 and not any('delphi-patch' in n for n in nombres),
          json.dumps(r)[:240])
    check('R8b ...pero dice cuantas ha escondido, en vez de tragarselas',
          r.get('hidden') == 1 and 'hiddenNote' in r, json.dumps(r)[:240])
    r = json.loads(call('delphi_projects', {
        'root': os.path.join(PROY, mc.PAPELERA)}))
    check('R8c y si NOMBRAS la papelera como raiz, te la ensena (misma regla '
          'que delphi_list)', r.get('total') == 1, json.dumps(r)[:240])

    # ----------------------------------------------------------------- R9
    # La purga AL PASAR: el recorredor tira de la papelera por la que pasa las
    # carpetas de dia caducadas (mas de 15 dias), y solo esas. Vive con la
    # jaula desde el 9-oct-2026 (2.1f de la 1.18.0), con el nombre del dia y su
    # lector en Lsp.Casa. test_round47 P1-P3 ya la miden por delphi_list; aqui,
    # por delphi_search, el control que alli no hay: '2020-01-01' va ANTES del
    # limite como cadena y no es un dia, asi que solo lo salva el lector del
    # dia (un nombre como 'no-es-un-dia' va detras y sobrevivia sin el:
    # revisor de 9a9c4cc).
    PAP9 = os.path.join(JAIL, 'r9', mc._papelera()['BACKUP_SUB'])
    VIEJA = os.path.join(PAP9, '20200101')
    HOY9 = os.path.join(PAP9, mc.dia_de_papelera())
    OTRA9 = os.path.join(PAP9, '2020-01-01')
    for d in (VIEJA, HOY9, OTRA9):
        os.makedirs(d)
        open(os.path.join(d, 'copia.txt'), 'w').write('x\n')
    call('delphi_search', {'root': os.path.join(JAIL, 'r9'), 'query': 'nada-que-buscar'})
    check('R9 el recorredor purga al pasar el dia caducado (20200101) y deja el de hoy y lo que '
          'no es un dia aunque vaya antes del limite (2020-01-01)',
          not os.path.exists(VIEJA) and os.path.isdir(HOY9) and os.path.isdir(OTRA9),
          sorted(os.listdir(PAP9)) if os.path.isdir(PAP9) else 'sin papelera')

    # ---------------------------------------------------------------- R10
    # F1-5 (1.29): la salida del IDE por defecto es $(Platform)\$(Config), y una carpeta de PLATAFORMA es artefacto
    # para todas, no solo Win32 y Win64: Linux64\Prod (una config propia) se recorria como fuente
    R10 = os.path.join(JAIL, 'r10')
    for sub in ('src', os.path.join('Linux64', 'Prod'), os.path.join('Android64', 'Prod'), os.path.join('Win64', 'Prod')):
        os.makedirs(os.path.join(R10, sub))
        open(os.path.join(R10, sub, 'U.pas'), 'w').write('unit U;\n// TOKENR10\ninterface\nimplementation\nend.\n')
    r = json.loads(call('delphi_search', {'root': R10, 'query': 'TOKENR10'}))
    # (por el final de la ruta: R10 puede venir en 8.3 y la respuesta, larga)
    rutas = sorted(mc.real(h['path']) for h in mc.aciertos(r))
    check('R10 una carpeta con nombre de plataforma es artefacto (Linux64, Android64 como Win64): solo src',
          len(rutas) == 1 and rutas[0].lower().endswith('\\r10\\src\\u.pas'), (rutas, str(r)[:300]))
finally:
    try:
        proc.kill()
    except Exception:
        pass

mc.fin('test_round31')
