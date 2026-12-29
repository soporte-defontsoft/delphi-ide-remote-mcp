"""E2E battery for v0.60.0-beta - the field round-8 findings.

Three agents worked the server through nothing but MCP on 2026-08-25 (a
security auditor, a contract prober and one doing a real programming job) and
came back with 30+ findings. This battery is those findings turned into
checks, so none of them can come back quietly.

What it covers, by the number the reports used:
  #1  delphi_create is atomic (no orphan .dpr when a file is in the way)
  #2  reserved words refused as unit names
  #3  RTL unit names refused
  #4  a form of the wrong framework refused
  #5  delphi_upload with no chunk NEVER truncates
  #6  delphi_config view on a bare .dpr says what it cannot know
  #7  the real drive letter does not leak through a JSON-escaped newline
  #8  vault_read's footer reports the range it actually showed
  #9  the mailbox notice never names another agent's box
  #10 a missing required parameter is a refusal, not an internal error
  #11 remove-platform is idempotent and will not leave a project with none
  #12 delphi_styles set refuses a value the file could not hold
  #13 renaming a style to a name already there is refused
  #17 delphi_designer prop gives the members of a SET
  #22 delphi_fetch's maxbytes parameter tells the truth about itself
  #26 an upload whose sha does not match is quarantined, not published
  #27 vault_search refuses a target it does not know
  M1  changeset stage validates against the BATCH, not just the disk
  M1b changeset unstage takes one operation back out
  C1  delphi_create kind=unit content=... creates AND fills in one call

Usage:  python tests/python/test_round8.py [path-to-DelphiLspMcp.exe]
"""
import json, os, base64, glob, re as _re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('round8')
# con sus renderizadores, como en el zip: desde la 1.20 el lint dice CLEAN solo
# si el lector del IDE carga lo que la tabla no juzga (DSGN-061, DSGN-154)
EXE = mc.copia_exe(BASE, con_render=True)
VAULT = os.path.join(BASE, 'vault')
os.makedirs(os.path.join(VAULT, 'projects'))
open(os.path.join(VAULT, 'projects', 'nota.md'), 'w', encoding='utf-8').write(
    ''.join('linea %d\n' % i for i in range(1, 41)))


def spawn(extra_env=None):
    env = {'DELPHI_MCP_ROOTS': BASE, 'DELPHI_MCP_VAULT_PATH': VAULT,
           'DELPHI_MCP_VAULT_READONLY': '0'}
    env.update(extra_env or {})
    # "r8": la identidad que mira #9; plazo de 600 s: aqui se compila
    return mc.Stdio(EXE, mc.entorno(env), nombre='r8', t=600)


def raw_result(srv, name, args, t=None):
    """The whole tools/call result as it travels: what the client really sees."""
    r = srv.call_msg(name, args, t)
    return json.dumps(r) if r else '(timeout)'


def J(t):
    # json.loads ESTRICTO (no mc.como_json): #9 mide que la respuesta siga
    # siendo JSON valido
    try:
        return json.loads(t)
    except Exception:
        return {}


def tools_schema(srv):
    r = srv.request('tools/list', {})
    return {t['name']: t for t in r['result']['tools']}


A = spawn()

# ---------------------------------------------------------------- #5, #26 --
UP = os.path.join(BASE, 'subida')
os.makedirs(UP)
VICTIM = os.path.join(UP, 'victima.pas')
open(VICTIM, 'w', encoding='utf-8').write('unit victima;\ninterface\nimplementation\nend.\n')
ORIG = open(VICTIM, 'rb').read()

r = A.call('delphi_upload', {'path': VICTIM})
check('#5 upload sin chunk: RECHAZADO, no truncado',
      mc.abre(r, 'SR_SYS_MISSING_PARAM_FMT') and open(VICTIM, 'rb').read() == ORIG, r[:200])
r = A.call('delphi_upload', {'path': VICTIM, 'chunkbase64': ''})
check('#5 chunk vacio explicito tampoco vacia el fichero',
      mc.rechazado(r) and mc.es(r, 'SR_UPLOAD_NO_CHUNK_FMT') and open(VICTIM, 'rb').read() == ORIG, r[:200])
r = A.call('delphi_upload', {'path': os.path.join(UP, 'nuevo.bin')})
check('#5 sin chunk sobre fichero que no existe: tambien rechazado',
      mc.abre(r, 'SR_SYS_MISSING_PARAM_FMT') and not os.path.exists(os.path.join(UP, 'nuevo.bin')), r[:200])
r = A.call('delphi_upload', {'path': os.path.join(UP, 'nuevo.bin'), 'chunkbase64': ''})
check('#5 chunk vacio sobre fichero que no existe: rechazado con su motivo',
      mc.abre(r, 'SR_UPLOAD_NO_CHUNK_NEW') and not os.path.exists(os.path.join(UP, 'nuevo.bin')), r[:200])

j = J(A.call('delphi_upload', {'path': VICTIM,
                                'chunkbase64': base64.b64encode(b'X').decode(), 'offset': 0}))
check('upload que sustituye lo DICE y dice donde esta la copia',
      j.get('replaced') is True and j.get('previousSize') == len(ORIG) and bool(j.get('backup')),
      str(j)[:300])
# ...y la nota SYS-045 no la repite: su "backup" ya la nombra, en JSON con las barras dobladas, y el filtro la
# buscaba en el texto sin escapar (salia dos veces; revisor del paisaje de la 1.29.1)
check('...y la nota SYS-045 no repite la copia que ya nombra "backup" (ROJO: salia dos veces)',
      'backups' not in j and not mc.es(json.dumps(j), 'SN_COPIAS_DE_LA_LLAMADA_FMT'), str(j)[:400])
