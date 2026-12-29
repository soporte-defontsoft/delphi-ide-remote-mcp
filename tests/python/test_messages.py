r"""E2E battery for delphi_messages: the operator's mailbox (the way back of
delphi_report). Messages are .md files in messages\<agent>\ next to the server
exe - one box per agent, none "for everyone" (a notice for all goes into each
agent's folder, 2026-09-25). While the caller's own mail waits EVERY tool
answer ends with a PENDING MESSAGES line; read delivers it and DELETES it,
like a capture: nothing is kept aside, nothing is purged later.

Usage:  python tests/python/test_messages.py [path-to-DelphiLspMcp.exe]
The exe is COPIED to a scratch folder so the mailbox is private to the run.
"""
import json, os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('messages')
EXE = mc.copia_exe(BASE)
MSG = mc.buzon(os.path.join(BASE, 'messages'))  # el del proceso local: sin workspace
os.makedirs(os.path.join(MSG, 'dsh'))
open(os.path.join(MSG, 'dsh', '20260823-0100-deploy.md'), 'w', encoding='utf-8').write(
    '# Reconecta y sigue con el Deploy\n\nEl server se reinicio. Sigue con target=Deploy.\n')
# el buzon de ESTE cliente (clientInfo.name = messages-battery)
os.makedirs(os.path.join(MSG, 'messages-battery'))
open(os.path.join(MSG, 'messages-battery', '20260823-0102-propio.md'), 'w', encoding='utf-8').write(
    '# Correo propio\n\nPara quien pregunta.\n')
# un .md suelto en la raiz: antes era "para todos"; ya no es correo de nadie
open(os.path.join(MSG, '20260823-0059-aviso.md'), 'w', encoding='utf-8').write(
    '# Aviso general\n\nVentana de mantenimiento a las 02:00.\n')
# E3 de la 1.35: una carpeta que no es el SlugDeAgente de nadie ('mi agente', con espacio: el suyo seria
# mi-agente) no es un buzon - nadie la lee - y contaba en la ficha del servidor (ROJA contra 78a0b9d2: 3)
os.makedirs(os.path.join(MSG, 'mi agente'))
open(os.path.join(MSG, 'mi agente', '20260823-0103-nadie.md'), 'w', encoding='utf-8').write('# De nadie\n')

env = mc.entorno({'DELPHI_MCP_ROOTS': BASE})
srv = mc.Stdio(EXE, env, nombre='messages-battery')
call = srv.call


print('== messages battery ==')
t = call('delphi_workspace', {})
# Desde 2026-09-25 no hay buzon "para todos" (un aviso general se deja en la
# carpeta de cada agente) y un mensaje leido se BORRA, como una captura. El
# aviso al final de cada respuesta es el del correo PROPIO (la identidad del
# handshake): quien lo ve puede leerlo y apagarlo. El de otros buzones no se
# nombra ni se cuenta ahi (v1.0.4-beta: seis mensajes ajenos dejaban la linea
# clavada ~40 llamadas); ese recuento vive en la ficha de delphi_workspace.
check('aviso del correo PROPIO al final de cualquier tool',
      mc.es(t, 'SN_MESSAGES_PENDING_FMT') and 'PENDING MESSAGES: 1 in your mailbox (messages-battery)' in t, t[-200:])
check('el aviso NO nombra el buzon de otro agente', 'dsh' not in t, t[-200:])
check('un .md suelto en la raiz ya no es correo de nadie',
      mc.ids(t).count(mc.id_de('SN_MESSAGES_PENDING_FMT')) == 1 and 'Aviso general' not in t, t[-200:])
w = json.loads(call('delphi_workspace', {}))
check('la ficha del servidor cuenta el correo de los buzones (no el de una carpeta que no es de un agente: E3 de '
      'la 1.35), sin decir de quien',
      w.get('server', {}).get('mailboxes') == 2 and 'dsh' not in json.dumps(w),
      json.dumps(w.get('server', {}))[:200])
t = call('delphi_messages', {"command": "check", "agent": "dsh"})
check('check lista sin consumir, solo su buzon',
      mc.es(t, 'SN_MESSAGES_CHECK_FMT') and 'Pending messages: 1' in t and 'Reconecta' in t and 'Aviso general' not in t, t)
check('check no borra', os.path.exists(os.path.join(MSG, 'dsh', '20260823-0100-deploy.md')))
t = call('delphi_messages', {"agent": "dsh"})
check('read entrega el suyo', 'MESSAGE 1/1' in t and 'Sigue con target=Deploy' in t
      and 'Aviso general' not in t and mc.es(t, 'SN_MESSAGES_DELIVERED'), t)
