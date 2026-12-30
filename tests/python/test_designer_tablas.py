"""E2E battery for v1.12.0 - the designer tables come from the SOURCE of the
active Delphi (Lsp.DesignerMetaGen), not from units compiled into the exe:
the table of each framework lands in the server's cache with the fingerprint
of that source in its name; info knows the data components (and whatever was
installed from source); prop no longer answers a runtimeClass; going down a
class-typed property the lint accepts what a DESCENDANT of the declared type
publishes (TLabel.TextSettings declares TTextSettings, which publishes
nothing, and holds a TLabelTextSettings) and still warns about what no class
of that family publishes; TBitBtn.Style is the TButtonStyle of Vcl.Buttons.

The 1.12.0 review added: the server's cache is ITS OWN here (LOCALAPPDATA of
the battery: with the real one, a check could pass on a table another exe
left); whoever asks never generates (an edit says it did not check, DSGN-052,
apart from the EDIT-076 header and without "try again"); while a new table
is generated the previous one answers; the purge deletes what is old, the
leftover intermediates of a writer that died and the tables of an
uninstalled Delphi, and keeps what is
recent and what a NEWER server wrote; what a class streams by code
(DefineProperties: Left/Top, Explicit*) and the root object of a form are
not warned about; info says what a class streams by code and, for one that
publishes nothing, what its descendants publish.

1.13.0 (4-oct-2026): the header names the platform the source was read for
(the one of the installation's IDE: Win32 with bin/bds.exe, the usual one,
Win64 when there is only bin64/bds.exe); a
table that is there but cannot be read says DSGN-054 and does not judge; a
generation that fails says DSGN-053 and is remembered for a while (both
rules had no check).

Measured on 3-oct-2026 against the RTTI tables of 1.11.3: 100 % of the
properties identical (VCL 7.117, FMX 11.779) - designer-meta-por-version in
the vault. This battery checks what an agent sees.

Usage:  python tests/python/test_designer_tablas.py [path-to-DelphiLspMcp.exe]
"""
import glob, json, os, re, shutil, time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('designer-tablas')
EXE = mc.copia_exe(BASE, con_render=True)  # el preview de DSGN-206 (1.30.0) lleva sus renderizadores
APPDATA = os.path.join(BASE, 'appdata')
os.makedirs(APPDATA, exist_ok=True)
CACHE = mc.cache_servidor('designer', APPDATA)
# un intermedio de un escritor que murio a medias y uno de uno vivo (V17 de la 1.23)
VIEJO, FRESCO = mc.planta_intermedios(CACHE)
# la zona de biblioteca APAGADA, como en un workspace con nombre que no la declara:
# el generador lee las fuentes de la VCL y la FMX de la instalacion por la puerta
# con los lugares del MOTOR (el IDE y su biblioteca), no por la jaula. Con la zona
# encendida la jaula ya las dejaba leer y su mutante (leer por la jaula) seguia
# verde (P2 de la 1.18.0)
env = mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'LOCALAPPDATA': APPDATA, 'DELPHI_MCP_LIBRARY_ZONE': '0'})


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


def tablas():
    return sorted(os.path.basename(f) for f in glob.glob(os.path.join(CACHE, '*')))


# la tabla se genera en segundo plano (segundos): mc.espera_info pregunta
# otra vez mientras info diga DSGN-051
espera_info = mc.espera_info


# 1) cache VACIA: la primera edicion de un form no espera a la tabla ni la
# genera: lo escribe y dice que no lo valido, aparte de los avisos y sin
# "vuelve a llamar" (en una edicion, repetirla insertaria otra vez)
DFM0 = os.path.join(BASE, 'Primera.dfm')
open(DFM0, 'w', encoding='utf-8', newline='\r\n').write(
    'object FormPrimera: TFormPrimera\n  Caption = \'uno\'\nend\n')