# la copia la NOMBRA la respuesta: el glob con la forma de antes era otro
# nombrador escrito a mano (sexta revision: la copia va a su cajon)
_copia = mc.real(j.get('backup', ''))
# ...y esta en SU papelera (en su cajon): una copia escrita en otro sitio
# pasaria el check de antes
check('la copia recuperable existe, es el contenido de antes y esta en su papelera',
      bool(_copia) and os.path.isfile(_copia) and open(_copia, 'rb').read() == ORIG and
      # las dos en su forma LARGA: UP viene de %TEMP% en 8.3 y la respuesta, larga
      os.path.normcase(mc.larga(_copia)) in [os.path.normcase(mc.larga(c)) for c in
                                             mc.copias(UP, 'victima.pas', 'CAJON_SUSTITUIDOS')],
      str(j.get('backup')))

BAD = os.path.join(UP, 'corrupto.bin')
# a trozos: con el fichero entero en una llamada no se escribe nada (UPLOAD-015, 1.22.0)
for _a in mc.subida_en_dos(BAD, b'abc', '0' * 64):
    j = J(A.call('delphi_upload', _a))
check('#26 sha que no cuadra: NO queda publicado con su nombre',
      j.get('verified') is False and not os.path.exists(BAD), str(j)[:300])
# ...en la papelera, en su cajon (A de la 1.19.2: era <nombre>.corrupt al lado,
# en la carpeta viva, y se quedaba para siempre)
_q = mc.real(j.get('quarantined', ''))
check('#26 ...y se dice donde ha quedado apartado: en su cajon de la papelera, con sus bytes',
      bool(_q) and os.path.normcase(mc.larga(_q)) in [os.path.normcase(mc.larga(c)) for c in
                                                     mc.copias(UP, 'corrupto.bin', 'CAJON_CORRUPTOS')]
      and open(_q, 'rb').read() == b'abc' and not os.path.exists(BAD + '.corrupt'),
      str(j)[:300])

# -------------------------------------------------------------------- #7 --
# A build error carries the IDE's own path at the START of a line. Inside the
# JSON string that newline is the two chars \ and n, which used to make the
# masker treat the drive letter as part of a word.
PROJ = os.path.join(BASE, 'FugaTest')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'FugaTest', 'dir': PROJ})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
DPR = os.path.join(PROJ, 'FugaTest.dpr')
# El error va en una unidad que el .dpr nombra por su ruta ABSOLUTA: dcc la
# escribe entera al principio de la linea del error. Desde la 1.15.0 el
# sufijo [ruta del .dproj] ya no viaja en cada linea, y era la unica ruta de
# un error del propio .dpr: sin esto el check de la fuga no media nada.
FUGAU = os.path.join(BASE, 'FugaLib', 'FugaU.pas')
os.makedirs(os.path.dirname(FUGAU), exist_ok=True)
open(FUGAU, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'unit FugaU;\n\ninterface\n\nimplementation\n\ninitialization\n  esto no compila;\nend.\n')
open(DPR, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'program FugaTest;\n\n{$APPTYPE CONSOLE}\n\nuses\n  FugaU in \'' + FUGAU + '\';\n\nbegin\nend.\n')
raw = raw_result(A, 'delphi_build', {'project': os.path.join(PROJ, 'FugaTest.dproj'),
                                     'platform': 'Win64', 'config': 'Debug'}, t=900)
# EL lector de la fuga (mc.fuga_de_letra): el de aqui, que vio el \n escapado,
# era uno de siete (revisor de baterias, 18-oct-2026)
leaked = mc.fuga_de_letra(raw)
check('#7 ninguna unidad REAL viaja en la respuesta del build (ni tras un \\n)',
      not leaked, (leaked, raw[:400]))
check('#7 ...y las virtuales si estan (la respuesta no viene vacia)',
      'srv' in raw.lower(), raw[:300])
# ...y lo que se mide TIENE ruta: el error es el de FugaU con su unidad
# virtual. 'srv' en la respuesta lo cumplia cualquier campo enmascarado (el
# exe, el proyecto), y sin errores las dos de aqui pasaban vacias (revisor de
# baterias de la 1.15.0)
_b7 = J(json.loads(raw)['result']['content'][0]['text'])
check('#7 ...y hay de que hablar: el error es el de FugaU, con su ruta virtual',
      any(mc.virtual(FUGAU).lower() in e.lower() for e in _b7.get('errors', [])), _b7.get('errors'))
check('#7 ...y la ruta del .dproj no se repite al final de cada linea (1.15.0)',
      '.dproj]' not in raw.lower(), raw[:300])

# ------------------------------------------------------------- #1 #2 #3 #4 --
r = A.call('delphi_create', {'kind': 'unit', 'name': 'begin',
                              'project': os.path.join(PROJ, 'FugaTest.dproj')})
check('#2 palabra reservada como nombre de unit: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_RESERVED_FMT'), r[:200])
check('#2 ...y no ha creado el fichero', not os.path.exists(os.path.join(PROJ, 'begin.pas')))
r = A.call('delphi_create', {'kind': 'unit', 'name': 'System',
                              'project': os.path.join(PROJ, 'FugaTest.dproj')})
