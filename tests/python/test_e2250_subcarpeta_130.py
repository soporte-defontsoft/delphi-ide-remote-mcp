# -*- coding: utf-8 -*-
"""1.30, E2250 caso A (medido con el motor solo el 30-nov-2026): delphi_diagnostics de una unidad de DEBAJO de la
carpeta de su proyecto (Sub\\UTrabajoSub.pas) que usa otra que el .dpr nombra con su ruta (UProvSub in
'Sub2\\UProvSub.pas'), con una copia VIEJA de esa unidad junto al proyecto o junto a la propia unidad.

El lint de una unidad de debajo va con ajustes sinteticos (V61 de la 1.25: con los del proyecto el motor no publica
sus avisos ni sus pistas), y su "project" no existe: el motor no tiene el mapa in '...' del .dpr, la copia vieja
gana y salen errores que el build no da (E2003 'Nuevo'). El motor con los ajustes REALES aplica el mapa y publica los
errores de esa unidad. Desde la 1.30 los errores salen de ese (uno por subcarpeta) y los avisos y las pistas, del
sintetico, como antes.

  A1 la copia vieja junto al proyecto: 0 errores (ROJO contra la 1.29.3: E2003)
  A2 la copia vieja junto a la propia unidad (Sub\\): 0 errores (ROJO antes)
  Lo que ya funcionaba:
  C1 sin copia vieja: 0 errores, y su W1036 y su H2077 siguen saliendo (del sintetico), con "project"
  C2 un error de verdad en la unidad de debajo: se dice (E2003 'NoExiste')
  C3 la unidad de la raiz que usa la misma (URaizUsaSub), con la copia vieja junto al proyecto: 0 errores
  C4 la unidad usada se rompe en su interface: la primera vez, la de debajo Y la de la raiz traen su E2250,
     en el orden que sea (F4 de la medida: compartiendo motor, la segunda daba 0 - por eso se retiro el 26-nov)
  C5 nada nuestro en la carpeta de la unidad ni en la respuesta, y la carpeta se borra despues

Uso:  python tests/python/test_e2250_subcarpeta_130.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('e2250_subcarpeta_130')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))

DPR = ("program {n};\r\n\r\n{{$APPTYPE CONSOLE}}\r\n\r\n{{$R *.res}}\r\n\r\nuses\r\n  System.SysUtils,\r\n"
       "  UProvSub in 'Sub2\\UProvSub.pas',\r\n  UTrabajoSub in 'Sub\\UTrabajoSub.pas',\r\n"
       "  URaizUsaSub in 'URaizUsaSub.pas';\r\n\r\nbegin\r\n  Writeln('E2250');\r\nend.\r\n")
PROV = ("unit UProvSub;\r\n\r\ninterface\r\n\r\nfunction Viejo: Integer;\r\nfunction Nuevo: Integer;\r\n\r\n"
        "implementation\r\n\r\nfunction Viejo: Integer;\r\nbegin\r\n  Result := 1;\r\nend;\r\n\r\n"
        "function Nuevo: Integer;\r\nbegin\r\n  Result := 2;\r\nend;\r\n\r\nend.\r\n")
# la copia VIEJA: sin Nuevo
SOMBRA = ("unit UProvSub;\r\n\r\ninterface\r\n\r\nfunction Viejo: Integer;\r\n\r\nimplementation\r\n\r\n"
          "function Viejo: Integer;\r\nbegin\r\n  Result := 1;\r\nend;\r\n\r\nend.\r\n")


def usa(nombre, extra=''):
    """Una unidad que usa Nuevo de UProvSub, con un W1036 (Sobra sin valor) y un H2077 (Result2 que nadie lee), y
    tambien desde dos metodos anonimos (TThread.ForceQueue, TTask.Run): con la usada rota en su interface es ahi
    donde el motor da E2250 (1.29.4); una llamada directa no da nada."""
    return ("unit %s;\r\n\r\ninterface\r\n\r\nfunction Prueba: Integer;\r\nprocedure Trabaja;\r\n\r\nimplementation\r\n\r\n"
            "uses\r\n  System.Classes, System.Threading, UProvSub;\r\n\r\nvar\r\n  GContador: Integer;\r\n\r\n"
            "function Prueba: Integer;\r\nvar\r\n  Result2: Integer;\r\n  Sobra: Integer;\r\n"
            "begin\r\n  Result2 := 7;\r\n  Result := Nuevo + Sobra%s;\r\nend;\r\n\r\n"
            "procedure Trabaja;\r\nbegin\r\n  TThread.ForceQueue(nil,\r\n    procedure\r\n    begin\r\n      GContador := Nuevo;\r\n"
            "    end);\r\n  TTask.Run(\r\n    procedure\r\n    begin\r\n      GContador := Nuevo * 2;\r\n    end);\r\nend;\r\n\r\n"
            "end.\r\n" % (nombre, extra))


def escribe(ruta, texto):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'w', encoding='utf-8', newline='') as f:
        f.write(texto)


def proyecto(srv, nombre, sombra=''):
    """El proyecto de la medida, escrito a mano (delphi_create registraria las carpetas en el search path y el
    sintetico las encontraria sin el mapa). sombra: '' | 'proyecto' | 'unidad'."""
    d = os.path.join(JAIL, nombre)
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': d}, t=120)
    check('preparacion %s: el proyecto' % nombre, not mc.fallo(r), r[:200])
    escribe(os.path.join(d, nombre + '.dpr'), DPR.format(n=nombre))
    escribe(os.path.join(d, 'Sub2', 'UProvSub.pas'), PROV)
    escribe(os.path.join(d, 'Sub', 'UTrabajoSub.pas'), usa('UTrabajoSub'))
    escribe(os.path.join(d, 'URaizUsaSub.pas'), usa('URaizUsaSub'))
    if sombra == 'proyecto':
        escribe(os.path.join(d, 'UProvSub.pas'), SOMBRA)
    elif sombra == 'unidad':
        escribe(os.path.join(d, 'Sub', 'UProvSub.pas'), SOMBRA)
    dproj = open(os.path.join(d, nombre + '.dproj'), encoding='utf-8-sig').read()
    check('preparacion %s: ni Sub ni Sub2 en el .dproj (solo el mapa del .dpr las encuentra)' % nombre,
          '\\Sub' not in dproj and 'Sub\\' not in dproj and 'Sub2' not in dproj and ';Sub' not in dproj and
          '>Sub' not in dproj)
    return d


def diagnostics(srv, pas):
    """Un lint lento contesta "en curso": la misma llamada lo recoge."""
    for _ in range(8):
        r = srv.call('delphi_diagnostics', {'path': pas}, t=240)
        if '"in-progress"' not in r and 'in progress' not in r:
            break
    return r, (mc.como_json(r) or {})


def codigos(j):
    return [d.get('code') for d in j.get('diagnostics', []) if d.get('severity') == 1]


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='e2250-subcarpeta', t=400)
try:
    limpio = proyecto(srv, 'PLimpio')
    junto = proyecto(srv, 'PJunto', 'proyecto')
    en_sub = proyecto(srv, 'PDentro', 'unidad')

    r, j = diagnostics(srv, os.path.join(junto, 'Sub', 'UTrabajoSub.pas'))
    check('A1 la copia vieja junto al proyecto: 0 errores (ROJO antes: E2003 Nuevo)',
          j.get('errors') == 0 and 'E2003' not in r, (j.get('errors'), codigos(j), r[:300]))
    r, j = diagnostics(srv, os.path.join(en_sub, 'Sub', 'UTrabajoSub.pas'))
    check('A2 la copia vieja junto a la propia unidad: 0 errores (ROJO antes)',
          j.get('errors') == 0 and 'E2003' not in r, (j.get('errors'), codigos(j), r[:300]))

    r, j = diagnostics(srv, os.path.join(limpio, 'Sub', 'UTrabajoSub.pas'))
    check('C1 sin copia vieja: 0 errores, su W1036 y su H2077 (del sintetico) y el proyecto de verdad',
          j.get('errors') == 0 and 'W1036' in r and 'H2077' in r and 'PLimpio.dproj' in j.get('project', ''),
          (j.get('errors'), j.get('warnings'), j.get('hints'), j.get('project'), r[:300]))

    escribe(os.path.join(limpio, 'Sub', 'UTrabajoSub.pas'), usa('UTrabajoSub', ' + NoExiste'))
    r, j = diagnostics(srv, os.path.join(limpio, 'Sub', 'UTrabajoSub.pas'))
    check('C2 un error de verdad en la unidad de debajo: se dice (E2003)',
          j.get('errors', 0) >= 1 and 'E2003' in codigos(j) and 'NoExiste' in r, (codigos(j), r[:400]))
    escribe(os.path.join(limpio, 'Sub', 'UTrabajoSub.pas'), usa('UTrabajoSub'))

    r, j = diagnostics(srv, os.path.join(junto, 'URaizUsaSub.pas'))
    check('C3 la unidad de la raiz, con la copia vieja junto al proyecto: 0 errores',
          j.get('errors') == 0, (codigos(j), r[:300]))

    # C4: la usada se rompe en su interface, con los motores de PLimpio ya calientes (C1, C2)
    escribe(os.path.join(limpio, 'Sub2', 'UProvSub.pas'),
            PROV.replace('function Nuevo: Integer;\r\n\r\nimplementation',
                         'function Nuevo: Integer;\r\nfunction Rota: TTipoQueNoExiste;\r\n\r\nimplementation', 1))
    r1, j1 = diagnostics(srv, os.path.join(limpio, 'Sub', 'UTrabajoSub.pas'))
    r2, j2 = diagnostics(srv, os.path.join(limpio, 'URaizUsaSub.pas'))
    check('C4 la usada rota: la de debajo Y la de la raiz traen su E2250 la primera vez (motores aparte)',
          'E2250' in codigos(j1) and 'E2250' in codigos(j2), (codigos(j1), codigos(j2), r1[:200], r2[:200]))

    sub = os.path.join(en_sub, 'Sub')
    check('C5 nada nuestro en la carpeta de la unidad, ni __delphi-lint en las respuestas',
          sorted(os.listdir(sub)) == ['UProvSub.pas', 'UTrabajoSub.pas'] and mc.PROYECTO_DE_LINT not in r + r1 + r2,
          os.listdir(sub))
    t = srv.call('delphi_delete', {'path': sub}, t=120)
    check('C5 ...y la carpeta se borra despues de los dos lints (ningun motor se queda con ella)',
          not mc.fallo(t) and not os.path.exists(sub), t[:300])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('E2250 caso A: los errores de una unidad de debajo, con los ajustes reales 1.30')