srv = mc.Stdio(EXE, env, nombre='dt')
call = srv.call
r = call('delphi_edit', {'path': DFM0, 'old': "  Caption = 'uno'", 'new': "  Caption = 'dos'"})
check('cache vacia: la edicion se escribe', "Caption = 'dos'" in open(DFM0, encoding='utf-8').read(), r[:300])
check('cache vacia: la edicion dice que no valido (DSGN-052) y que no se repita',
      # (su cola del catalogo: '. The edit itself is done: do not repeat it.')
      mc.es(r, 'SN_DESIGNER_LINT_SIN_TABLA_FMT') and mc.trozo_de_formato('SN_DESIGNER_LINT_SIN_TABLA_FMT', -1) in r,
      r[:600])
check('cache vacia: la nota no va bajo la cabecera de avisos del disenador (EDIT-076)',
      not mc.es(r, 'SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT'), r[:600])

# 2) info espera a la que se esta generando y contesta del fuente
r = espera_info(call, {'command': 'info', 'classname': 'TButton', 'framework': 'vcl', 'filter': 'Caption'},
                lambda x: 'Caption' in x)
j = J(r)
check('info TButton (VCL): contesta de la tabla del Delphi activo',
      any(p.get('name') == 'Caption' for p in j.get('properties', [])), r[:400])
check('info: la nota dice que sale del fuente del Delphi activo (DSGN-018)',
      mc.abre(j.get('note', ''), 'SN_DESIGNER_INFO_NOTE'), j.get('note', '')[:200])

# 3) la cache: una tabla por marco de ESTA instalacion, con la huella del
# fuente en el nombre y una cabecera que dice de donde salio y quien la hizo
ws = J(call('delphi_workspace', {}))
version = str(ws.get('activeDelphi') or '')
patron = mc.patron_de_tablas(version)  # EL lector del nombre de una tabla (revisor de baterias de la 1.31.1)
ms = [m for m in (patron.match(n) for n in tablas()) if m]
check('cache: las tablas VCL y FMX de la %s, con su huella en el nombre' % version,
      sorted(m.group(2) for m in ms) == ['fmx', 'vcl'], str(tablas())[:400])
build = ms[0].group(1) if ms else 'x'
gen = int(ms[0].group(4)) if ms else 0
vcl = [os.path.join(CACHE, n) for n in tablas() if mc.patron_de_tablas(version, 'vcl').match(n)]
cab = open(vcl[0], encoding='utf-8-sig').readline() if vcl else ''
# la cabecera por SU formato, el del generador (CABECERA_DE_TABLA_FMT de Lsp.DesignerMetaGen), no por
# su ingles: marco, version, build, compilador y plataforma, unidades, carpetas, ms, servidor, generacion
CABECERA = re.match(mc.patron_de_formato('CABECERA_DE_TABLA_FMT', formato=mc.cadena_del_fuente(
    'Server/Lsp.DesignerMetaGen.pas', 'CABECERA_DE_TABLA_FMT')) + r'\s*$', cab)
check('cache: la cabecera dice de que build salio y que servidor la genero',
      CABECERA is not None and CABECERA.group(1) == 'VCL' and CABECERA.group(2) == version
      and CABECERA.group(3) != '' and CABECERA.group(9) != '', cab[:250])
check('cache: la cabecera dice con que plataforma se leyo el fuente (la del IDE)',
      CABECERA is not None and re.fullmatch(r'[\d.]+', CABECERA.group(4)) is not None
      and CABECERA.group(5) in ('Win32', 'Win64'), cab[:250])
# la purga de la cache, al generar, quita el intermedio viejo por SU lector (buscaba
# '.tmp', que ya no escribe nadie) y deja el de un escritor vivo (V17 de la 1.23)
check('cache: la purga quita el intermedio de un escritor muerto y deja el de uno vivo',
      not os.path.exists(VIEJO) and os.path.exists(FRESCO), os.listdir(CACHE))

