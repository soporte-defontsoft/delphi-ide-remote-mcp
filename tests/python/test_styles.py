"""E2E battery for v0.43.0-beta - delphi_styles (FMX styles by StyleName):
view / get / set / clone / lint / build over a copy of a REAL style pipeline
(a text .style with 200+ styles, a Tokens.ini, an .rc), plus the refusals
and the new `pattern` of delphi_search.

Needs DelphiStyleConvert.exe next to the server exe (built from
src/StyleConvert/DelphiStyleConvert.dproj) for build and for the platform default names.

Usage:  python tests/python/test_styles.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('styles-battery')
# su propia copia del servidor, y A SU LADO el conversor de estilos, que es
# donde lo busca (sin el, build contesta "falta DelphiStyleConvert.exe")
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_conversor=True)

STY = os.path.join(BASE, 'Styles')
PRJ = os.path.join(BASE, 'codigofuente')
os.makedirs(STY); os.makedirs(PRJ)

# --- a small but realistic style file (the shapes seen in a real export) ---
STYLE = """object TStyleContainer
  object TStyleDescription
    StyleName = 'Description'
    Title = 'Battery'
    Version = '1.0'
  end
  object TLayout
    StyleName = 'formheader'
    Size.Width = 200.000000000000000000
    Size.Height = 44.000000000000000000
    Visible = False
    object TRectangle
      StyleName = 'background'
      Align = Contents
      Fill.Color = xFFF6ECDB
      Stroke.Kind = None
      object TRectangle
        Align = Bottom
        Fill.Color = xFFD0BA8E
        Size.Height = 1.000000000000000000
      end
    end
    object TText
      StyleName = 'text'
      Align = Client
      TextSettings.Font.Size = 14.000000000000000000
      Text = 'cabecera'
    end
  end
  object TLayout
    StyleName = 'cardstyle'
    Size.Width = 100.000000000000000000
    object TRectangle
      StyleName = 'background'
      Fill.Gradient.Points = <
        item
          Color = xFFFFFFFF
          Offset = 0.000000000000000000
        end
        item
          Color = xFFEEEEEE
          Offset = 1.000000000000000000
        end>
      Fill.Color = xFFFFFFFF
    end
    object TPath
      StyleName = 'icon'
      Data.Path = {
        0100000000000000000000000000000000000000}
      Fill.Color = xFF000000
    end
  end
  object TLayout
    StyleName = 'duplicado'
    Visible = False
  end
  object TLayout
    StyleName = 'duplicado'
    Visible = True
  end