check('#3 nombre de unit de la RTL: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_RTLNAME_FMT'), r[:200])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'MiApp.Datos',
                              'project': os.path.join(PROJ, 'FugaTest.dproj')})
check('un nombre con espacio de nombres SI se acepta', mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT') or mc.abre(r, 'SR_CREATE_CREADA_NO_REGISTRADA_FMT'), r[:200])

VCLDIR = os.path.join(BASE, 'ProyVcl')
r = A.call('delphi_create', {'kind': 'project-vcl', 'name': 'ProyVcl', 'dir': VCLDIR})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
r = A.call('delphi_create', {'kind': 'project-fmx', 'name': 'OtroFmx', 'dir': VCLDIR})
check('#1 colision: RECHAZADO y NADA creado',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_CLASH_FMT') and not os.path.exists(os.path.join(VCLDIR, 'OtroFmx.dpr')), r[:250])
# ('#1 ...y el mensaje dice que no ha creado nada' RETIRADA en la 1.27: repetia la misma
# condicion, mc.es SR_CREATE_CLASH_FMT, que ya mide el check de arriba; revisor de baterias)
r = A.call('delphi_create', {'kind': 'form-fmx', 'name': 'UCruzado',
                              'project': os.path.join(VCLDIR, 'ProyVcl.dproj')})
check('#4 form FMX en un proyecto VCL: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_FRAMEWORK_FMT') and 'VCL' in r, r[:250])
check('#4 ...y no ha dejado el .pas', not os.path.exists(os.path.join(VCLDIR, 'UCruzado.pas')))
r = A.call('delphi_create', {'kind': 'form-vcl', 'name': 'UBueno',
                              'project': os.path.join(VCLDIR, 'ProyVcl.dproj')})
check('#4 el form del framework que toca SI entra', mc.abre(r, 'SK_CREATE_CREADO_FORM_FMT'), r[:200])
# el marco lo dicen las UNIDADES del uses (EL lector), no un comentario: una
# regex sobre el texto crudo tomaba este proyecto por FMX (medido el 10-oct-2026)
_dpr = os.path.join(VCLDIR, 'ProyVcl.dpr')
_t = open(_dpr, 'rb').read()
open(_dpr, 'wb').write(_t.replace(b'program ProyVcl;', b'program ProyVcl;\r\n\r\n// antes era FMX: FMX.Forms', 1))
r = A.call('delphi_create', {'kind': 'form-vcl', 'name': 'UTrasComentario',
                              'project': os.path.join(VCLDIR, 'ProyVcl.dproj')})
check('#4b un FMX.Forms en un COMENTARIO del .dpr no lo hace FMX: el form VCL entra (y se ve VCL: sin '
      'la nota de consola)',
      b'// antes era FMX' in open(_dpr, 'rb').read() and mc.abre(r, 'SK_CREATE_CREADO_FORM_FMT') and
      not mc.es(r, 'SN_CREATE_CONSOLE_FORM'), r[:300])
# unit scope names: 'uses Forms' sin prefijo no dice el marco; lo dice el .dproj del IDE (FrameworkType)
# y no sale una nota de consola falsa (revisor 7, B6)
_t = open(_dpr, 'rb').read()
open(_dpr, 'wb').write(_t.replace(b'Vcl.Forms', b'Forms', 1))
r = A.call('delphi_create', {'kind': 'form-vcl', 'name': 'UConScope',
                              'project': os.path.join(VCLDIR, 'ProyVcl.dproj')})
check('#4c con unit scope names (uses Forms) el marco lo dice el .dproj: el form VCL entra sin nota de consola',
      b'  Forms,' in open(_dpr, 'rb').read() and mc.abre(r, 'SK_CREATE_CREADO_FORM_FMT') and
      not mc.es(r, 'SN_CREATE_CONSOLE_FORM'), r[:300])

# ------------------------------------------------------------------- #10 --
r = A.call('delphi_package', {})
check('#10 delphi_package sin dir: refusal, no error interno',
      mc.abre(r, 'SR_SYS_MISSING_PARAM_FMT') and mc.resultado(r) == 'INVALID_PARAM', r[:200])
r = A.call('delphi_package', {'dir': ''})
check('#10 delphi_package con dir vacio: su motivo, INVALID_PARAM',
      mc.abre(r, 'SR_PACKAGE_NEED_DIR') and mc.resultado(r) == 'INVALID_PARAM', r[:200])
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'Suelto'})
check('#10 delphi_create de proyecto sin dir: refusal con la pista',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_NEED_DIR') and 'dir' in r and mc.resultado(r) != 'INTERNAL', r[:200])

# -------------------------------------------------------------------- #C1 --
SANO = os.path.join(BASE, 'Sano')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'Sano', 'dir': SANO})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
SANODPROJ = os.path.join(SANO, 'Sano.dproj')
CONT = 'unit ULlena;\r\n\r\ninterface\r\n\r\nfunction Doble(A: Integer): Integer;\r\n\r\n' \
       'implementation\r\n\r\nfunction Doble(A: Integer): Integer;\r\nbegin\r\n' \
       '  Result := A * 2;\r\nend;\r\n\r\nend.\r\n'
r = A.call('delphi_create', {'kind': 'unit', 'name': 'ULlena', 'content': CONT,
                              'project': SANODPROJ})
disk = open(os.path.join(SANO, 'ULlena.pas'), 'rb').read().decode('utf-8-sig')
check('#C1 create con content: crea CON el contenido y lo registra',
      mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT') and 'Result := A * 2;' in disk and not mc.es(r, 'SR_CREATE_CREADA_NO_REGISTRADA_FMT'),
      (r[:200], disk[:80]))