# 4) lo que antes no estaba: los componentes de datos del propio RAD Studio
r = call('delphi_designer', {'command': 'info', 'classname': 'TDataSource', 'framework': 'vcl'})
check('info TDataSource: los componentes de datos estan (antes, DSGN-015)',
      any(p.get('name') == 'DataSet' for p in J(r).get('properties', [])), r[:300])
r = call('delphi_designer', {'command': 'info', 'classname': 'TClaseInventada', 'framework': 'vcl'})
check('info de una clase que no existe: DSGN-015 NOT_FOUND', mc.es(r, 'SR_DESIGNER_CLASS_FMT'), r[:200])

# 5) info dice lo que una clase guarda por codigo, y de una que no publica
# nada, lo que publican sus descendientes
j = J(call('delphi_designer', {'command': 'info', 'classname': 'TComponent', 'framework': 'vcl'}))
check('info TComponent: definedByCode trae Left y Top (DefineProperties)',
      'Left' in j.get('definedByCode', []) and 'Top' in j.get('definedByCode', []), str(j)[:300])
j = J(call('delphi_designer', {'command': 'info', 'classname': 'TTextSettings', 'framework': 'fmx'}))
check('info TTextSettings (FMX): lo que publican sus descendientes (DSGN-057)',
      'Trimming' in j.get('descendantsPublish', '') and mc.es(j.get('descendantsNote', ''), 'SN_DESIGNER_INFO_FAMILIA_FMT'),
      str(j)[:400])

# 6) prop: el tipo declarado, sin runtimeClass (el dato "A" se fue con el volcador)
r = call('delphi_designer', {'command': 'prop', 'classname': 'TLabel', 'framework': 'fmx',
                             'prop': 'TextSettings'})
j = J(r)
check('prop TLabel.TextSettings (FMX): clase TTextSettings', j.get('type') == 'TTextSettings', r[:300])
check('prop: ya no hay runtimeClass', 'runtimeClass' not in j, r[:300])

# 7) el lint FMX: lo que publica un descendiente del tipo declarado no se
# niega; lo que no publica nadie de la familia, si. Y los nombres VIEJOS de
# FMX: TTextControl los lee por compatibilidad con un ayudante
# (TTextPropLoader: Font.Size, Font.Family...), asi que un TLabel con
# Font.Size CARGA; Font.Color no lo lee nadie, y Color solo TText (con
# TTextPropLoaderEx): en un TButton es el VCL-ismo de siempre
FMX = os.path.join(BASE, 'Etiqueta.fmx')
open(FMX, 'w', encoding='utf-8', newline='\r\n').write(
"""object FormEtiqueta: TFormEtiqueta
  object Label1: TLabel
    TextSettings.Trimming = Character
    TextSettings.Fnt.Size = 12.000000000000000000
    Font.Size = 12.000000000000000000
    Font.Color = claRed
  end
  object Button1: TButton
    Color = claRed
  end
end
""")
r = call('delphi_designer', {'command': 'lint', 'path': FMX})
lineas = r.splitlines()
check('lint FMX: TextSettings.Trimming (de un descendiente) no se avisa',
      not any('TextSettings.Trimming' in l for l in lineas), r[:900])
# ' nor in any class that descends from it, ...', de su formato (SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT)
FAMILIA = mc.trozo_de_formato('SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT', 2)
check('lint FMX: TextSettings.Fnt (de nadie de la familia) se avisa',
      any('"Fnt"' in l and FAMILIA in l for l in lineas), r[:900])
check('lint FMX: Font.Size en un TLabel no se avisa (lo lee TTextControl por compatibilidad)',
      not any('Font.Size' in l for l in lineas), r[:900])
check('lint FMX: Font.Color en un TLabel se avisa (no lo lee nadie)',
      any('Font.Color' in l and '"Font"' in l for l in lineas), r[:900])