end
"""
open(os.path.join(STY, 'Battery.style'), 'w', encoding='utf-8', newline='\n').write(STYLE)
open(os.path.join(STY, 'Battery.Tokens.ini'), 'w', encoding='utf-8').write(
    "[clasico]\nbg=xFF000000\naccent=xFF111111\n\n[oscuro]\nbg=xFF222222\n")
open(os.path.join(STY, 'Battery.Estilos.rc'), 'w', encoding='utf-8').write(
    'BATTERY RCDATA "Battery.bin.style"\nOTRO RCDATA "NoExiste.bin.style"\n')
open(os.path.join(PRJ, 'UMain.fmx'), 'w', encoding='utf-8').write(
    "object FormMain: TFormMain\n  object Panel1: TPanel\n    StyleLookup = 'cardstyle'\n  end\n"
    "  object Button1: TButton\n    StyleLookup = 'buttonstyle'\n  end\n"
    "  object Label1: TLabel\n    StyleLookup = 'labelinventado'\n  end\n"
    # un lookup con un #N (2.2 de la 1.18.0: la regex leia 'card' y lo daba
    # por estilo que falta): es cardstyle, que existe
    "  object Panel2: TPanel\n    StyleLookup = 'card'#115'tyle'\n  end\n"
    # 1.20.1: un contenedor con el StyleName de un estilo (la confusion con
    # StyleLookup, medida con Hermes) y otro con un StyleName que no es de
    # ningun estilo (el control: ese no se nombra)
    "  object Layout1: TLayout\n    StyleName = 'cardstyle'\n  end\n"
    "  object Layout2: TLayout\n    StyleName = 'minombre'\n  end\nend\n")
open(os.path.join(PRJ, 'UMain.pas'), 'w', encoding='utf-8').write(
    "unit UMain;\ninterface\nimplementation\n// NOTA: no usar Lbl.StyleLookup := 'comentado1' aqui\n{ ni StyleLookup := 'comentado2' }\n(* StyleLookup := 'comentado3' *)\nprocedure X;\nbegin\n  Btn.StyleLookup := 'formheader';\n  Lbl.StyleLookup := 'otroinventado'; // StyleLookup := 'comentado4'\n  Pnl.StyleLookup := 'form' + 'header';\nend;\nend.\n")
# a binary style (signature only) to test the refusal
open(os.path.join(STY, 'Battery.bin.style'), 'wb').write(b'FMX_STYLE\x00\x01\x02' + b'\x00' * 40)


def spawn(extra_env=None):
    env = {'DELPHI_MCP_ROOTS': BASE}
    env.update(extra_env or {})
    return mc.Stdio(EXE, mc.entorno(env), nombre='styles-battery')


srv = spawn()
call = srv.call


def tras_etiqueta(t):
    """El mensaje sin la etiqueta que lo abre: set dice CAMBIADA/ANADIDA
    justo detras de ella (el verbo es SF_STYLE_*, sin etiqueta propia)."""
    t = (t or '').lstrip()
    m = mc.ETIQUETA.match(t)
    return t[m.end():].lstrip() if m else t


def rd(p):
    return open(p, 'rb').read().decode('utf-8-sig')


S = os.path.join(STY, 'Battery.style')
print('== styles battery ==')

# ---- view ----
out = call('delphi_styles', {"path": S})
d = json.loads(out)
names = [x['style'] for x in d['styles']]
check('view: 5 estilos de primer nivel', d['count'] == 5 and names[1:3] == ['formheader', 'cardstyle'], names)
check('view: partes contadas (formheader=2)', [x for x in d['styles'] if x['style'] == 'formheader'][0]['parts'] == 2, d['styles'])
check('view: lineas del estilo', [x for x in d['styles'] if x['style'] == 'formheader'][0]['lines'] == '7-29', d['styles'])
check('view: los nombres de las partes (A29 de la 1.36)',
      [x for x in d['styles'] if x['style'] == 'formheader'][0].get('partNames') == ['background', 'text'], d['styles'])
check('view: colecciones <item> y binarios {...} no rompen el parseo', [x for x in d['styles'] if x['style'] == 'cardstyle'][0]['parts'] == 2, d['styles'])
out = call('delphi_styles', {"path": S, "command": "view", "filter": "card"})
check('view: filter', json.loads(out)['count'] == 1, out[:200])

# ---- get ----
out = call('delphi_styles', {"path": S, "command": "get", "style": "formheader"})
check('get: bloque entero', out.startswith('formheader (TLayout) lines 7-29') and "Text = 'cabecera'" in out, out[:200])
# (revision de la 1.13.0) como delphi_read: cada linea con su numero, tal cual
# (el gemelo del get de delphi_designer, el mismo BlockText)
check('get: las lineas numeradas como delphi_read',
      re.search(r"(?m)^\s*\d+\|\s*Text = 'cabecera'", out) is not None, out[:400])
out = call('delphi_styles', {"path": S, "command": "get", "style": "formheader", "child": "background"})
check('get: parte por child', 'background (TRectangle)' in out and 'Fill.Color = xFFF6ECDB' in out and 'cabecera' not in out, out[:300])
out = call('delphi_styles', {"path": S, "command": "get", "style": "noexiste"})
check('get: estilo inexistente rechazado con pista', mc.rechazado(out) and 'command=view' in out, out)

# ---- set ----
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "background", "prop": "Fill.Color", "value": "xFF112233"})
check('set: CAMBIADA', mc.abre(out, 'SN_STYLES_PROP_SET_FMT') and tras_etiqueta(out).startswith(mc.catalogo()['SF_STYLE_CAMBIADA']), out[:200])
txt = rd(S)
check('set: valor en disco con la indentacion original', '      Fill.Color = xFF112233' in txt and 'xFFF6ECDB' not in txt, txt)
# lo que FMX ignoraria al cargar el estilo se niega, con SU mensaje: pasaba el
# parser del IDE y salia del .bin.style sin ello, con ok:true (Hermes,
# completo de la 1.20.1). El juez es su lector (el conversor, check)
_antes_fmx = rd(S)
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Fill.Color", "value": "xFF00AA55"})
check('set: Fill.Color en un TLayout (no lo publica): STYLE-050 con el mensaje de FMX, sin escribir',
      mc.rechazado(out) and mc.abre(out, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') and 'TLayout.Fill.Color' in out
      and rd(S) == _antes_fmx, out[:300])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "background",
                             "prop": "Fill.Color", "value": "red"})
check('set: un valor que FMX no lee (Fill.Color = red): STYLE-050, sin escribir',
      mc.rechazado(out) and mc.abre(out, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') and 'Invalid property value' in out
      and rd(S) == _antes_fmx, out[:300])
# ...y uno con el que FMX ni siquiera puede CARGAR el estilo: su lector lanza (no lo
# ignora). TextSettings.FontColor = $FFFF0000 pasaba set y lint, y solo build lo negaba
# con un EReadError (Hermes, test completo de la 1.21.0): STYLE-053, sin escribir
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                             "prop": "TextSettings.FontColor", "value": "$FFFF0000"})
check('set: un valor con el que FMX no puede cargar el estilo ($FFFF0000 en un color): STYLE-053, sin escribir',
      mc.rechazado(out) and mc.abre(out, 'SR_STYLES_FMX_NO_CARGARIA_FMT') and 'EReadError' in out
      and rd(S) == _antes_fmx, out[:300])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                             "prop": "TextSettings.FontColor", "value": "xFFFF0000"})
# ...y se guarda como lo escribe el escritor de FMX, el del IDE: un color con nombre, por su nombre
# (V141 de la 1.23.1; designer set hace lo mismo, DSGN-166)
check('set: ...el mismo color como lo escribe el fichero (xFFFF0000) entra, guardado como el escritor de FMX (claRed)',
      not mc.fallo(out) and 'TextSettings.FontColor = claRed' in rd(S) and
      mc.es(out, 'SN_STYLES_GUARDADA_COMO_FMT'), out[:300])
call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                       "prop": "TextSettings.FontColor", "delete": True})
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Opacity", "value": "0.500000000000000000"})
check('set: ANADIDA tras StyleName', mc.abre(out, 'SN_STYLES_PROP_SET_FMT') and tras_etiqueta(out).startswith(mc.catalogo()['SF_STYLE_ANADIDA']), out[:200])
txt = rd(S)
i = txt.index("StyleName = 'formheader'"); j = txt.index('Opacity = 0.5')
check('set: la nueva propiedad va justo tras el StyleName', 0 < j - i < 40, txt[i:j + 40])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "background/text", "prop": "X", "value": "1"})
check('set: child inexistente rechazado', mc.rechazado(out) and 'has no part' in out, out)
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Opacity", "delete": True})
check('set delete: QUITADA', mc.abre(out, 'SN_STYLES_PROP_DELETED_FMT') and 'Opacity' not in rd(S), out[:200])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Fill Color", "value": "x"})
check('set: prop con espacios rechazada', mc.rechazado(out) and mc.es(out, 'SR_STYLES_PROP_CHARS_FMT'), out)
# E10 (2.2 de la 1.18.0): una lista o un bloque binario SIN cerrar dejaba el
# .style sin abrir; cerrados, entran
_antes_e10 = rd(S)
_malos = [call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Tags", "value": v})
          for v in ("('a', 'b'", "{ 0102", "'abc")]
# (y una cadena sin cerrar: 7.1 de la 1.18.0, sin prueba desde la segunda
# revision de la 1.17.0, que paso a LA gramatica de la cadena)
check('set: una lista, un bloque o una cadena sin cerrar se rechaza por la gramatica, sin escribir',
      all(mc.rechazado(o) and mc.es(o, 'SR_STYLES_VALUE_GRAMMAR_FMT') for o in _malos) and rd(S) == _antes_e10,
      [o[:120] for o in _malos])
# ...y cerrada entra - como la escribe un form: SIN comas. La de comas la daba
# por buena la gramatica propia ("una lista cerrada") y esta bateria con ella;
# el parser del IDE la niega ("Invalid property value"), y desde 9.B de la
# 1.18.0 manda el (DSGN-124, sin escribir)
_antes_coma = rd(S)
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Tags", "value": "('a', 'b')"})
# (desde F11 del cierre de la 1.34 la niega en la puerta EL parser, STYLE-019, y el
# texto ensena la lista como la escribe un form: antes decia que un .style no
# llevaba listas)
check('...una lista con comas la niega el parser del IDE (STYLE-019, con la lista sin comas) y no se escribe',
      mc.abre(out, 'SR_STYLES_VALUE_GRAMMAR_FMT') and "without commas" in out and rd(S) == _antes_coma, out[:200])
# ...y cerrada como la escribe un form pasa la gramatica y el parser del IDE;
# entraba, y un TLayout no publica Tags: FMX la ignoraria (desde la 1.20.1,
# STYLE-050 sin escribir)
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Tags", "value": "('a' 'b')"})
check('...y cerrada como la escribe un form pasa el parser, y FMX la ignoraria (TLayout no publica Tags): STYLE-050',
      mc.abre(out, 'SR_STYLES_FMX_LO_IGNORARIA_FMT') and 'Tags' in out and "Tags = ('a' 'b')" not in rd(S), out[:300])
# 1e3 es un numero de form (LA gramatica del numero, EsNumeroDeForm): no lo era
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Opacity", "value": "5e-1"})
check('set: un numero con exponente (5e-1) entra, guardado como el escritor de FMX (0.5, STYLE-058)',
      not mc.fallo(out) and 'Opacity = 0.500000000000000000' in rd(S) and
      mc.es(out, 'SN_STYLES_GUARDADA_COMO_FMT'), out[:300])
# ...y uno que la clase acota a su valor por defecto (Opacity = 1e3 queda en 1): el escritor no lo
# guarda (V141)
call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Opacity", "delete": True})
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Opacity", "value": "1e3"})
check('set: 1e3 en Opacity queda en su valor por defecto: STYLE-059, nada escrito',
      not mc.fallo(out) and mc.es(out, 'SN_STYLES_NO_GUARDADA_FMT') and 'Opacity' not in rd(S), out[:300])
call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Opacity", "delete": True})
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "prop": "Visible"})
check('set: sin value pide value (y menciona delete)', mc.es(out, 'SR_STYLES_NEED_VALUE') and 'delete=true' in out, out)
check('set: copia previa en __delphi-patch', os.path.isdir(os.path.join(STY, mc.PAPELERA)))
# una cadena se escribe como el IDE, igual que en delphi_designer set: los
# acentos como #N y una larga en trozos de 64 en las lineas de debajo; iba en
# crudo, y una de 4.095 caracteres en una linea que el IDE no lee (P6 de la
# segunda revision de la 1.17.0)
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                             "prop": "Text", "value": "'Acción'"})
check('set de una cadena con acento: como el IDE (#243)',
      mc.abre(out, 'SN_STYLES_PROP_SET_FMT') and "Text = 'Acci'#243'n'" in rd(S), out[:200])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                             "prop": "Text", "value": "'" + 'x' * 200 + "'"})
check('set de una cadena de 200 caracteres: en trozos de 64, como el IDE',
      mc.abre(out, 'SN_STYLES_PROP_SET_FMT') and ("'" + 'x' * 64 + "' +") in rd(S) and
      ("'" + 'x' * 200 + "'") not in rd(S), out[:200])
# y de vuelta a una linea: la cadena en trozos se reemplaza entera (lo de
# abajo mide las lineas de formheader)
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                             "prop": "Text", "value": "'cabecera'"})
check('...y de vuelta a una cadena corta: una linea, sin trozos sueltos',
      "Text = 'cabecera'" in rd(S) and "'xxxx" not in rd(S), out[:200])

# ---- clone ----
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": "cardstyle_alt"})
check('clone: CLONADO', mc.abre(out, 'SN_STYLES_CLONED_FMT'), out[:200])
d = json.loads(call('delphi_styles', {"path": S}))
names = [x['style'] for x in d['styles']]
check('clone: el nuevo va justo detras del origen', names.index('cardstyle_alt') == names.index('cardstyle') + 1, names)
check('clone: partes copiadas', [x for x in d['styles'] if x['style'] == 'cardstyle_alt'][0]['parts'] == 2, d['styles'])
check('clone: el origen intacto', rd(S).count("StyleName = 'cardstyle'") == 1 and rd(S).count("StyleName = 'cardstyle_alt'") == 1, '')
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": "cardstyle_alt"})
check('clone: nombre ocupado rechazado', mc.rechazado(out) and mc.es(out, 'SR_STYLES_NAME_TAKEN_FMT'), out)
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": "mal nombre"})
check('clone: nombre invalido rechazado', mc.rechazado(out) and mc.es(out, 'SR_STYLES_NAME_CHARS_FMT'), out)
# el StyleName como lo escribe el IDE (un acento es #243), por el compositor
# de la casa, al clonar y al renombrar; y el renombrado juzga el nombre como
# clone. Se escribia entre comillas a mano y el renombrado quitaba comillas
# a mano (revision de la 1.17.0)
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": "tarjetaBotón"})
check('clone con acento: el StyleName como el IDE (#243)', mc.abre(out, 'SN_STYLES_CLONED_FMT') and
      "StyleName = 'tarjetaBot'#243'n'" in rd(S) and 'tarjetaBotón' not in rd(S), out[:200])
out = call('delphi_styles', {"path": S, "command": "set", "style": "tarjetaBotón", "prop": "StyleName",
                             "value": "'tarjeta'#243'2'"})
d = json.loads(call('delphi_styles', {"path": S}))
check('set StyleName con el literal del IDE: se lee como texto y se escribe igual',
      mc.abre(out, 'SN_STYLES_RENAMED_FMT') and "StyleName = 'tarjeta'#243'2'" in rd(S) and
      'tarjetaó2' in [x['style'] for x in d['styles']], out[:200])
out = call('delphi_styles', {"path": S, "command": "set", "style": "tarjetaó2", "prop": "StyleName",
                             "value": "'mal nombre'"})
check('set StyleName juzga el nombre como clone', mc.rechazado(out) and mc.es(out, 'SR_STYLES_NAME_CHARS_FMT'), out)
# sin comillas y con guion: lo juzga el juez del NOMBRE, no la gramatica de un
# valor de form, que lo negaba (revision de la 1.17.0)
out = call('delphi_styles', {"path": S, "command": "set", "style": "tarjetaó2", "prop": "StyleName",
                             "value": "tarjeta-3"})
check('set StyleName sin comillas con guion: renombra', mc.abre(out, 'SN_STYLES_RENAMED_FMT') and
      "StyleName = 'tarjeta-3'" in rd(S), out[:300])
# el StyleName de una PARTE (child=): renombra la parte, no el style, y lo dice; lo que choca es otra parte de
# ESE style (informe de campo de fable, 19-dic-2026: decia "RENAMED the style" y miraba los styles)
fondos = rd(S).count("StyleName = 'background'")
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "background",
                             "prop": "StyleName", "value": "'fondo'"})
check('set StyleName de una parte: renombra la parte, el style sigue y lo dice (ROJO: "RENAMED the style")',
      mc.abre(out, 'SN_STYLES_PART_RENAMED_FMT') and rd(S).count("StyleName = 'formheader'") == 1 and
      "StyleName = 'fondo'" in rd(S) and rd(S).count("StyleName = 'background'") == fondos - 1, out[:300])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                             "prop": "StyleName", "value": "'fondo'"})
check('set StyleName de una parte con el de otra parte del mismo style: rechazado (ROJO: lo escribia)',
      mc.rechazado(out) and mc.es(out, 'SR_STYLES_PART_RENAME_DUP_FMT') and
      rd(S).count("StyleName = 'fondo'") == 1, out[:300])
# ...pero en OTRO sitio del style entra, con la nota (STYLE-089): FMX indexa por nombre y se queda la ultima, y
# quien recorre las partes las ve todas (informe de campo de fable, 20-dic-2026: su paleta pone un TStyleTag 'roles'
# por parte y la 1.35 y la 1.36 lo negaban)
out = call('delphi_styles', {"path": S, "command": "insert", "style": "formheader", "child": "fondo",
                             "classname": "TText", "name": "glyph"})
check('(preparacion) una parte glyph DENTRO de fondo', not mc.fallo(out) and "StyleName = 'glyph'" in rd(S), out[:300])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "text",
                             "prop": "StyleName", "value": "'glyph'"})
check('set StyleName de una parte con el de una ANIDADA en otro sitio: renombra y lo dice (ROJO 1.36.2: STYLE-084)',
      mc.abre(out, 'SN_STYLES_PART_RENAMED_FMT') and mc.es(out, 'SN_STYLES_PARTE_HOMONIMA_FMT') and
      rd(S).count("StyleName = 'glyph'") == 2, out[:700])
out = call('delphi_styles', {"path": S, "command": "set", "style": "formheader", "child": "glyph",
                             "prop": "StyleName", "value": "'text'"})
check('...y de vuelta a un nombre unico: sin nota', mc.abre(out, 'SN_STYLES_PART_RENAMED_FMT') and
      not mc.es(out, 'SN_STYLES_PARTE_HOMONIMA_FMT') and rd(S).count("StyleName = 'glyph'") == 1, out[:500])
out = call('delphi_styles', {"path": S, "command": "insert", "style": "formheader", "classname": "TText",
                             "name": "glyph"})
check('insert de primer nivel con el nombre de una anidada: entra y lo dice (ROJO contra la 1.36.2: STYLE-076)',
      not mc.fallo(out) and mc.es(out, 'SN_STYLES_PARTE_HOMONIMA_FMT') and rd(S).count("StyleName = 'glyph'") == 2,
      out[:700])
out = call('delphi_styles', {"path": S, "command": "insert", "style": "formheader", "child": "fondo",
                             "classname": "TText", "name": "glyph"})
check('insert AL LADO de una con ese nombre: rechazado, child= no las distinguiria',
      mc.fallo(out) and mc.es(out, 'SR_STYLES_PARTE_YA_ESTA_FMT') and rd(S).count("StyleName = 'glyph'") == 2,
      out[:400])
# el caso de fable: un TStyleTag 'roles' en cada parte
roles = [call('delphi_styles', {"path": S, "command": "insert", "style": "formheader", "child": c,
                                "classname": "TStyleTag", "name": "roles", "props": "TagString='Fill.Color=%s'" % c})
         for c in ('fondo', 'text')]
check('un TStyleTag roles en dos partes: entran los dos, el segundo con la nota (ROJO contra la 1.36.2)',
      not any(mc.fallo(r) for r in roles) and not mc.es(roles[0], 'SN_STYLES_PARTE_HOMONIMA_FMT') and
      mc.es(roles[1], 'SN_STYLES_PARTE_HOMONIMA_FMT') and rd(S).count("StyleName = 'roles'") == 2, roles)
_antes = rd(S)
_solo = [call('delphi_styles', dict({"path": S, "style": "formheader", "child": "/"}, **k)) for k in
         ({"command": "delete"}, {"command": "set", "prop": "StyleName", "value": "'otro'"})]
check('child="/" no nombra ninguna parte: ni borra ni renombra el estilo (ROJO contra la 1.36.2)',
      all(mc.rechazado(r) or mc.fallo(r) for r in _solo) and rd(S) == _antes, _solo)
for c in ('fondo/roles', 'text/roles', 'glyph'):
    call('delphi_styles', {"path": S, "command": "delete", "style": "formheader", "child": c})
# (la parte de la preparacion se va: lo de abajo cuenta las lineas de formheader)
out = call('delphi_styles', {"path": S, "command": "delete", "style": "formheader", "child": "fondo/glyph"})
check('(preparacion) la parte glyph se borra y formheader vuelve a sus lineas', not mc.fallo(out) and
      "StyleName = 'glyph'" not in rd(S), out[:300])
# clone lee el nombre como set (NombreDeValor): el literal del IDE es su
# texto; lo tomaba tal cual y lo negaba por sus comillas (P5 de la segunda
# revision de la 1.17.0)
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": "'tarjeta'#243'4'"})
d = json.loads(call('delphi_styles', {"path": S}))
check('clone con el literal del IDE: el nombre es su texto, como en set',
      mc.abre(out, 'SN_STYLES_CLONED_FMT') and "StyleName = 'tarjeta'#243'4'" in rd(S) and
      'tarjetaó4' in [x['style'] for x in d['styles']], out[:200])
# la clave de un nombre de estilo es la de FMX (TStyleIndexer: ToLowerInvariant):
# en mayusculas, con la O acentuada tambien, es el MISMO estilo. SameText solo
# pliega ASCII y clone lo aceptaba como nuevo (P7 de la segunda revision de
# la 1.17.0)
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": "TARJETAÓ4"})
check('clone con el nombre en mayusculas de uno que existe (con su acento): ocupado, como lo ve FMX',
      mc.rechazado(out) and mc.es(out, 'SR_STYLES_NAME_TAKEN_FMT'), out[:200])
# un nombre de mas de 64 caracteres va en trozos, como el IDE: el arbol lo lee
# entero (ValorEnteroDe), y clonar DESDE el era un AV (revision de la 1.17.0)
LARGO = 'tarjeta' + 'x' * 63
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": LARGO})
d = json.loads(call('delphi_styles', {"path": S}))
check('clone con un nombre de 70 caracteres: en trozos como el IDE, y la lista lo lee entero',
      mc.abre(out, 'SN_STYLES_CLONED_FMT') and LARGO in [x['style'] for x in d['styles']] and
      ("'" + LARGO[:64] + "' +") in rd(S) and ("'" + LARGO + "'") not in rd(S), out[:300])
out = call('delphi_styles', {"path": S, "command": "clone", "style": "cardstyle", "name": LARGO})
check('...otra vez: nombre ocupado (el nombre en trozos se encuentra)', mc.rechazado(out) and
      mc.es(out, 'SR_STYLES_NAME_TAKEN_FMT'), out[:300])
out = call('delphi_styles', {"path": S, "command": "clone", "style": LARGO, "name": "tarjeta_corta"})
check('...y clonar DESDE el largo: el clon con su nombre corto', mc.abre(out, 'SN_STYLES_CLONED_FMT') and
      "StyleName = 'tarjeta_corta'" in rd(S), out[:300])

# ---- lint ----
out = call('delphi_styles', {"path": STY, "command": "lint", "project": PRJ})
d = json.loads(out)
check('lint: parsea', d.get('styleFiles') == 1 and d['styleNames'] >= 5, out[:300])
check('lint: StyleName duplicado detectado', len(d['duplicatedStyleNames']) == 1 and d['duplicatedStyleNames'][0]['style'] == 'duplicado', d['duplicatedStyleNames'])
missing = sorted(x['lookup'] for x in mc.aciertos(d, 'lookupsWithoutStyle'))
check('lint: lookups sin estilo (fmx y pas), no los del proyecto', missing == ['labelinventado', 'otroinventado'], missing)
check('lint: los StyleLookup en COMENTARIOS del .pas no cuentan (//, llaves, paren-star, fin de linea)', not any(m.startswith('comentado') for m in missing), missing)
check('lint: buttonstyle es estandar (estilo por defecto de la plataforma)', d['lookupsStandard'] == 1, d)
check('lint: token ausente en un tema', len(d['tokensMissing']) == 1 and d['tokensMissing'][0]['theme'] == 'oscuro' and d['tokensMissing'][0]['token'] == 'accent', d['tokensMissing'])
check('lint: .rc con fichero ausente', len(d['rcMissingFiles']) == 1 and d['rcMissingFiles'][0]['missing'] == 'NoExiste.bin.style', d['rcMissingFiles'])
check('lint: clean=false (era ok, el nombre de "la llamada fue bien")', d['clean'] is False, d.get('clean'))
nombrados = sorted(x['styleName'] for x in mc.aciertos(d, 'componentsNamedLikeAStyle'))
check('lint: un componente con el StyleName de un estilo, aparte y con su nota (STYLE-049); '
      'uno con un StyleName que no es de ningun estilo, no (1.20.1)',
      nombrados == ['cardstyle'] and mc.es(d.get('componentsNamedLikeAStyleNote', ''), 'SN_STYLES_STYLENAME_DE_UN_ESTILO'),
      (nombrados, out[:400]))
check('lint: rutas enmascaradas', 'srv' in d['stylesDir'] and ':' in d['stylesDir'], d['stylesDir'])
check('lint: el estilo de la bateria no tiene nada que FMX ignore', d.get('ignoredByFmx') == [], d.get('ignoredByFmx'))

# ---- build ----
os.remove(os.path.join(STY, 'Battery.bin.style'))
open(os.path.join(STY, 'Battery.Estilos.rc'), 'w', encoding='utf-8').write('BATTERY RCDATA "Battery.bin.style"\n')
out = call('delphi_styles', {"path": STY, "command": "build"})
d = json.loads(out)
check('build: conversion OK', d['converted'][0]['ok'] is True and d['converted'][0]['bytes'] > 100, out[:300])
check('build: .bin.style creado con firma FMX', open(os.path.join(STY, 'Battery.bin.style'), 'rb').read(9) == b'FMX_STYLE', '')
check('build: .rc -> .res', d.get('rcOk') is True and os.path.exists(os.path.join(STY, 'Battery.Estilos.res')), out[:300])
check('build: ok', d['ok'] is True, d)
check('build: y nada que FMX ignore', 'ignored' not in d['converted'][0] and 'ignoredNote' not in d, out[:300])
# un .rc que brcc32 no compila es un FALLO (salia exito con rcError y la nota
# de recompilar el proyecto; tercera revision)
_RC = os.path.join(STY, 'Battery.Estilos.rc')
open(_RC, 'w', encoding='utf-8').write('BATTERY RCDATA "Battery.bin.style"\nOTRO RCDATA "falta.bin"\n')
out = call('delphi_styles', {"path": STY, "command": "build"})
d = mc.como_json(out)
check('build: un .rc que no compila es un fallo con su motivo (y sin "recompila")',
      mc.abre(d.get('error', ''), 'SR_STYLES_BUILD_RC_FMT') and 'note' not in d, out[:300])
open(_RC, 'w', encoding='utf-8').write('BATTERY RCDATA "Battery.bin.style"\n')
# the binary must not be editable
out = call('delphi_styles', {"path": os.path.join(STY, 'Battery.bin.style'), "command": "view"})
check('binario rechazado para editar/ver', mc.rechazado(out) and mc.es(out, 'SR_STYLES_BINARY_FMT'), out)
# lint again: clean except the duplicate
out = call('delphi_styles', {"path": STY, "command": "lint", "project": PRJ})
d = json.loads(out)
check('lint tras build: rc limpio', d['rcMissingFiles'] == [], d['rcMissingFiles'])

# ---- lo que FMX ignora: lint y build lo nombran (1.20.1, Hermes) ----
# un .style escrito a mano con las tres cosas que su lector se traga: una
# propiedad que la clase no publica, un valor que no lee, una clase que no
# conoce (con lo de dentro). El binario sale fiel a FMX: sin ellas
MALO = """object TStyleContainer
  object TLayout
    StyleName = 'capa'
    Fill.Color = xFF00AA55
  end
  object TRectangle
    StyleName = 'rect'
    Fill.Color = red
  end
  object TBorder
    StyleName = 'borde'
    object TText
      Text = 'dentro'
    end
  end