check('#C1 el contenido llega entero y en CRLF', disk.count('\r\n') >= 10 and disk.endswith('end.\r\n'),
      repr(disk[-20:]))
r = A.call('delphi_create', {'kind': 'unit', 'name': 'UOtra', 'content': 'unit NoCoincide;\nend.\n',
                              'project': os.path.join(PROJ, 'FugaTest.dproj')})
check('#C1 content cuyo "unit" no casa con el nombre: RECHAZADO',
      # en PROJ, la carpeta del FugaTest.dproj que se nombra: la de SANO no la iba a tener nunca
      # y la negativa "no la crea" no podia caer (revisor de baterias de la 1.27)
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_CONTENT_NAME_FMT') and not os.path.exists(os.path.join(PROJ, 'UOtra.pas')), r[:200])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'UCorta', 'content': 'unit UCorta;\ninterface\n',
                              'project': os.path.join(PROJ, 'FugaTest.dproj')})
check('#C1 content cortado (sin end.): RECHAZADO', mc.rechazado(r) and mc.es(r, 'SR_CREATE_CONTENT_NOEND'), r[:200])
# (completo de Hermes de la 1.38) los saltos escapados dos veces llegan como texto: "looks cut off" no
# era verdad, y el modelo repitio tres veces. Con un comentario delante, todo el fichero es comentario
for nombre, texto in (('USaltos', 'unit USaltos;\\n\\ninterface\\n\\nimplementation\\n\\nend.\\n'),
                      ('USaltosN', '// una nota\\r\\nunit USaltosN;\\r\\n\\r\\ninterface\\r\\nimplementation\\r\\nend.')):
    r = A.call('delphi_create', {'kind': 'unit', 'name': nombre, 'content': texto, 'project': SANODPROJ})
    check('#C1 %s, con los saltos escritos como texto: RECHAZADO por eso y no por cortado (ROJO)' % nombre,
          mc.rechazado(r) and mc.es(r, 'SR_CREATE_CONTENT_SALTOS_ESCRITOS')
          and not os.path.exists(os.path.join(SANO, nombre + '.pas')), r[:300])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'UUnaLinea', 'project': SANODPROJ,
                             'content': "unit UUnaLinea; interface const S = 'a\\nb'; implementation end."})
check('#C1 una unit de una linea con un \\n en una cadena es una unit: creada',
      not mc.fallo(r) and os.path.exists(os.path.join(SANO, 'UUnaLinea.pas')), r[:300])
# la cabecera y el end. se leen en el CODIGO (revisor de codigo de la 1.10.0,
# medido con una sonda): un 'unit Vieja;' comentado encima negaba la unit por
# su nombre, y un end. comentado pasaba por el final
r = A.call('delphi_create', {'kind': 'unit', 'name': 'UConNota', 'project': SANODPROJ,
                              'content': '{\r\nunit Vieja;\r\n}\r\nunit UConNota;\r\n\r\ninterface\r\n\r\n'
                                         'implementation\r\n\r\nend.\r\n'})
check('#C1 un "unit" comentado encima de la cabecera no es la cabecera',
      mc.abre(r, 'SK_CREATE_CREADA_UNIT_LINEAS_FMT') and os.path.exists(os.path.join(SANO, 'UConNota.pas')), r[:200])
r = A.call('delphi_create', {'kind': 'unit', 'name': 'UFinNota', 'project': SANODPROJ,
                              'content': 'unit UFinNota;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\n'
                                         '{\r\nend.\r\n}\r\n'})
check('#C1 un end. comentado no es el final: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_CREATE_CONTENT_NOEND') and not os.path.exists(os.path.join(SANO, 'UFinNota.pas')),
      r[:200])

# -------------------------------------------------------------------- #6 --
SOLO = os.path.join(BASE, 'soloDpr')
os.makedirs(SOLO)
SOLODPR = os.path.join(SOLO, 'Solo.dpr')
open(SOLODPR, 'w', encoding='utf-8').write(
    "program Solo;\r\n\r\nuses\r\n  System.SysUtils,\r\n  UAlgo in 'UAlgo.pas';\r\n\r\nbegin\r\nend.\r\n")
open(os.path.join(SOLO, 'UAlgo.pas'), 'w', encoding='utf-8').write(
    'unit UAlgo;\r\ninterface\r\nimplementation\r\nend.\r\n')
j = J(A.call('delphi_config', {'project': SOLODPR}))
check('#6 view de un .dpr suelto: dice que NO hay .dproj', j.get('hasDproj') is False, str(j)[:300])
check('#6 ...no inventa framework ni plataformas',
      'frameworkType' not in j and 'platforms' not in j and 'crossPlatform' not in j, str(j)[:300])
check('#6 ...pero SI da las units', any(u.get('unit') == 'UAlgo' for u in j.get('units', [])), str(j)[:300])
r = A.call('delphi_config', {'project': SOLODPR, 'command': 'add-platform', 'platform': 'Win64'})
check('#6 un comando que necesita .dproj sobre un .dpr: refusal clara',
      mc.rechazado(r) and mc.es(r, 'SR_CONFIG_NO_DPROJ_FMT') and '.dproj' in r, r[:250])
j = J(A.call('delphi_config', {'project': os.path.join(VCLDIR, 'ProyVcl.dpr')}))
check('#6 con .dproj al lado, el .dpr se resuelve solo',
      j.get('frameworkType', '') != '' and j.get('hasDproj') is not False, str(j)[:250])