check('lint FMX: Color en un TButton se avisa (solo lo lee TText)',
      any('Color = claRed' in l and '"Color"' in l and 'TButton' in l for l in lineas), r[:900])

# 8) el lint VCL: TBitBtn.Style es el TButtonStyle de Vcl.Buttons, no el
# anidado de TCustomButton (bsSplitButton es de ese otro); y lo que el IDE
# escribe sin publicarlo (la raiz del form, Left/Top de un no visual, los
# Explicit*) no se avisa
DFM = os.path.join(BASE, 'Botones.dfm')
open(DFM, 'w', encoding='utf-8', newline='\r\n').write(
"""object FormBotones: TFormBotones
  TextHeight = 13
  PixelsPerInch = 96
  object Bit1: TBitBtn
    Style = bsNew
    ExplicitLeft = 5
  end
  object Bit2: TBitBtn
    Style = bsSplitButton
  end
  object ImageList1: TImageList
    Left = 10
    Top = 20
  end
end
""")
r = call('delphi_designer', {'command': 'lint', 'path': DFM})
check('lint VCL: TBitBtn Style = bsNew es valido', 'bsNew"' not in r, r[:600])
check('lint VCL: bsSplitButton no es de su TButtonStyle (y dice los validos)',
      'bsSplitButton' in r and 'bsAutoDetect' in r, r[:600])
check('lint VCL: ni la raiz (TextHeight, PixelsPerInch) ni lo guardado por codigo (Left/Top de un '
      'TImageList, ExplicitLeft) se avisan',
      not any(x in r for x in ('"TextHeight"', '"PixelsPerInch"', '"Left"', '"Top"', '"ExplicitLeft"')),
      r[:900])
check('lint VCL: un solo aviso (el de bsSplitButton)', mc.es(r, 'SN_DESIGNER_LINT_BAD_FMT') and ' 1 designer' in r, r[:600])
srv.cierra()

# 9) la purga y la tabla de antes. Se quitan las de ahora (se regeneran) y se
# plantan: una de otra huella de HACE DOS HORAS (se borra), otra de otra
# huella de AHORA (se queda: otro proceso puede estar usandola, y es la que
# contesta mientras se genera la nueva), una de una generacion MAS NUEVA
# vieja (es de otro servidor: se queda), la de un Delphi que no esta (se
# borra al arrancar). Los intermedios de un escritor muerto, en el 3: aqui se
# plantaba un .tmp, que no escribe nadie desde el escritor atomico (V17 de la 1.23)
for n in tablas():
    if patron.match(n):
        os.remove(os.path.join(CACHE, n))
hace2h = time.time() - 7200


def planta(nombre, texto, viejo):
    p = os.path.join(CACHE, nombre)
    open(p, 'w', encoding='utf-8').write(texto)
    if viejo:
        os.utime(p, (hace2h, hace2h))
    return nombre


FALSA = '# falsa\nC Vcl.StdCtrls:TButton\nP Vcl.StdCtrls:TButton Caption o TCaption\nP Vcl.StdCtrls:TButton Marca o Integer\n'
# Marca solo en la que debe contestar (TablaAnterior: misma build y generacion, la mas reciente); con la
# misma en las tres, "contesta la de antes" pasaba conteste cual contestase (revisor de baterias de la 1.27)
OTRA = FALSA.replace('Marca', 'Ajena')
vieja = planta(mc.nombre_de_tabla(version, build, 'vcl', 'a' * 12, gen), OTRA, True)
reciente = planta(mc.nombre_de_tabla(version, build, 'vcl', 'b' * 12, gen), FALSA, False)
nueva = planta(mc.nombre_de_tabla(version, build, 'vcl', 'c' * 12, gen + 97), OTRA, True)
otro = planta(mc.nombre_de_tabla('99.0', '99.0.1.1', 'vcl', 'd' * 12, gen), FALSA, True)
# DSGN-205 (1.30.0): lo que juzga la tabla de antes lo dice. check-binding de un TButton sin campo
# (la falsa no lo registra: componentsWithoutField) PRIMERO, dentro de la ventana; su control, con la
# nueva ya escrita, abajo. Un RegisterFmxClasses recien escrito salia en la VM como que nadie
# registraba la clase, sin decir de cuando era la tabla (28-nov-2026)
UNIT205 = os.path.join(BASE, 'Sonda205.pas')
open(UNIT205, 'w', encoding='utf-8', newline='').write(
    'unit Sonda205;\r\n\r\ninterface\r\n\r\nuses\r\n  Vcl.Forms, Vcl.StdCtrls;\r\n\r\ntype\r\n'
    '  TForm205 = class(TForm)\r\n  end;\r\n\r\nimplementation\r\n\r\n{$R *.dfm}\r\n\r\nend.\r\n')