# (revisor de baterias, 18-oct-2026) "en ningun sitio" se mide en todo BASE
# (buzones, la casa del servidor, la papelera): solo se miraba si existia una
# carpeta _entregados, y una copia con otro nombre pasaba. Menos en logs\: el log
# del operador guarda cada respuesta entera, a proposito (Lsp.LogSink), y se escribe
# cada medio segundo: esto salia verde solo por mirar antes (roja una vez el
# 22-dic-2026, y siempre esperando 1,5 s, tambien en la 1.36.2)
def con_el_texto(raiz, texto):
    r = []
    for d, ds, fs in os.walk(raiz):
        if d == raiz:
            ds[:] = [x for x in ds if x.lower() != 'logs']
        for f in fs:
            try:
                if texto.encode('utf-8') in open(os.path.join(d, f), 'rb').read():
                    r.append(os.path.relpath(os.path.join(d, f), raiz))
            except OSError:
                pass
    return r
propio = con_el_texto(BASE, 'Para quien pregunta.')
check('control: el buscador encuentra un mensaje que sigue ahi (el propio, sin leer)',
      propio == [os.path.join(os.path.relpath(MSG, BASE), 'messages-battery', '20260823-0102-propio.md')], propio)
copias = con_el_texto(BASE, 'Sigue con target=Deploy')
check('leido = BORRADO, y no queda copia en ningun sitio',
      not os.path.exists(os.path.join(MSG, 'dsh', '20260823-0100-deploy.md')) and not copias, copias)
t = call('delphi_messages', {"agent": "dsh"})
check('segunda lectura: nada', mc.abre(t, 'SN_MESSAGES_NONE_FMT') and 'dsh' in t, t)
t = call('delphi_messages', {})
check('sin agent: la identidad del handshake lee SU buzon',
      'MESSAGE 1/1' in t and 'Correo propio' in t, t)
t = call('delphi_workspace', {})
check('leido: el aviso se apaga', not mc.es(t, 'SN_MESSAGES_PENDING_FMT') and
      mc.resultado(t) not in ('INTERNAL', 'NO_ANSWER'), t[-120:])
check('el .md de la raiz sigue ahi: ni se entrega ni se borra (es del operador)',
      os.path.exists(os.path.join(MSG, '20260823-0059-aviso.md')))
t = call('delphi_messages', {"command": "x"})
check('command invalido', mc.resultado(t) in ('INVALID_PARAM', 'NOT_FOUND') and mc.es(t, 'SR_MSGS_COMMAND_READ_CHECK'), t)
# the agent id is slugged like delphi_report: no path tricks
open(os.path.join(MSG, 'dsh', 'otro.md'), 'w', encoding='utf-8').write('# Otro\n\nhola\n')
t = call('delphi_messages', {"agent": "..\\dsh"})
check('agent se normaliza (sin ..)', 'MESSAGE 1/1' in t and 'hola' in t, t)
t = call('delphi_messages', {"command": "read", "agent": "dsh"})
check('tras leer, vacio', mc.abre(t, 'SN_MESSAGES_NONE_FMT'), t)

# Un buzon que es una UNION hacia una carpeta de FUERA (la victima): el buzon
# se lee por la puerta de leer, con la casa como lugar y por la ruta REAL, asi
# que lo de detras ni se entrega ni se BORRA. Hasta 22c83e1 se leia por su
# cuenta: check lo listaba y read lo entregaba y lo borraba - un borrado fuera
# de las raices por un enlace (bloque de las puertas de la 1.18.0).
VICTIMA = mc.carpeta('messages-victima')
SECRETO = os.path.join(VICTIMA, '20260823-0200-secreto.md')
open(SECRETO, 'w', encoding='utf-8').write('# Secreto de fuera\n\nno sale.\n')
union = os.path.join(MSG, 'union')
check('la union del buzon se planta', mc.junction(union, VICTIMA), union)
try:
    t = call('delphi_messages', {"command": "check", "agent": "union"})
    check('check de un buzon que es una union: GUARD-034 y nada de lo de detras',
          mc.rechazado(t) and mc.es(t, 'SR_GUARD_FUERA_DE_LUGARES_FMT') and 'Secreto' not in t, t[:300])
    t = call('delphi_messages', {"agent": "union"})
    check('read de un buzon que es una union: GUARD-034, ni se entrega ni se borra',
          mc.rechazado(t) and mc.es(t, 'SR_GUARD_FUERA_DE_LUGARES_FMT') and 'no sale' not in t
          and os.path.exists(SECRETO), t[:300])
finally:
    mc.borra(union)  # la union como union: lo de detras no se toca
    mc.borra(VICTIMA)

srv.cierra()
mc.fin('messages battery')