# El gemelo de #6 con un GRUPO: view de un .groupproj contestaba como un
# proyecto vacio (sin plataformas ni configuraciones, crossPlatform "yes"), y
# una orden de escritura lo habria tocado como un .dproj (26-sep-2026).
GRUPO = os.path.join(BASE, 'grupo')
os.makedirs(GRUPO)
GPROJ = os.path.join(GRUPO, 'Todo.groupproj')
rel = os.path.relpath(os.path.join(VCLDIR, 'ProyVcl.dproj'), GRUPO)
open(GPROJ, 'w', encoding='utf-8').write(
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\r\n'
    '  <ItemGroup>\r\n'
    '    <Projects Include="%s"><Dependencies/></Projects>\r\n'
    '    <Projects Include="Falta\\Falta.dproj"><Dependencies/></Projects>\r\n'
    '  </ItemGroup>\r\n</Project>\r\n' % rel)
antes_g = open(GPROJ, 'rb').read()
j = J(A.call('delphi_config', {'project': GPROJ}))
ps = j.get('projects', [])
check('#6b view de un .groupproj: lista SUS proyectos, sin inventar plataformas',
      len(ps) == 2 and [p.get('exists') for p in ps] == [True, False] and
      'platformsEnabled' not in j and 'frameworkType' not in j and mc.es(j.get('note', ''), 'SN_CONFIG_GROUP_VIEW_FMT'),
      str(j)[:300])
r = A.call('delphi_config', {'project': GPROJ, 'command': 'add-platform', 'platform': 'Win64'})
check('#6b ...una orden de escritura sobre el grupo: rechazada (INVALID_PARAM) y sin tocarlo',
      mc.resultado(r) == 'INVALID_PARAM' and mc.es(r, 'SR_CONFIG_GROUP_FMT') and open(GPROJ, 'rb').read() == antes_g, r[:250])
r = A.call('delphi_config', {'project': os.path.join(SOLO, 'UAlgo.pas')})
check('#6b ...y lo que no es un proyecto no se lee como si lo fuera',
      mc.resultado(r) in ('INVALID_PARAM', 'NOT_FOUND') and mc.es(r, 'SR_CONFIG_NOT_PROJECT_FMT'), r[:250])

# ------------------------------------------------------------------- #11 --
r = A.call('delphi_config', {'project': os.path.join(VCLDIR, 'ProyVcl.dproj'),
                              'command': 'add-platform', 'platform': 'Win32'})
r = A.call('delphi_config', {'project': os.path.join(VCLDIR, 'ProyVcl.dproj'),
                              'command': 'remove-platform', 'platform': 'Win32'})
check('#11 remove-platform funciona con otra habilitada', mc.abre(r, 'SN_CFG_DESHABILITADA_PLATAFORMA_QUEDA_DECLAR_FMT'), r[:200])
# el .dproj tal cual estaba, bytes y fecha: el mensaje solo no decia que el no-op no escribiera
# (revisor de baterias de la 1.27)
_pv = os.path.join(VCLDIR, 'ProyVcl.dproj')
_antes11 = (open(_pv, 'rb').read(), os.stat(_pv).st_mtime_ns)
r2 = A.call('delphi_config', {'project': os.path.join(VCLDIR, 'ProyVcl.dproj'),
                               'command': 'remove-platform', 'platform': 'Win32'})
check('#11 repetirlo es idempotente y NO hace copia de un no-op',
      mc.abre(r2, 'SN_CONFIG_PLAT_ALREADY_FMT') and
      (open(_pv, 'rb').read(), os.stat(_pv).st_mtime_ns) == _antes11, r2[:200])
r = A.call('delphi_config', {'project': os.path.join(VCLDIR, 'ProyVcl.dproj'),
                              'command': 'remove-platform', 'platform': 'Win64'})
check('#11 quitar la ULTIMA plataforma: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_CONFIG_PLAT_LAST_FMT'), r[:250])

# ---------------------------------------------------------------- #12 #13 --
STY = os.path.join(BASE, 'estilos')
os.makedirs(STY)
open(os.path.join(STY, 'Mi.style'), 'w', encoding='utf-8').write(
    "object TStyleContainer\r\n"
    "  object TRectangle\r\n"
    "    StyleName = 'cardstyle'\r\n"
    "    Fill.Color = xFF2A2A2A\r\n"
    "  end\r\n"
    "  object TRectangle\r\n"
    "    StyleName = 'buttonstyle'\r\n"
    "    Fill.Color = xFF3A3A3A\r\n"
    "  end\r\n"
    "end\r\n")
SFILE = os.path.join(STY, 'Mi.style')
r = A.call('delphi_styles', {'command': 'set', 'path': SFILE, 'style': 'cardstyle',
                              'prop': 'Fill.Color', 'value': 'no soy un color'})
check('#12 valor imposible en un .style: RECHAZADO antes de escribir',
      mc.rechazado(r) and mc.es(r, 'SR_STYLES_VALUE_GRAMMAR_FMT') and 'no soy un color' not in open(SFILE, encoding='utf-8').read(), r[:250])
r = A.call('delphi_styles', {'command': 'set', 'path': SFILE, 'style': 'cardstyle',
                              'prop': 'Fill.Color', 'value': 'xFF112233'})
check('#12 un valor legal SI se escribe', mc.abre(r, 'SN_STYLES_PROP_SET_FMT'), r[:200])
r = A.call('delphi_styles', {'command': 'set', 'path': SFILE, 'style': 'cardstyle',
                              'prop': 'StyleName', 'value': "'buttonstyle'"})