open(os.path.join(BASE, 'Sonda205.dfm'), 'w', encoding='utf-8', newline='').write(
    'object Form205: TForm205\r\n  object Button1: TButton\r\n    Left = 8\r\n  end\r\nend\r\n')
# DSGN-206 (1.30.0): una propiedad que el FUENTE de la clase publica (la falsa: TButton.Marca) y el
# paquete INSTALADO no (el VCL de verdad, el que carga el lector): el lector la salta, y no es del form
# sino de un paquete mas viejo que su fuente. EDIT-127 decia "the app dies" y la app abria el form
# (informe de Fable, VM 28-nov-2026). Por preview, que siempre pregunta al lector; su control, abajo
DFM206 = os.path.join(BASE, 'Sonda206.dfm')
open(DFM206, 'w', encoding='utf-8', newline='').write(
    'object Form206: TForm206\r\n  object Button1: TButton\r\n    Marca = 1\r\n  end\r\nend\r\n')
OUT206 = os.path.join(BASE, 'png206')
os.makedirs(OUT206, exist_ok=True)
srv = mc.Stdio(EXE, env, nombre='dt2')
call = srv.call
r205 = call('delphi_designer', {'command': 'check-binding', 'path': os.path.join(BASE, 'Sonda205.dfm')})
# ...y una clase que esa tabla no tiene (la falsa solo trae TButton): DSGN-015 CON la nota de que es la de
# antes. Sin ella, un agente leyo "la tabla no ve unidades nuevas hasta reiniciar" a los 84 s de crear una
# (informe de campo, 3-dic-2026; 1.31)
r015 = call('delphi_designer', {'command': 'info', 'classname': 'TEdit', 'framework': 'vcl'})
# ...y los "does not publish" que juzga esa tabla, que la nota tambien nombra: prop y set (revisor del paisaje
# de la 1.31: solo la llevaba DSGN-015)
r016 = call('delphi_designer', {'command': 'prop', 'classname': 'TButton', 'prop': 'NoLaPublica', 'framework': 'vcl'})
r016s = call('delphi_designer', {'command': 'set', 'path': os.path.join(BASE, 'Sonda205.dfm'), 'component': 'Button1',
                                 'prop': 'NoLaPublica', 'value': '1'})
r206 = call('delphi_designer', {'command': 'preview', 'path': DFM206, 'out': OUT206 + os.sep})
r = call('delphi_designer', {'command': 'info', 'classname': 'TButton', 'framework': 'vcl', 'filter': 'Marca'})
check('DSGN-205 check-binding con la tabla de antes: tableNote dice de cuando es lo que juzgo',
      mc.es(J(r205).get('tableNote', ''), 'SN_DSGN_TABLA_ANTERIOR_FMT'), r205[:600])
check('DSGN-015 de una clase que la tabla de antes no tiene lleva la nota DSGN-205 (ROJO contra 1.30.1)',
      mc.abre(r015, 'SR_DESIGNER_CLASS_FMT') and mc.es(r015, 'SN_DSGN_TABLA_ANTERIOR_FMT'), r015[:600])
