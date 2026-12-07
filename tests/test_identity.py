"""E2E battery for v0.68.0-beta - per-session agent identity.

The operator asked for two things at once: that each agent purge ITS OWN trash
without touching another's, and whether agents can be made to identify
themselves on the handshake and on requests. They are the same question.

The answer here is two-phase, over HTTP: the SHARED Bearer token is the door;
then the handshake's clientInfo.name is bound to the Mcp-Session-Id the server
issues - a secret it generated and the client echoes on every request. So the
name is fixed at connect time and cannot be re-declared per call: to be taken
for another agent you would have to steal their session id.

  I1  the mailbox knows who you are without you typing your id
  I2  a trashed item is tagged with who trashed it
  I3  one agent cannot purge another's copy; it can purge its own
  I4  an HTTP session with no name is NOT the operator: it has its own
      identity and cannot purge another agent's copy (V111 of 1.23.1, David:
      "identidad propia"; it was trusted with anyone's trash)
  I5  the operator (stdio with no name) is still trusted with anyone's trash
  I6  a request with NO session at all (no Mcp-Session-Id, no initialize) is
      NOT the operator either: its own identity, so it cannot purge another
      agent's copy - the hole V111 left for a header-less request (V159 of
      1.23.1, measured; server/discover is a real header-less probe, so a 400
      would break it - the fix is its own identity, never the empty one)
  I8  (K4 del cierre de la 1.32.0) una copia SELLADA sin marca de dueno no
      la purga ningun agente, ni el que la borro (FILE-054); el cajon o el dia
      que la tienen no se purgan enteros (FILE-055); la caducidad la quita y el
      operador si puede. La marca va por el escritor atomico (hasta 232): la
      copia de una ruta de 230 a 259 se hacia sin ella y era "de nadie",
      purgable por cualquiera (ROJO contra la 1.31.0). Guardas: lo propio con
      marca se purga, y una copia DIARIA (sin marca por diseno) la sigue
      purgando cualquiera, sola o con su dia
  I9  la papelera que una carpeta tirada entera llevaba DENTRO es de quien la
      tiro: el dueno se buscaba solo hasta esa papelera, y una copia diaria de
      alli la purgaba otro agente (ROJO contra la 1.31.0)
  I10 (guarda) purgar la copia de esa carpeta cuenta lo de OTRO agente de su
      papelera de dentro (FILE-008)
  I11 ...y una copia sellada SIN marca de alli (FILE-055; ROJO contra la
      1.31.0 y contra el primer arreglo de K4, que solo miraba dias y cajones)

Usage:  python tests/test_identity.py [path-to-DelphiLspMcp.exe]
"""
import os, glob
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('identity')
EXE = mc.copia_exe(BASE)
for name in ('a.txt', 'b.txt', 'c.txt'):
    open(os.path.join(BASE, name), 'w').write(name)

PORT = mc.puerto_libre()
env = mc.entorno({'DELPHI_MCP_ROOTS': BASE,
                  'DELPHI_MCP_BIND_IP': '127.0.0.1'})  # loopback: sin avisos del firewall
# v0.98: o workspace o nada - la bateria presenta su token
TOKEN = 'bateria-workspace'
with open(os.path.join(BASE, 'settings.ini'), 'w') as _f:
    _f.write('[Workspace.Bateria]\nToken=%s\nRoots=%s\n' % (TOKEN, BASE))
proc = mc.lanza_http(EXE, PORT, env)
# un cliente, una SESION por agente: la identidad va atada al Mcp-Session-Id,
# y cada llamada dice con cual habla (sid=)
cli = mc.Http(PORT, TOKEN)


def trashed(name):
    return mc.copias(BASE, name, 'CAJON_BORRADOS')


def sin_cabecera(cli, name, args):
    """Un tools/call por HTTP SIN la cabecera Mcp-Session-Id y sin initialize
    (sid=None): el hueco de V159. Devuelve el texto de la tool, como
    cli.call()."""
    body = {"jsonrpc": "2.0", "id": 777, "method": "tools/call",
            "params": {"name": name, "arguments": args}}
    _st, _h, raw = mc.post(cli.url, body, cli.token, sid=None)
    return mc.texto(next((m for m in mc.Http.mensajes(raw) if m.get('id') == 777), None))