check('#13 renombrar a un StyleName que ya existe: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_STYLES_RENAME_DUP_FMT') and open(SFILE, encoding='utf-8').read().count("'buttonstyle'") == 1, r[:250])
r = A.call('delphi_styles', {'command': 'set', 'path': SFILE, 'style': 'cardstyle',
                              'prop': 'StyleName', 'value': "'tarjeta'"})
check('#13 un rename limpio se permite y se DICE que es un rename',
      mc.abre(r, 'SN_STYLES_RENAMED_FMT') and "'tarjeta'" in open(SFILE, encoding='utf-8').read(), r[:250])

# ------------------------------------------------------------------- #17 --
j = J(A.call('delphi_designer', {'command': 'prop', 'class': 'TStringGrid', 'prop': 'Options'}))
check('#17 prop de un SET trae sus miembros',
      j.get('kind') == 'set' and 'goEditing' in j.get('members', ''), str(j)[:300])
j = J(A.call('delphi_designer', {'command': 'prop', 'class': 'TButton', 'prop': 'Align'}))
check('#17 los enums siguen igual', 'alNone' in j.get('members', ''), str(j)[:200])

# -------------------------------------------------------------- designer --
DFM = os.path.join(BASE, 'Form1.dfm')
open(DFM, 'w', encoding='utf-8').write(
    "object Form1: TForm1\r\n"
    "  Caption = 'x'\r\n"
    "  object Grid: TNoExisteJamas\r\n"
    "    Left = 8\r\n"
    "  end\r\n"
    "end\r\n")
r = A.call('delphi_designer', {'command': 'lint', 'path': DFM})
# por SU aviso (DSGN-039): el nombre a secas tambien salia en cualquier negativa que citara el
# fichero, y "no acusa a TForm1" sobre una negativa no media nada (revisor de baterias de la 1.27)
check('#15 lint nombra la clase que no conoce',
      mc.es(r, 'SN_LINT_UNKNOWN_CLASS_FMT') and 'TNoExisteJamas' in r, r[:300])
check('#15 ...y no acusa a la clase del propio form',
      mc.es(r, 'SN_LINT_UNKNOWN_CLASS_FMT') and 'TForm1' not in r, r[:300])
FMX = os.path.join(BASE, 'Vista.fmx')
open(FMX, 'w', encoding='utf-8').write(
    "object Vista: TVista\r\n"
    "  object Lista: TVertScrollBox\r\n"
    "    Viewport.Width = 530.000000000000000000\r\n"
    "    Viewport.Height = 200.000000000000000000\r\n"
    "  end\r\n"
    "end\r\n")
r = A.call('delphi_designer', {'command': 'lint', 'path': FMX})
check('#16 Viewport.* (lo escribe el propio IDE) NO se denuncia',
      mc.abre(r, 'SN_DESIGNER_LINT_OK_FMT') and 'Viewport' not in r, r[:300])

# ---------------------------------------------------------------- #8 #27 --
r = A.call('vault_read', {'path': 'projects/nota.md', 'offset': 5, 'limit': 3})
# 40 lineas, las que escribe el fixture: decia 41, la fantasma del salto final
check('#8 el pie dice el rango REAL mostrado', any('5..7 of 40' in l for l in r.splitlines() if mc.es(l, 'SN_VAULT_MORE_FMT')), r[-200:])
check('#8 ...y el cuerpo es ese rango', 'linea 5' in r and 'linea 8' not in r, r[:300])
r = A.call('vault_read', {'path': 'projects/nota.md', 'offset': 99999})
check('#28 offset pasado del final: se explica, no se calla',
      mc.es(r, 'SR_VAULT_PAST_END_FMT') and 'has 40 lines' in r, r[:200])
r = A.call('vault_search', {'target': 'contents', 'pattern': 'linea'})
check('#27 target invalido: RECHAZADO en vez de caer a files en silencio',
      mc.resultado(r) == 'INVALID_PARAM' and mc.es(r, 'SR_VAULT_TARGET_FMT') and 'files' in r and 'content' in r, r[:250])
r = A.call('vault_search', {'target': 'content', 'pattern': 'linea 3'})
check('#27 el target bueno sigue funcionando', 'nota.md' in r, r[:200])

# ------------------------------------------------------------------- #22 --
schema = tools_schema(A)
desc = json.dumps(schema['delphi_fetch']['inputSchema'])
# (revisor de baterias, 18-oct-2026) los limites, del FUENTE (el juez): '4' in
# desc era cierto con solo '1048576' (lleva un 4), y el tope ya no es de 4 MB
_ws = open(os.path.join(mc.REPO, 'src', 'Server', 'Mcp.Tools.Workspace.pas'), encoding='utf-8-sig', errors='replace').read()
def _tope(nombre):
    m = _re.search(r'\b' + nombre + r'\s*=\s*([\d\s*]+);', _ws)
    v = 1
    for f in (m.group(1).split('*') if m else []):
        v *= int(f)
    return v if m else 0
_max, _small = _tope('MAX_CHUNK'), _tope('SMALL_CHUNK')
check('#22 maxbytes documenta el limite REAL de los trozos inline (los del fuente: %d y %d)' % (_small, _max),
      _max > 0 and _small > 0 and str(_small) in desc and str(_max) in desc, desc[:400])