check('DSGN-016 de prop con la tabla de antes lleva la nota DSGN-205 (ROJO contra la 1.31.0 de antes del revisor)',
      mc.abre(r016, 'SR_DESIGNER_PROP_FMT') and mc.es(r016, 'SN_DSGN_TABLA_ANTERIOR_FMT'), r016[:600])
check('set de una que esa tabla no publica: su negativa lleva la nota DSGN-205 (ROJO contra la 1.31.0 de antes del '
      'revisor)', mc.abre(r016s, 'SR_DESIGNER_SET_INVALIDO_FMT') and mc.es(r016s, 'SN_DSGN_TABLA_ANTERIOR_FMT'),
      r016s[:600])
check('DSGN-206 preview: lo que el fuente publica y el paquete instalado no, en su nota y no en '
      '"fix them or remove them"',
      mc.es(J(r206).get('ignoredPackageNote', ''), 'SN_DSGN_LECTOR_PAQUETE_ATRASADO_FMT')
      and 'TButton' in J(r206).get('ignoredPackageNote', '') and 'ignoredNote' not in J(r206), r206[:900])
check('mientras se genera la nueva, contesta la tabla de antes (otra huella, misma build)',
      any(p.get('name') == 'Marca' for p in J(r).get('properties', [])), r[:300])
t0 = time.time()
while time.time() - t0 < 240 and len([n for n in tablas() if patron.match(n) and 'aaaa' not in n
                                      and 'bbbb' not in n and 'cccc' not in n]) < 2:
    time.sleep(2)
# la purga va detras de escribir las dos: se espera a que la haga, con tope, no un segundo fijo
# (intermitente); si no purga, el tope pasa y los checks de abajo caen (revisor de baterias de la 1.27)
t0 = time.time()
while time.time() - t0 < 30 and (vieja in tablas() or otro in tablas()):
    time.sleep(0.5)
hay = tablas()
check('purga: la de otra huella de hace dos horas se borra', vieja not in hay, str(hay)[:500])
check('purga: la de otra huella de ahora se queda', reciente in hay, str(hay)[:500])
check('purga: la de una generacion mas nueva (otro servidor) se queda', nueva in hay, str(hay)[:500])
check('purga: la de un Delphi que no esta se borra', otro not in hay, str(hay)[:500])
r205 = call('delphi_designer', {'command': 'check-binding', 'path': os.path.join(BASE, 'Sonda205.dfm')})
check('DSGN-205 (control) con la nueva escrita, check-binding contesta sin tableNote',
      not mc.fallo(r205) and J(r205).get('form') == 'Form205' and 'tableNote' not in J(r205), r205[:600])
r206 = call('delphi_designer', {'command': 'preview', 'path': DFM206, 'out': OUT206 + os.sep})
check('DSGN-206 (control) con la tabla de verdad, Marca es del form: DSGN-114 y sin la nota del paquete',
      'ignoredPackageNote' not in J(r206) and mc.es(J(r206).get('ignoredNote', ''), 'SN_DESIGNER_PREVIEW_IGNORADAS'),
      r206[:900])
r = call('delphi_designer', {'command': 'info', 'classname': 'TButton', 'framework': 'vcl', 'filter': 'Marca'})
# contesta, y sin Marca: el filtro vacio con su pista (DSGN-048); un info en
# error daba {} y "sin Marca" pasaba (revisor de baterias, 18-oct-2026)
check('con la nueva generada, contesta la nueva (la falsa ya no)',
      not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_INFO_FILTRO_VACIO_FMT')
      and not any(p.get('name') == 'Marca' for p in J(r).get('properties', [])), r[:300])

srv.cierra()