try:
    alice = cli.session('alice')
    bob = cli.session('bob')
    # sid=None volveria a la ULTIMA sesion del cliente (la de bob): sin dos
    # sesiones distintas de verdad, I3 mediria a bob contra si mismo
    assert alice and bob and alice != bob, (alice, bob)

    # I1
    r = cli.call('delphi_messages', {'command': 'check'}, sid=alice)
    check('I1 el buzon usa tu identidad sin que la teclees',
          'alice' in r, r[:150])

    # I2
    cli.call('delphi_delete', {'path': os.path.join(BASE, 'a.txt')}, sid=alice)
    ca = trashed('a.txt')
    check('I2 la copia lleva marcador de quien la borro',
          bool(ca) and os.path.exists(mc.marca_dueno(ca[0])) and
          open(mc.marca_dueno(ca[0])).read().strip().endswith('alice'), ca)

    # I3
    r = cli.call('delphi_delete', {'path': ca[0], 'purge': True}, sid=bob)
    check('I3 otro agente NO puede purgar tu copia',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_NOT_YOURS_FMT') and 'alice' in r and os.path.exists(ca[0]), r[:200])
    r = cli.call('delphi_delete', {'path': ca[0], 'purge': True}, sid=alice)
    check('I3 pero tu SI purgas la tuya',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(ca[0]), r[:150])

    # I4 - una sesion HTTP SIN nombre ya no es el operador (V111 de la 1.23.1):
    # era la identidad vacia y purgaba la papelera de todos; ahora tiene la suya
    cli.call('delphi_delete', {'path': os.path.join(BASE, 'b.txt')}, sid=bob)
    cb = trashed('b.txt')
    anon = cli.session('')  # no clientInfo.name
    assert anon and anon not in (alice, bob), anon
    r = cli.call('delphi_delete', {'path': cb[0], 'purge': True}, sid=anon)
    check('I4 una sesion HTTP sin nombre NO purga la copia de otro: tiene su identidad propia',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_NOT_YOURS_FMT') and 'bob' in r and os.path.exists(cb[0]),
          r[:200])

    # I6 - una peticion HTTP SIN la cabecera Mcp-Session-Id (ni initialize)
    # caia en la identidad VACIA, la del operador, y purgaba la papelera de
    # cualquiera, tambien en produccion (sin confinamiento). Ahora tiene la
    # suya. cb[0] sigue ahi tras I4 (denegado).
    r = sin_cabecera(cli, 'delphi_delete', {'path': cb[0], 'purge': True})
    check('I6 una peticion sin Mcp-Session-Id NO es el operador: no purga la copia de bob',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_NOT_YOURS_FMT') and 'bob' in r and os.path.exists(cb[0]),
          r[:200])

    # I7 - un fichero que se LLAMA como una marca (algo.by) dentro de la carpeta que bob tiro: la purga
    # lo tomaba por una marca huerfana (no hay 'algo' a su lado) y alice lo borraba para siempre sin
    # preguntar de quien es la copia que lo contiene (C5 del revisor del paisaje del cierre de la 1.26).
    # La jaula niega CREAR un *.by, pero llega por git, por copy o en un zip: aqui lo planta la bateria
    CARP = os.path.join(BASE, 'carp')
    os.makedirs(CARP)
    open(os.path.join(CARP, 'algo.by'), 'w').write('de bob')
    cli.call('delphi_delete', {'path': CARP}, sid=bob)
    cc = trashed('carp')
    dentro = os.path.join(cc[0], 'algo.by') if cc else ''
    r = cli.call('delphi_delete', {'path': dentro, 'purge': True}, sid=alice)
    check('I7 un *.by dentro de la copia de bob no es una marca de alice: no lo purga',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_NOT_YOURS_FMT') and 'bob' in r and os.path.exists(dentro),
          (cc, r[:200]))

    # I8 (K4 del cierre de la 1.32.0): una copia SELLADA sin marca de dueno no la purga ningun agente
    K4 = os.path.join(mc.larga(BASE), 'k4')
    os.makedirs(K4)
    SELLO = '-123456789'  # la forma del sello de TrashStampedName (hhnnsszzz): solo su largo
    EXTRA = len(os.path.join(mc.PAPELERA, mc.dia_de_papelera(), mc._papelera()['CAJON_BORRADOS'], '')) + len(SELLO)

    def con_copia_de(carpeta, pref, largo):
        """carpeta\\pref<zzz> cuya copia sellada en el cajon de lo borrado mide <largo> caracteres."""
        p = os.path.join(carpeta, pref)
        return p + 'z' * (largo - EXTRA - len(p))

    larga = con_copia_de(K4, 'f_', 245)
    open(larga, 'w').write('sin marca')
    open(os.path.join(K4, 'mio.txt'), 'w').write('de alice')
    cli.call('delphi_delete', {'path': os.path.join(K4, 'mio.txt')}, sid=alice)
    r = cli.call('delphi_delete', {'path': larga}, sid=alice)
    cl = mc.copias(K4, os.path.basename(larga), 'CAJON_BORRADOS')
    cm = mc.copias(K4, 'mio.txt', 'CAJON_BORRADOS')
    check('I8 (la medida de K4) la copia sellada de 245 caracteres se hace SIN su marca de dueno',
          not mc.rechazado(r) and len(cl) == 1 and len(cl[0]) == 245 and not os.path.exists(mc.marca_dueno(cl[0])),
          (r[:160], [len(c) for c in cl]))
    sl = cl[0] if cl else os.path.join(K4, 'no-hay')
    cajon = os.path.dirname(sl)
    dia = os.path.dirname(cajon)
    r = cli.call('delphi_delete', {'path': sl, 'purge': True}, sid=bob)
    check('I8 una copia sellada SIN marca: otro agente no la purga (FILE-054; ROJO contra la 1.31.0: la purgaba)',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_SIN_DUENO_FMT') and os.path.exists(sl), r[:200])
    r = cli.call('delphi_delete', {'path': sl, 'purge': True}, sid=alice)
    check('I8 ...ni el agente que la borro: sin marca nadie sabe que es suya (FILE-054)',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_SIN_DUENO_FMT') and os.path.exists(sl), r[:200])
    r = cli.call('delphi_delete', {'path': cajon, 'purge': True}, sid=alice)
    check('I8 el cajon que la tiene no se purga entero (FILE-055), y las dos copias siguen (ROJO: se iban las dos)',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_FOLDER_SIN_DUENO_FMT') and os.path.exists(sl) and
          bool(cm) and os.path.exists(cm[0]), r[:200])
    r = cli.call('delphi_delete', {'path': dia, 'purge': True}, sid=alice)
    check('I8 ...ni la carpeta del dia (FILE-055)',
          mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_FOLDER_SIN_DUENO_FMT') and os.path.exists(sl), r[:200])
    r = cli.call('delphi_delete', {'path': cm[0] if cm else sl, 'purge': True}, sid=alice)
    check('I8 (guarda) la copia propia CON marca se purga',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and bool(cm) and not os.path.exists(cm[0]), r[:150])
    # una CARPETA cuya copia tampoco cabe con su marca: lo de dentro no lleva marca propia (la busca en la copia)
    cf = con_copia_de(K4, 'c_', 238)
    os.makedirs(cf)
    open(os.path.join(cf, 'a'), 'w').write('dentro')
    r = cli.call('delphi_delete', {'path': cf}, sid=alice)
    ccf = mc.copias(K4, os.path.basename(cf), 'CAJON_BORRADOS')
    dentro_f = os.path.join(ccf[0], 'a') if ccf else os.path.join(K4, 'no-hay')
    r2 = cli.call('delphi_delete', {'path': dentro_f, 'purge': True}, sid=alice)
    check('I8 lo de DENTRO de una carpeta sellada sin marca tampoco se purga (FILE-054)',
          not mc.rechazado(r) and len(ccf) == 1 and not os.path.exists(mc.marca_dueno(ccf[0])) and
          mc.rechazado(r2) and mc.es(r2, 'SR_FILE_PURGE_SIN_DUENO_FMT') and os.path.exists(dentro_f),
          (r[:120], r2[:200]))
    # guardas: la copia DIARIA (la de antes del primer cambio del dia) no lleva marca nunca, y la purga cualquiera
    K4D = os.path.join(mc.larga(BASE), 'k4d')
    os.makedirs(K4D)
    for n in ('e1.txt', 'e2.txt', 'otro.txt'):
        open(os.path.join(K4D, n), 'w').write('uno\n')
    cli.call('delphi_textedit', {'path': os.path.join(K4D, 'e1.txt'), 'old': 'uno', 'new': 'dos'}, sid=alice)
    cli.call('delphi_textedit', {'path': os.path.join(K4D, 'e2.txt'), 'old': 'uno', 'new': 'dos'}, sid=alice)
    cli.call('delphi_delete', {'path': os.path.join(K4D, 'otro.txt')}, sid=alice)
    dia_d = os.path.join(K4D, mc.PAPELERA, mc.dia_de_papelera())
    diaria = os.path.join(dia_d, 'e1.txt')
    existia = os.path.isfile(diaria) and os.path.isfile(os.path.join(dia_d, 'e2.txt'))
    r = cli.call('delphi_delete', {'path': diaria, 'purge': True}, sid=bob)
    check('I8 (guarda) una copia DIARIA (sin marca por diseno) la sigue purgando cualquier agente',
          existia and mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(diaria), r[:150])
    r = cli.call('delphi_delete', {'path': dia_d, 'purge': True}, sid=alice)
    check('I8 (guarda) el dia con una copia diaria y una sellada propia se purga entero',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(dia_d), r[:150])

    # I9: la papelera que una carpeta lleva DENTRO viaja con ella al tirarla entera, y lo de alli es de quien la
    # tiro. El dueno se buscaba hacia arriba hasta la papelera de DENTRO y se paraba alli: una copia diaria de
    # dentro (sin marca, de cualquiera) la purgaba otro agente. Ahora sale con el de la copia que la contiene
    K9 = os.path.join(BASE, 'k9')
    os.makedirs(K9)
    open(os.path.join(K9, 'u.txt'), 'w').write('uno\n')
    cli.call('delphi_textedit', {'path': os.path.join(K9, 'u.txt'), 'old': 'uno', 'new': 'dos'}, sid=bob)
    cli.call('delphi_delete', {'path': K9}, sid=bob)
    c9 = trashed('k9')
    interior = os.path.join(c9[0], mc.PAPELERA, mc.dia_de_papelera(), 'u.txt') if c9 else os.path.join(K9, 'no-hay')
    existia = os.path.isfile(interior)
    r = cli.call('delphi_delete', {'path': interior, 'purge': True}, sid=alice)
    check('I9 la copia diaria de la papelera que viajo DENTRO de la carpeta de bob: alice no la purga (FILE-009)',
          existia and mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_NOT_YOURS_FMT') and 'bob' in r and
          os.path.isfile(interior), (c9, existia, r[:200]))
    r = cli.call('delphi_delete', {'path': interior, 'purge': True}, sid=bob)
    check('I9 (guarda) y bob si',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(interior), r[:150])

    # I10/I11: purgar la copia de una carpeta tirada entera es purgar tambien la papelera que llevaba dentro: lo
    # de otro agente de alli (I10, FILE-008) y una copia sellada sin marca de alli (I11, FILE-055) cuentan
    K10 = os.path.join(BASE, 'k10')
    os.makedirs(K10)
    open(os.path.join(K10, 'x.txt'), 'w').write('de bob')
    cli.call('delphi_delete', {'path': os.path.join(K10, 'x.txt')}, sid=bob)
    cli.call('delphi_delete', {'path': K10}, sid=alice)
    c10 = trashed('k10')
    dentro10 = mc.copias(c10[0], 'x.txt', 'CAJON_BORRADOS') if c10 else []
    r = cli.call('delphi_delete', {'path': c10[0], 'purge': True}, sid=alice) if c10 else 'sin copia'
    check('I10 la copia de una carpeta con una copia de bob en su papelera de dentro: alice no la purga (FILE-008)',
          len(dentro10) == 1 and mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_FOLDER_NOT_YOURS_FMT') and
          'bob' in r and os.path.exists(c10[0]), (dentro10, r[:200]))
    K11 = os.path.join(BASE, 'k11')
    # una copia sellada sin marca CORTA: la de una llamada sin identidad (la de K4, larga, no viaja: GUARD-047)
    sin_id = os.path.join(K11, mc.PAPELERA, mc.dia_de_papelera(), mc.CAJON_BORRADOS, 'y.txt-123456789')
    os.makedirs(os.path.dirname(sin_id))
    open(sin_id, 'w').write('sin identidad')
    cli.call('delphi_delete', {'path': K11}, sid=alice)
    c11 = trashed('k11')
    r = cli.call('delphi_delete', {'path': c11[0], 'purge': True}, sid=alice) if c11 else 'sin copia'
    check('I11 ...ni con una copia sellada SIN marca en esa papelera de dentro (FILE-055)',
          len(c11) == 1 and mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_FOLDER_SIN_DUENO_FMT') and
          os.path.exists(c11[0]), (c11, r[:200]))
finally:
    proc.kill()

# I5 - el operador de verdad (stdio, un proceso, sin nombre) si: su propia copia
# del exe (sin el settings.ini del workspace de arriba) con las mismas raices
STDIO = os.path.join(BASE, 'stdio')
srv = mc.Stdio(mc.copia_exe(STDIO), mc.entorno({'DELPHI_MCP_ROOTS': BASE}), nombre='')
try:
    r = srv.call('delphi_delete', {'path': cb[0], 'purge': True})
    check('I5 el operador (stdio sin nombre) purga cualquier copia',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(cb[0]), r[:150])
    r = srv.call('delphi_delete', {'path': sl, 'purge': True})
    check('I8 el operador (stdio sin nombre) SI purga la copia sellada sin marca',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(sl), r[:150])
finally:
    srv.mata()

mc.borra(BASE)  # su carpeta, con sus copias del exe (revisor de baterias de la 1.27)
mc.fin('identity battery')