# ---------------------------------------------------------- M1 / unstage --
CS = os.path.join(BASE, 'tanda')
os.makedirs(CS)
UNO = os.path.join(CS, 'Uno.pas')
open(UNO, 'w', encoding='utf-8').write('unit Uno;\r\ninterface\r\nimplementation\r\nend.\r\n')
r = A.call('delphi_changeset', {'command': 'begin'})
# The id by its own shape (ChangesetBegin: hhnnss-seq-8 hex), not by the
# words around it: the message now OPENS with its tag, which also has a '-'.
CID = mc.id_changeset(r)
r = A.call('delphi_changeset', {'command': 'stage', 'id': CID, 'kind': 'delete', 'path': UNO})
check('M1 delete se apila', mc.abre(r, 'SN_CHANGESET_STAGED_FMT'), r[:200])
r = A.call('delphi_changeset', {'command': 'stage', 'id': CID, 'kind': 'create', 'path': UNO,
                                 'content': 'unit Uno;\r\ninterface\r\nimplementation\r\nend.\r\n'})
check('M1 create del MISMO fichero tras el delete: se acepta (la tanda es un plan)',
      not mc.fallo(r), r[:250])
r = A.call('delphi_changeset', {'command': 'stage', 'id': CID, 'kind': 'create',
                                 'path': os.path.join(CS, 'Dos.pas'), 'content': 'unit Dos;\r\nend.\r\n'})
r = A.call('delphi_changeset', {'command': 'stage', 'id': CID, 'kind': 'create',
                                 'path': os.path.join(CS, 'Dos.pas'), 'content': 'x'})
check('M1 crear DOS veces el mismo fichero en la misma tanda: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_VIRT_EXISTS_FMT'), r[:250])
r = A.call('delphi_changeset', {'command': 'unstage', 'id': CID})
check('M1b unstage quita la ultima y dice cuantas quedan',
      mc.abre(r, 'SN_CHANGESET_UNSTAGED_FMT') and ' 2 ' in r, r[:250])
r = A.call('delphi_changeset', {'command': 'unstage', 'id': CID, 'n': 99})
check('M1b unstage con n imposible: RECHAZADO con el numero bueno',
      mc.rechazado(r) and mc.es(r, 'SR_CHANGESET_UNSTAGE_N_FMT') and '2' in r, r[:250])
r = A.call('delphi_changeset', {'command': 'preview', 'id': CID})
check('M1 preview aguanta una operacion sobre algo que aun no existe',
      not mc.fallo(r), r[:250])
r = A.call('delphi_changeset', {'command': 'commit', 'id': CID})
check('M1 la tanda delete+create se aplica entera (el Uno.pas NUEVO en el disco)',
      not mc.fallo(r) and os.path.exists(UNO) and
      b'unit Uno;\r\ninterface\r\nimplementation' in open(UNO, 'rb').read(), r[:250])

# --------------------------------------------------------------------- #9 --
MBOX = mc.buzon(os.path.join(BASE, 'messages'))  # el del proceso local: sin workspace
os.makedirs(os.path.join(MBOX, 'otro'), exist_ok=True)
open(os.path.join(MBOX, 'otro', '20260825-privado.md'), 'w', encoding='utf-8').write(
    '# privado\n\nsolo para otro\n')
MSG = spawn()
t = MSG.call('delphi_workspace', {})
check('#9 el aviso NO nombra el buzon ajeno', 'otro' not in t, t[-250:])
# v1.0.4-beta: y ya NO lo dice en cada respuesta. Contar el correo ajeno era
# la otra mitad del mismo arreglo y envejecio igual de mal: seis mensajes
# para otros ids, que quien lee no puede ni leer ni limpiar, dejaban la linea
# clavada en TODAS sus respuestas para siempre (medido sobre 40 llamadas
# seguidas). Un aviso que grita en cada respuesta ensena a los agentes a
# saltarse la unica linea que importara cuando el correo si sea suyo. Ese
# recuento vive ahora en delphi_workspace, que es la llamada de orientacion.
check('#9 ...y NO anuncia el correo ajeno en cada respuesta',
      not mc.es(t, 'SN_MESSAGES_PENDING_FMT') and mc.resultado(t) not in ('INTERNAL', 'NO_ANSWER'), t[-250:])
check('#9b ...pero se puede saber que lo hay, en la ficha del servidor',
      json.loads(t).get('server', {}).get('mailboxes') == 1, t[-250:])
# Desde 2026-09-25 no hay buzon "para todos": el aviso que va en cada
# respuesta es el del correo PROPIO (la identidad del handshake, aqui "r8").
os.makedirs(os.path.join(MBOX, 'r8'), exist_ok=True)
open(os.path.join(MBOX, 'r8', '20260825-general.md'), 'w', encoding='utf-8').write(
    '# general\n\npara ti\n')
t = MSG.call('delphi_workspace', {})
check('#9 el correo PROPIO si se anuncia como tuyo',
      mc.es(t, 'SN_MESSAGES_PENDING_FMT') and '(r8)' in t, t[-250:])
# El aviso se pegaba DETRAS del resultado: con correo esperando, cualquier
# respuesta JSON dejaba de poder parsearse (json.loads reventaba de la nada,
# y solo mientras hubiera correo). Ahora entra DENTRO del objeto.
jw = J(t)
check('#9 con correo esperando, una respuesta JSON SIGUE siendo JSON',
      jw != {} and 'roots' in jw, t[:120])