# 10) una tabla que esta pero no se puede leer (un disco, otro proceso que la
# tiene bloqueada): el disenador dice por que (DSGN-054) y no juzga, sin
# lanzar. La de ahora, con un bloqueo de lectura de Windows
import msvcrt
actual = [n for n in tablas() if patron.match(n) and '_vcl_' in n and
          not any(x in n for x in ('aaaa', 'bbbb', 'cccc'))]
check('hay una tabla VCL de ahora que bloquear', len(actual) == 1, str(tablas())[:400])
if actual:
    ruta = os.path.join(CACHE, actual[0])
    tam = os.path.getsize(ruta)
    fh = open(ruta, 'r+b')
    msvcrt.locking(fh.fileno(), msvcrt.LK_NBLCK, tam)
    try:
        srv = mc.Stdio(EXE, env, nombre='dt3')
        r = srv.call('delphi_designer', {'command': 'info', 'classname': 'TButton', 'framework': 'vcl'})
        check('una tabla que no se puede leer: DSGN-054 con el motivo', mc.es(r, 'SR_DESIGNER_TABLA_ERROR_FMT'), r[:300])
        r = srv.call('delphi_designer', {'command': 'lint', 'path': DFM})
        check('...y el lint no juzga: dice lo mismo, sin avisos', mc.es(r, 'SR_DESIGNER_TABLA_ERROR_FMT') and
              not mc.es(r, 'SN_DESIGNER_LINT_BAD_FMT'), r[:300])
        srv.cierra()
    finally:
        fh.seek(0)
        msvcrt.locking(fh.fileno(), msvcrt.LK_UNLCK, tam)
        fh.close()

# 11) una generacion que falla (aqui, un FICHERO donde va la carpeta de las
# tablas) se dice con su motivo (DSGN-053) y se recuerda un rato: la llamada
# siguiente contesta en el acto, sin otra generacion de segundos de CPU
APPDATA2 = os.path.join(BASE, 'appdata-falla')
os.makedirs(mc.cache_servidor('', APPDATA2), exist_ok=True)
open(mc.cache_servidor('designer', APPDATA2), 'w').write('estorba')
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'LOCALAPPDATA': APPDATA2}), nombre='dt4')
r = espera_info(srv.call, {'command': 'info', 'classname': 'TButton', 'framework': 'vcl'},
                lambda x: mc.es(x, 'SR_DESIGNER_TABLA_FALLO_FMT'))
check('una generacion que falla: DSGN-053 con su motivo', mc.es(r, 'SR_DESIGNER_TABLA_FALLO_FMT'), r[:400])
t0 = time.time()
r = srv.call('delphi_designer', {'command': 'info', 'classname': 'TLabel', 'framework': 'fmx'})
check('...recordada: la siguiente contesta DSGN-053 en el acto (%.1f s)' % (time.time() - t0),
      mc.es(r, 'SR_DESIGNER_TABLA_FALLO_FMT') and time.time() - t0 < 5, r[:400])
srv.cierra()

# 12) lo que espera un gesto del disenador va FUERA del cerrojo de escritura
# (Mcp.Tools.Designer; 7.1 de la 1.17.0 y A1 del revisor del 17f4edd, que lo
# midio por HTTP): sin tabla, set la espera hasta 30 s; insert pregunta al
# renderizador donde va el bloque. Mientras, una edicion de OTRO fichero no
# espera. Por HTTP, un servidor y dos llamadas a la vez: por stdio serian dos
# procesos, cada uno con su cerrojo (mc.a_la_vez)
TOKEN = 'designer-tablas'
OTRO = os.path.join(BASE, 'otro.txt')


