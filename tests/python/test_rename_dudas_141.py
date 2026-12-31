# -*- coding: utf-8 -*-
r"""1.41: tres dudas del renombrado que se negaban, o que no se decian.

  B1 Un texto del programa igual que el nombre (un boton que dice Guardar y un metodo Guardar) negaba el rename entero
     (RENAME-020). Nadie sabe decir si ese texto se busca al ejecutar: se renombra el codigo, el texto se queda, y se dice
     cual es, con su linea, para mirarlo (RENAME-051). Hubo quien cambio el texto del boton para poder pasar.
  B2 Tras renombrar en un proyecto que NO compilaba nunca se decia si despues compila: es la salida que manda RENAME-043
     (cambiar lo que falta, o renombrar de vuelta).
  B3 El nombre nuevo ya escrito en las llamadas, sin que nadie lo declare (quien cambia antes los usos), se negaba diciendo
     que "resuelven a otra unidad" (RENAME-023), y no resolvian a nada.

  D1 B1, preview: aplicable, con el texto y su linea, y sin contarlo otra vez entre las menciones
  D2 B1, apply: el codigo cambia, el texto se queda, y el aviso va en la respuesta
  D3 B2: un rename que no arregla el proyecto roto: RENAME-053, con el error
  D4 B3 y B2: las llamadas ya escritas con el nombre nuevo: RENAME-054, aplicado, y RENAME-052 (ya compila)
  D5 control: una llamada que SI va a otra unidad se sigue negando (RENAME-023), y no se escribe nada
  D6 (guarda) ...tambien si delante, en el mismo fichero, hay otra en un {$IFDEF} apagado
  D7 mas de veinticinco textos iguales que el nombre: los que no caben se cuentan, y se dice como verlos

Rojo contra la 1.40.0: D1, D2, D3, D4, D7.

Uso:  python tests/python/test_rename_dudas_141.py [exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('rename_dudas_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='rename-dudas-141', t=300)
PROY = os.path.join(JAIL, 'App.dproj')
UA = """unit UA;

interface

procedure Guardar;

implementation

procedure Guardar;
begin
  Writeln('Guardar');
end;

end.
"""
UB = """unit UB;

interface

procedure Llama;

implementation

uses %s;

procedure Llama;
begin
  %s;
end;

end.
"""
UC = """unit UC;

interface

procedure Salvar;

implementation

procedure Salvar;
begin
end;