end
"""
STY2 = os.path.join(BASE, 'Styles2')
os.makedirs(STY2)
open(os.path.join(STY2, 'Malo.style'), 'w', encoding='utf-8', newline='\n').write(MALO)
# A13 de cierre-final-1-29-1 (Hermes, 10-nov-2026: 6 .style en origen\ y styleFiles 1, sin decir nada): los de
# las subcarpetas no entran, y se dice cuantos (STYLE-070)
os.makedirs(os.path.join(STY2, 'origen'))
for _n in ('Uno.style', 'Dos.style'):
    open(os.path.join(STY2, 'origen', _n), 'w', encoding='utf-8', newline='\n').write(MALO)
out = call('delphi_styles', {"path": STY2, "command": "lint", "project": PRJ})
d = json.loads(out)
check('lint: los .style de las subcarpetas no entran y se dice cuantos (STYLE-070; ROJO: callaba)',
      d.get('styleFiles') == 1 and mc.abre(d.get('subfolderNote', ''), 'SN_STYLES_SUBCARPETAS_FMT')
      and mc.trozo_de_formato('SN_STYLES_SUBCARPETAS_FMT', 0, 2) in d.get('subfolderNote', ''),
      {k: d.get(k) for k in ('styleFiles', 'subfolderNote')})
_ign = [i for x in d.get('ignoredByFmx', []) for i in x['ignored']]
check('lint: lo que FMX ignora, por fichero y con su mensaje (propiedad, valor, clase)',
      len(_ign) == 3 and any('TLayout.Fill.Color' in i for i in _ign) and
      any('Invalid property value' in i for i in _ign) and any('TBorder' in i for i in _ign), _ign)
check('lint: ...deja de estar clean, con su nota (STYLE-051)',
      d['clean'] is False and mc.es(d.get('ignoredByFmxNote', ''), 'SN_STYLES_FMX_IGNORA_FMT'), out[:300])
out = call('delphi_styles', {"path": STY2, "command": "build"})
d = json.loads(out)
check('build: convierte (el binario es fiel a FMX) y nombra lo que no lleva, con su nota',
      d['ok'] is True and len(d['converted'][0].get('ignored', [])) == 3 and
      mc.es(d.get('ignoredNote', ''), 'SN_STYLES_FMX_IGNORA_FMT'), out[:400])
# un estilo que FMX NO PUEDE CARGAR (su lector lanza): lint decia clean y solo build
# lo negaba (Hermes, test completo de la 1.21.0)
STY3 = os.path.join(BASE, 'Styles3')
os.makedirs(STY3)
open(os.path.join(STY3, 'NoCarga.style'), 'w', encoding='utf-8', newline='\n').write(
    "object TStyleContainer\n  object TLayout\n    StyleName = 'tarjeta'\n    object TText\n"
    "      StyleName = 'text'\n      TextSettings.FontColor = $FFFF0000\n      Text = 'x'\n    end\n  end\nend\n")
out = call('delphi_styles', {"path": STY3, "command": "lint", "project": PRJ})
d = json.loads(out)
_nc = d.get('fmxCannotLoad', [])
check('lint: un estilo que FMX no puede cargar sale en fmxCannotLoad, con el error de su lector',
      len(_nc) == 1 and _nc[0].get('file') == 'NoCarga.style' and 'EReadError' in _nc[0].get('error', ''), out[:400])
check('lint: ...deja de estar clean, con su nota (STYLE-054)',
      d['clean'] is False and mc.es(d.get('fmxCannotLoadNote', ''), 'SN_STYLES_FMX_NO_CARGA'), out[:400])
out = call('delphi_styles', {"path": STY3, "command": "build"})
check('build: ...y no lo convierte (STYLE-039 con el error de FMX)',
      mc.rechazado(out) and 'EReadError' in out, out[:300])
# ...y un texto que ni es un .style (EParserError en su linea 1): el conversor sacaba de el un contenedor
# VACIO (31 bytes) y build decia ok:true, donde lint y STYLE-055 prometen que lo niega (Haiku sobre la r9 de
# la 1.38). El juez va ANTES del conversor (STYLE-091) y no queda ningun .bin.style
STY4 = os.path.join(BASE, 'Styles4')
os.makedirs(STY4)
open(os.path.join(STY4, 'Malo.style'), 'w', encoding='utf-8', newline='\r\n').write('style book malo\nend\n')
out = call('delphi_styles', {"path": STY4, "command": "build"})
d = json.loads(out) if out.lstrip().startswith('{') else {}
_e = ((d.get('converted') or [{}])[0]).get('error', '')
check('build: un texto que no es un .style no se convierte en uno vacio (STYLE-091, nada escrito)',
      d.get('ok') is False and _e.startswith('[STYLE-091 DENIED]') and 'EParserError' in _e
      and not os.path.exists(os.path.join(STY4, 'Malo.bin.style')), out[:400])

# ---- refusals ----
out = call('delphi_styles', {"path": STY, "command": "get", "style": "x"})
check('get sobre carpeta rechazado', mc.rechazado(out) and mc.es(out, 'SR_STYLES_NEED_FILE'), out)
out = call('delphi_styles', {"command": "view"})
check('sin path: pide path + reconectar',
      mc.abre(out, 'SR_SYS_MISSING_PARAM_FMT') and '"path"' in out and 'reconnect' in out, out)
out = call('delphi_styles', {"path": r'C:\Windows\win.ini', "command": "view"})
check('fuera de la jaula rechazado', mc.rechazado(out) and mc.es(out, 'SR_JAIL_FMT'), out[:200])

# ---- delphi_search pattern ----
out = call('delphi_search', {"root": STY, "query": "StyleName = 'cardstyle'", "pattern": "*.style", "maxresults": 5})
d = json.loads(out)
check('search pattern=*.style: encuentra', d['total'] >= 1 and d['filesScanned'] >= 1, out[:200])
out = call('delphi_search', {"root": STY, "query": "cardstyle", "maxresults": 5})
check('search sin pattern: sigue sin barrer .style', json.loads(out)['filesScanned'] == 0, out[:200])
# el pattern de search es el de delphi_list desde el 24-oct-2026 (UN lector: varias
# mascaras separadas por ';'); se niega un trozo que no es una mascara
solo = json.loads(call('delphi_search', {"root": STY, "query": "x", "pattern": "*.style"}))['filesScanned']
out = call('delphi_search', {"root": STY, "query": "x", "pattern": "*.style;*.ini"})
# MAS que con *.style solo (en STY esta Battery.Tokens.ini): con >= pasaba aunque se
# ignorara el *.ini (revisor de baterias de la 1.27)
check('search pattern compuesto (*.style;*.ini): barre los .style y los .ini, como list',
      not mc.fallo(out) and json.loads(out)['filesScanned'] > solo, out[:200])
out = call('delphi_search', {"root": STY, "query": "x", "pattern": "*.style;..\\x.ini"})
check('search pattern con un trozo que no es mascara: rechazado', mc.rechazado(out)
      and mc.es(out, 'SR_WS_PATTERN_DEBE_SER_MASCARA_FMT'), out[:200])

# ---- delete ----
out = call('delphi_styles', {"path": S, "command": "delete", "style": "cardstyle_alt"})
check('delete: BORRADO con lineas y contador', mc.abre(out, 'SN_STYLES_DELETED_FMT'), out[:200])
d = json.loads(call('delphi_styles', {"path": S}))
names = [x['style'] for x in d['styles']]
check('delete: el estilo ya no esta y el origen sigue', 'cardstyle_alt' not in names and 'cardstyle' in names, names)
check('delete: el resto del fichero intacto (formheader 7-29)', [x for x in d['styles'] if x['style'] == 'formheader'][0]['lines'] == '7-29', d['styles'])
out = call('delphi_styles', {"path": S, "command": "delete", "style": "noexiste"})
check('delete: estilo inexistente rechazado', mc.rechazado(out) and mc.es(out, 'SR_STYLE_NINGUN_ESTILO_STYLENAME_FMT'), out)
out = call('delphi_styles', {"path": S, "command": "delete"})
check('delete: sin style pide style', mc.es(out, 'SR_STYLES_NEED_STYLE') and not mc.abre(out, 'SN_STYLES_DELETED_FMT'), out)

# 2.2 de la 1.18.0: la forma de un .style en disco la dice DesignerShapeOf.
# IsBinaryStyle miraba solo el $FF: un .style de TEXTO guardado en UTF-16
# (FF FE) se rechazaba por binario, y un flujo TPF0 a pelo pasaba por texto
U16 = os.path.join(STY, 'Utf16.style')
open(U16, 'wb').write(b'\xff\xfe' + STYLE.encode('utf-16-le'))
out = call('delphi_styles', {"path": U16, "command": "view"})
# (revisor de baterias, 18-oct-2026) "no es binario" pasaba con un view
# vacio (STYLE-048, sin outcome) o un INTERNAL: los MISMOS estilos que el mismo
# texto en UTF-8, y alguno
U8 = os.path.join(STY, 'Utf8.style')
open(U8, 'wb').write(STYLE.encode('utf-8'))
de16 = sorted(x.get('style') for x in (mc.como_json(out) or {}).get('styles', []))
de8 = sorted(x.get('style') for x in (mc.como_json(call('delphi_styles', {"path": U8, "command": "view"})) or {}).get('styles', []))
check('un .style de texto en UTF-16 (FF FE) se ve: no es binario, y los mismos estilos que en UTF-8',
      not mc.es(out, 'SR_STYLES_BINARY_FMT') and not mc.fallo(out) and de16 and de16 == de8,
      (de16, de8, out[:200]))
TPF = os.path.join(STY, 'Tpf0.style')
open(TPF, 'wb').write(b'TPF0' + b'\x00' * 40)
out = call('delphi_styles', {"path": TPF, "command": "view"})
check('...y un flujo TPF0 a pelo si es binario', mc.es(out, 'SR_STYLES_BINARY_FMT'), out[:200])
for f in (U16, U8, TPF):
    os.remove(f)

# S7 de la 1.32: sin project=, lint lee los forms de la carpeta de ENCIMA de la de estilos (Styles junto a
# codigofuente, el repo de esta bateria: el valor por defecto se queda). Con un .style suelto en una carpeta de
# proyectos los mezclaba todos sin decirlo (completo de la 1.31.0, 5-dic-2026): STYLE-072 lo dice, con cuantos
UNO = os.path.join(PRJ, 'Bat.dproj')
open(UNO, 'w', encoding='utf-8').write('<Project/>')
# su fuente principal: el proyecto compila UMain (S7d)
BATDPR = os.path.join(PRJ, 'Bat.dpr')
open(BATDPR, 'w', encoding='utf-8').write("program Bat;\n\nuses\n  UMain in 'UMain.pas' {FormMain};\n\nbegin\nend.\n")
out = call('delphi_styles', {"path": S, "command": "lint"})
check('S7a lint con UN proyecto bajo projectDir: sin STYLE-072, y los forms se leen como siempre',
      not mc.es(out, 'SN_STYLES_VARIOS_PROYECTOS_FMT') and (mc.como_json(out) or {}).get('lookupsUsed', 0) > 0,
      out[:300])
OTRO = os.path.join(BASE, 'Otro')
os.makedirs(OTRO)
open(os.path.join(OTRO, 'Otro.dproj'), 'w', encoding='utf-8').write('<Project/>')
out = call('delphi_styles', {"path": S, "command": "lint"})
check('S7b ...con DOS: STYLE-072 dice que el veredicto mezcla los forms de 2 proyectos (ROJO contra 1.31.0)',
      mc.es(out, 'SN_STYLES_VARIOS_PROYECTOS_FMT') and
      (mc.como_json(out) or {}).get('projectsReadNote', '').find('2 projects') >= 0, out[:400])
out = call('delphi_styles', {"path": S, "command": "lint", "project": UNO})
check('S7c ...y con project= uno de ellos, sin la nota', not mc.fallo(out) and
      not mc.es(out, 'SN_STYLES_VARIOS_PROYECTOS_FMT'), out[:300])
# S7d (revisor del paisaje de la 1.31.1): con project= un .dproj, lint lee lo que ESE proyecto compila (el in '...'
# de su .dpr, LecturasDelIn) y sus forms, no su carpeta: otro proyecto en una subcarpeta y una unidad suelta al
# lado no cuentan. Hasta la r3 se recorria la carpeta del .dproj entera
SUB = os.path.join(PRJ, 'sub')
os.makedirs(SUB)
open(os.path.join(SUB, 'Sub.dproj'), 'w', encoding='utf-8').write('<Project/>')
open(os.path.join(SUB, 'USub.fmx'), 'w', encoding='utf-8').write(
    "object FormSub: TFormSub\n  object Label1: TLabel\n    StyleLookup = 'desubinventado'\n  end\nend\n")
SUELTA = os.path.join(PRJ, 'USuelta.pas')
open(SUELTA, 'w', encoding='utf-8').write(
    "unit USuelta;\ninterface\nimplementation\nprocedure X;\nbegin\n  L.StyleLookup := 'sueltainventado';\nend;\nend.\n")
out = call('delphi_styles', {"path": S, "command": "lint", "project": UNO})
faltan = sorted(x['lookup'] for x in mc.aciertos(mc.como_json(out) or {}, 'lookupsWithoutStyle'))
check('S7d project=<un .dproj>: lo que compila y sus forms, no su carpeta (ni sub\\USub.fmx ni USuelta.pas)',
      faltan == ['labelinventado', 'otroinventado'] and not mc.es(out, 'SN_STYLES_VARIOS_PROYECTOS_FMT'),
      (faltan, out[:300]))
out = call('delphi_styles', {"path": S, "command": "lint", "project": PRJ})
faltan = sorted(x['lookup'] for x in mc.aciertos(mc.como_json(out) or {}, 'lookupsWithoutStyle'))
check('S7e control: project=<su carpeta> sigue leyendola entera, y STYLE-072 dice que mezcla 2 proyectos',
      'desubinventado' in faltan and 'sueltainventado' in faltan and mc.es(out, 'SN_STYLES_VARIOS_PROYECTOS_FMT'),
      (faltan, out[:300]))
out = call('delphi_styles', {"path": S, "command": "lint", "project": os.path.join(SUB, 'Sub.dproj')})
check('S7f un .dproj sin su fuente principal: la negativa de un proyecto (no se cae a su carpeta)',
      mc.abre(out, 'SR_UNIT_NO_DPR_FMT'), out[:300])
# S7g (revisores de la 1.31.1): una unidad que el .dpr nombra SIN in y esta en su carpeta la encuentra dcc por su
# nombre (V107): tambien es del proyecto. Se quedaba fuera (FmxMirados 0, STYLE-064)
DOS = os.path.join(PRJ, 'Bat2.dproj')
open(DOS, 'w', encoding='utf-8').write('<Project/>')
DOSDPR = os.path.join(PRJ, 'Bat2.dpr')
open(DOSDPR, 'w', encoding='utf-8').write("program Bat2;\n\nuses\n  UMain;\n\nbegin\nend.\n")
out = call('delphi_styles', {"path": S, "command": "lint", "project": DOS})
faltan = sorted(x['lookup'] for x in mc.aciertos(mc.como_json(out) or {}, 'lookupsWithoutStyle'))
check('S7g project=<un .dproj> cuyo .dpr nombra UMain sin in: la de su carpeta se lee como la lee dcc',
      faltan == ['labelinventado', 'otroinventado'] and not mc.es(out, 'SN_STYLES_SIN_FORMS_FMT'), (faltan, out[:300]))
os.remove(DOS)
os.remove(DOSDPR)
os.remove(UNO)
os.remove(BATDPR)
os.remove(SUELTA)
mc.borra(SUB)
mc.borra(OTRO)

srv.cierra()

# (read-only mode is exercised over HTTP in test_http_auth.py)

mc.fin('styles battery')