def servidor_http(nombre, appdata):
    d = os.path.join(BASE, nombre)
    exe = mc.copia_exe(d, con_render=True)
    with open(os.path.join(d, 'settings.ini'), 'w') as f:
        f.write('[Workspace.Tablas]\nToken=%s\nRoots=%s\n' % (TOKEN, BASE))
    puerto = mc.puerto_libre()
    proc = mc.lanza_http(exe, puerto, mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1', 'LOCALAPPDATA': appdata}))
    cli = mc.Http(puerto, TOKEN, t=180)
    cli.session(nombre)
    return proc, cli


def no_espero(cli, etiqueta, gesto, args, nuevo):
    """El gesto y, medio segundo despues, un textedit de OTRO fichero, que
    vuelve MIENTRAS el gesto sigue y en menos de la mitad de lo que el gesto
    dura despues de el (como el K1 de test_lector_cerrojo_120). Un gesto de
    menos de un segundo no deja ver si el textedit le espero: no se mide (lo
    dice; la primera version de 12b, con un form pequeno, daba NOTA con el
    insert dentro del cerrojo y verde fuera, por azar). Devuelve la respuesta
    del gesto."""
    open(OTRO, 'w').write('uno\n')
    (rg, tg), (rt, tt), seguia = mc.a_la_vez(
        cli.call, ('delphi_designer', args, 300), ('delphi_textedit', {'path': OTRO, 'old': 'uno', 'new': nuevo}))
    # DSGN-185: juzgarla paso de lo que aguanta un cliente, y pide repetir la misma
    # llamada, que ya va preparada (una maquina lenta: 52 s)
    if mc.es(rg, 'SR_DESIGNER_JUEZ_TARDO_FMT'):
        rg = cli.call('delphi_designer', args)
    if tg < 1:
        print('NOTA %s no se mide: %s acabo en %.1f s, sin dar tiempo a esperarle' % (etiqueta, gesto, tg))
        return rg
    check('%s mientras %s espera (%.0f s), un textedit de OTRO fichero no espera con el (%.1f s)'
          % (etiqueta, gesto, tg, tt),
          seguia and tt < (tg - 0.5) / 2 and open(OTRO).read() == nuevo + '\n', (rt[:200], rg[:200]))
    return rg


# 12a) set con la tabla por generar (su cache, vacia): la espera va fuera
APPDATA3 = os.path.join(BASE, 'appdata-espera')
os.makedirs(APPDATA3, exist_ok=True)
proc, cli = servidor_http('dt-espera', APPDATA3)
try:
    no_espero(cli, '12a', 'set', {'command': 'set', 'path': DFM0, 'component': 'FormPrimera', 'prop': 'Caption',
                                  'value': 'tres'}, 'dos')
finally:
    proc.kill()
# 12b) insert pregunta al renderizador donde va el bloque (con la tabla ya
# hecha: la cache de 1-2), en un form que tarda en cargar: la Sample de 2,5 MB
# con paquetes de diseno de test_lector_cerrojo_120 (segundos)
proc, cli = servidor_http('dt-insert', APPDATA)
try:
    PESADA = os.path.join(mc.variable_de_rsvars(cli.call, 'BDSCOMMONDIR'), 'Samples', 'Object Pascal',
                          'LiveBindings', 'bindgridlink', 'vcl')
    if not os.path.isfile(os.path.join(PESADA, 'GridLinkFormUnit1.dfm')):
        print('NOTA 12b no se mide: no esta la Sample de RAD Studio (bindgridlink\\vcl)')
    else:
        for ext in ('.pas', '.dfm'):
            shutil.copy(os.path.join(PESADA, 'GridLinkFormUnit1' + ext), BASE)
        CONC = os.path.join(BASE, 'GridLinkFormUnit1.dfm')
        rg = no_espero(cli, '12b', 'insert', {'command': 'insert', 'path': CONC, 'classname': 'TButton'}, 'tres')
        check('12b ...y el insert se escribe', bool(J(rg).get('inserted')) and
              'object %s: TButton' % J(rg).get('inserted') in open(CONC, encoding='utf-8-sig', errors='replace').read(),
              rg[:300])
finally:
    proc.kill()
mc.borra(BASE)
mc.fin('designer-tablas battery')