end.
"""


def fuente(n):
    return os.path.join(JAIL, n + '.pas')


def escribe(n, texto):
    open(fuente(n), 'w', encoding='utf-8-sig', newline='\r\n').write(texto)


def renombra(nuevo, modo='apply'):
    """La respuesta, con el motor ya despierto. El procedimiento de UA esta en su linea 5."""
    r = ''
    for _ in range(60):
        r = s.call('delphi_rename_symbol', {'path': fuente('UA'), 'line': 4, 'character': 12, 'newname': nuevo, 'mode': modo}, 300)
        if not mc.es(r, 'SR_LSP_WARMING'):
            break
    j = mc.como_json(r) or {}
    return j, ' '.join(j.get('warnings') or []), ' '.join(j.get('blockers') or [])


try:
    r = s.call('delphi_create', {'kind': 'project-console', 'name': 'App', 'dir': JAIL})
    check('fixture: el proyecto nace', not mc.fallo(r) and os.path.isfile(PROY), r[:300])
    escribe('UA', UA)
    escribe('UB', UB % ('UA', 'Guardar'))
    escribe('UC', UC)
    r = s.call('delphi_config', {'command': 'add-unit', 'project': PROY, 'paths': [fuente('UA'), fuente('UB'), fuente('UC')]})
    check('fixture: sus tres unidades', not mc.fallo(r), r[:300])

    j, avisos, niega = renombra('GuardarTodo', 'preview')
    check('D1 un texto igual que el nombre, preview: aplicable, con RENAME-051, su linea y el texto, y sin contarlo entre las menciones',
          j.get('applicable') is True and mc.es(avisos, 'SN_RENAME_STRINGS_FMT') and "UA.pas:11 Writeln('Guardar');" in avisos and
          not mc.es(avisos, 'SN_RENAME_MENTIONS_FMT'), (niega[:300], avisos[:600]))
    j, avisos, niega = renombra('GuardarTodo')
    check('D2 ...y apply: el codigo cambia en las dos unidades, el texto se queda y el aviso va en la respuesta',
          j.get('applied') is True and mc.lee(fuente('UA')).count('procedure GuardarTodo;') == 2 and "Writeln('Guardar');" in mc.lee(fuente('UA'))
          and '  GuardarTodo;' in mc.lee(fuente('UB')) and mc.es(avisos, 'SN_RENAME_STRINGS_FMT'), (niega[:300], avisos[:600]))

    escribe('UB', UB % ('UA', 'Salvar'))
    j, avisos, niega = renombra('Otra')
    check('D3 en un proyecto que no compilaba, uno que no lo arregla: aplicado, y RENAME-053 dice que sigue sin compilar y por que',
          j.get('applied') is True and mc.es(avisos, 'SN_RENAME_SIGUE_SIN_COMPILAR_FMT') and 'UB.pas(13) E2003' in avisos.split('RENAME-053')[-1],
          (niega[:300], avisos[:700]))
    j, avisos, niega = renombra('Salvar')
    check('D4 las llamadas ya escritas con el nombre nuevo, que nadie declara: aplicado, RENAME-054, y RENAME-052 dice que ya compila',
          j.get('applied') is True and mc.es(avisos, 'SN_RENAME_YA_LO_LLAMAN_FMT') and mc.es(avisos, 'SN_RENAME_YA_COMPILA_FMT'),
          (niega[:500], avisos[:700]))
    r = s.call('delphi_build', {'project': PROY}, 300)
    check('D4 ...y es verdad: compila', (mc.como_json(r) or {}).get('success') is True, r[:400])

    escribe('UA', UA)
    escribe('UB', UB % ('UC, UA', 'Salvar'))
    antes = mc.bytes_de(fuente('UA'))
    j, avisos, niega = renombra('Salvar')
    check('D5 control: una llamada que va a OTRA unidad, y que la renombrada se llevaria: RENAME-023, y nada escrito',
          j.get('applied') is False and mc.es(niega, 'SR_RENAME_CAMBIA_DESTINO_FMT') and mc.bytes_de(fuente('UA')) == antes,
          (niega[:400], avisos[:300]))
    escribe('UB', (UB % ('UC, UA', 'Salvar')).replace('  Salvar;', '{$IFDEF VIEJO}\n  Salvar;\n{$ENDIF}\n  Salvar;'))
    j, avisos, niega = renombra('Salvar')
    check('D6 ...y si delante hay otra en un {$IFDEF} apagado, que no va a ninguna, tambien: RENAME-023, y nada escrito',
          j.get('applied') is False and mc.es(niega, 'SR_RENAME_CAMBIA_DESTINO_FMT') and mc.bytes_de(fuente('UA')) == antes,
          (niega[:400], avisos[:300]))

    escribe('UB', (UB % ('UA', 'Guardar')).replace('  Guardar;', "  Guardar;\n" + "  Writeln('Guardar');\n" * 30))
    j, avisos, niega = renombra('GuardarTodo', 'preview')
    check('D7 treinta y un textos iguales: aplicable, veinticinco con su linea, y los seis que faltan, contados',
          j.get('applicable') is True and avisos.count(".pas:") == 25 and
          ' (and 6' + mc.trozo_de_formato('SF_RENAME_CADENAS_DE_MAS_FMT', 1) in avisos, (niega[:200], avisos[-500:]))
finally:
    s.cierra()
mc.fin('rename, sus dudas 1.41')