check('#9 ...y el aviso viaja dentro, en "mailbox"',
      mc.es(jw.get('mailbox', ''), 'SN_MESSAGES_PENDING_FMT') and '(r8)' in jw.get('mailbox', ''), str(jw.get('mailbox'))[:150])
MSG.mata()

# ------------------------------------------------------------------- #19 --
# add-deployfile escribia rutas ABSOLUTAS donde el IDE escribe relativas, y
# luego remove-deployfile no encontraba sus propias entradas.
EXTRA = os.path.join(SANO, 'datos.txt')
open(EXTRA, 'w', encoding='utf-8').write('x' + chr(10))
r = A.call('delphi_config', {'project': SANODPROJ, 'command': 'add-deployfile',
                              'platform': 'Win32', 'path': EXTRA}, t=600)
if mc.rechazado(r) or mc.resultado(r) in ('INVALID_PARAM', 'NOT_FOUND'):
    check('#19 add-deployfile disponible en esta maquina', False, r[:200])
else:
    dep = os.path.join(SANO, 'Sano.deployproj')
    xml = open(dep, encoding='utf-8-sig', errors='replace').read() if os.path.exists(dep) else ''
    check('#19 la entrada se escribe RELATIVA, como el IDE',
          'Include="datos.txt"' in xml and SANO not in xml, xml[-400:] if xml else '(sin .deployproj)')
    r2 = A.call('delphi_config', {'project': SANODPROJ, 'command': 'remove-deployfile',
                                   'platform': 'Win32', 'path': EXTRA})
    check('#19 ...y remove-deployfile la encuentra', mc.abre(r2, 'SN_CONFIG_DEPLOY_REMOVED_FMT'), r2[:200])

# ------------------------------------------------- M4: delphi_help ---------
r = A.call('delphi_help', {})
check('M4 help por defecto: la tabla tarea -> tool',
      'delphi_edit' in r and 'delphi_test' in r and 'delphi_changeset' in r, r[:200])
check('M4 ...y cabe en poco: es un atajo, no el catalogo', len(r) < 4000, len(r))
r = A.call('delphi_help', {'command': 'conventions'})
check('M4 conventions dice lo que vale para todas',
      'srvd:' in r and mc.es(r, 'SN_HELP_CONVENTIONS') and mc.PAPELERA in r, r[:200])
j = J(A.call('delphi_help', {'command': 'tool', 'name': 'edit'}))
check('M4 una tool suelta: descripcion + parametros',
      j.get('tool') == 'delphi_edit' and 'properties' in j.get('parameters', {}), str(j)[:200])
j = J(A.call('delphi_help', {'name': 'delphi_changeset'}))
check('M4 con solo name, la intencion es obvia', j.get('tool') == 'delphi_changeset', str(j)[:200])
r = A.call('delphi_help', {'command': 'tool', 'name': 'noexiste'})
check('M4 tool inventada: RECHAZADO diciendo cuales hay',
      mc.rechazado(r) and mc.es(r, 'SR_HELP_NO_TOOL_ALL_FMT') and 'delphi_edit' in r, r[:200])
# #24 el schema decia classname_/create_ y la prosa class=/create=true
sc = tools_schema(A)
props = set(sc['delphi_designer']['inputSchema']['properties']) |         set(sc['delphi_textedit']['inputSchema']['properties'])
check('#24 ningun parametro se anuncia con guion bajo final',
      not any(k.endswith('_') for k in props), sorted(props))
check('#24 ...y los nombres son los de la prosa',
      'classname' in props and 'create' in props, sorted(props))

r = A.call('delphi_help', {'command': 'volar'})
# por SU negativa (SR_HELP_CMD): 'tasks' y 'conventions' salen tambien en la tabla de tasks
# (revisor de baterias de la 1.27)
check('M4 command invalido: los tres validos',
      mc.abre(r, 'SR_HELP_CMD') and 'tasks' in r and 'conventions' in r, r[:200])

# ------------------------------------------------ C2/C4/F2 del campo -------
# (C2 RETIRADA en la 1.27: aqui no hay repositorio, repos=[] y all() sobre una lista
# vacia daba PASS con o sin el arreglo de la 1.15.0. Lo mide, con un repositorio de
# verdad, test_listas_1150 L7; revisor de baterias)
# (revisor de baterias, 18-oct-2026) VARIOS errores de verdad: FugaU tenia uno,
# y "menos de dos" pasaba sin mirar nada
open(FUGAU, 'w', encoding='utf-8-sig', newline='\r\n').write(
    'unit FugaU;\n\ninterface\n\nimplementation\n\ninitialization\n  NoExisteUno := 1;\n  NoExisteDos := 2;\nend.\n')
raw = raw_result(A, 'delphi_build', {'project': os.path.join(PROJ, 'FugaTest.dproj'),
                                     'platform': 'Win64', 'config': 'Debug'}, t=900)
b = json.loads(raw)['result']['content'][0]['text']
jb = J(b)
_errs = jb.get('errors', [])
check('F2 (preparacion) el build tiene varios errores', len(_errs) >= 2, str(jb)[:250])
check('F2 un build con varios errores nombra el PRIMERO',
      bool(jb.get('firstError')) and bool(jb.get('firstErrorNote')) and bool(_errs)
      and ('NoExisteUno' in jb.get('firstError', '') or jb.get('firstError') in _errs[0] or _errs[0] in jb.get('firstError', '')),
      str(jb)[:250])

A.mata()
mc.borra(BASE)  # con el servidor va su caja de paquetes: cien megas (V65 de la 1.24)
mc.fin('round-8 battery')
