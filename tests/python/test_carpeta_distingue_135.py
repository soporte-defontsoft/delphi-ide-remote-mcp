# -*- coding: utf-8 -*-
"""W18 de la 1.35 (W9, decision de David el 18-dic-2026: "la a"): la jaula NIEGA dentro de las raices las
carpetas que distinguen mayusculas (NTFS por carpeta: `fsutil file setCaseSensitiveInfo`, sin administrador
en una carpeta propia, o las que crea WSL). Dentro de una, dos nombres pueden diferir solo en mayusculas, y
el servidor compara las rutas sin ellas (sus listas, sus claves, la papelera): no se lee ni se escribe ahi.
El juez es Windows (Lsp.Rutas.MayusculasDeCarpeta, el de W3a, solo cuando Windows lo DICE: una carpeta sin
permiso tiene su causa, GUARD-040).

Dos puertas, porque son dos caminos: lo que NOMBRA el agente (la jaula, JaulaDecide: cada carpeta de la raiz
a la ruta) y lo que RECORRE el servidor (EL enumerador de un nivel, EntradasConDatos: los recorredores entran
en las carpetas sin preguntar a la jaula).

  D1  delphi_read de un fichero de una carpeta que distingue: GUARD-049 (ROJO contra b3855afd: lo leia)
  D2  delphi_textedit create dentro: GUARD-049, y no se crea nada
  D3  una carpeta hija de la que distingue (hereda la marca al nacer): igual
  D4  delphi_search sobre la raiz: no lee dentro (GUARD-049; ROJO: encontraba el texto de dentro)
  D5  delphi_list recursivo de la raiz: no lista lo de dentro (ROJO: lo listaba)
  D6  delphi_delete de la carpeta: negado, y la carpeta y lo suyo siguen ahi
  D7  control: la carpeta de al lado, que no distingue, se lee, se escribe y se lista
  D8  control: delphi_workspace contesta
  D9  delphi_build de un proyecto con una subcarpeta que distingue: lo niega (GUARD-049) sin compilar. La
      puerta del build recorre el arbol del proyecto para juzgar sus enlaces; lo que el recorrido no pudo
      revisar no se compila, porque dcc si lo lee (ROJO contra b3855afd: compilaba)

Uso:  python tests/python/test_carpeta_distingue_135.py [exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('carpeta_distingue_135')
JAIL = os.path.join(BASE, 'jail')
NORMAL = os.path.join(JAIL, 'normal')
CS = os.path.join(JAIL, 'distingue')
os.makedirs(NORMAL)
os.makedirs(CS)
MARCA = 'TextoDeDentroW18'
open(os.path.join(NORMAL, 'Fuera.pas'), 'w', encoding='utf-8').write('unit Fuera;\n// %s fuera\nend.\n' % MARCA)

# VACIA: con algo dentro fsutil no la marca y sale con 0 igual (medido el 18-dic-2026, la primera version de
# esta bateria); la marca se lee de vuelta de Windows (mc.distingue_mayusculas)
check('(preparacion) la carpeta distingue mayusculas, leido de Windows (fsutil, sin administrador)',
      mc.distingue_mayusculas(CS), CS)
open(os.path.join(CS, 'Dentro.pas'), 'w', encoding='utf-8').write('unit Dentro;\n// %s dentro\nend.\n' % MARCA)
HIJA = os.path.join(CS, 'hija')
PROY = os.path.join(NORMAL, 'Proy')
PROY_CS = os.path.join(PROY, 'cs')
os.makedirs(HIJA)    # nace distinguiendo, como su madre
check('(preparacion) ...y su hija nace distinguiendo', mc.carpeta_distingue(HIJA), HIJA)
open(os.path.join(HIJA, 'Nieta.pas'), 'w', encoding='utf-8').write('unit Nieta;\nend.\n')
# ...y siete mas, hermanas, para la nota de las que un recorrido salto: nombra cinco y CUENTA las demas
MUCHAS = os.path.join(JAIL, 'muchas')
for k in range(7):
    os.makedirs(os.path.join(MUCHAS, 'c%d' % k))
check('(preparacion) siete carpetas mas que distinguen',
      all(mc.distingue_mayusculas(os.path.join(MUCHAS, 'c%d' % k)) for k in range(7)), MUCHAS)

EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='distingue')
call = srv.call
try:
    r = call('delphi_read', {'path': os.path.join(CS, 'Dentro.pas')})
    check('D1 leer un fichero de una carpeta que distingue: GUARD-049 (ROJO contra b3855afd: lo leia)',
          mc.rechazado(r) and mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') and MARCA not in r, r[:300])
    r = call('delphi_textedit', {'path': os.path.join(CS, 'Nuevo.txt'), 'create': True, 'content': 'x'})
    check('D2 crear dentro: GUARD-049, y no se crea nada',
          mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') and not os.path.exists(os.path.join(CS, 'Nuevo.txt')),
          r[:300])
    r = call('delphi_read', {'path': os.path.join(HIJA, 'Nieta.pas')})
    check('D3 una hija de la que distingue (nacio distinguiendo): GUARD-049',
          mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT'), r[:300])
    r = call('delphi_search', {'root': JAIL, 'query': MARCA})
    # (la nota de saltadas lleva el id de la negativa como TEXTO, no como etiqueta: un exito no abre con
    # un DENIED; ronda 3 de revisores de la 1.35)
    nota = (mc.como_json(r) or {}).get('skippedNote', '')
    check('D4 buscar sobre la raiz no lee dentro: lo dice (la nota con GUARD-049) y no trae su texto (ROJO: lo '
          'encontraba)', mc.es(nota, 'SN_RECORRIDO_CARPETAS_SALTADAS_FMT')
          and mc.id_de('SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') in nota
          and 'Dentro.pas' not in r and MARCA + ' dentro' not in r, r[:400])
    r = call('delphi_search', {'root': MUCHAS, 'query': MARCA})
    nota = (mc.como_json(r) or {}).get('skippedNote', '')
    check('D4b siete saltadas: la nota nombra cinco y cuenta las otras dos (ROJO en la r14: "7 folder(s)" y cinco nombres, sin mas)',
          mc.es(nota, 'SN_RECORRIDO_CARPETAS_SALTADAS_FMT') and nota.count(mc.id_de('SR_GUARD_DISTINGUE_MAYUSCULAS_FMT')) == 5
          and mc.trozo_de_formato('SF_FILE_Y_MAS_FMT', 0, 2) in nota, nota[:700])
    # (delphi_list baja siempre: un 'recursive' es SYS-015, y con el este check pasaba por el error - medido
    # en la primera version, verde tambien contra b3855afd). Un listado de verdad: o lo niega nombrando la
    # carpeta (GUARD-049) o lista la de al lado; y nada de dentro
    r = call('delphi_list', {'path': JAIL})
    check('D5 listar la raiz no entra (ROJO: listaba Dentro.pas)',
          not mc.es(r, 'SR_SYS_UNKNOWN_PARAM_FMT') and (mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') or 'Fuera.pas' in r)
          and 'Dentro.pas' not in r and 'Nieta.pas' not in r, r[:400])
    r = call('delphi_delete', {'path': CS})
    check('D6 borrar la carpeta: negado, y ella y lo suyo siguen ahi',
          mc.abre(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') and os.path.isfile(os.path.join(CS, 'Dentro.pas')) and
          os.path.isfile(os.path.join(HIJA, 'Nieta.pas')), r[:300])
    r = call('delphi_read', {'path': os.path.join(NORMAL, 'Fuera.pas')})
    check('D7 control: la de al lado se lee', MARCA in r and not mc.fallo(r), r[:200])
    r = call('delphi_textedit', {'path': os.path.join(NORMAL, 'Nuevo.txt'), 'create': True, 'content': 'x'})
    check('D7 control: ...y se escribe', os.path.isfile(os.path.join(NORMAL, 'Nuevo.txt')), r[:200])
    r = call('delphi_list', {'path': NORMAL})
    check('D7 control: ...y se lista', 'Fuera.pas' in r, r[:200])
    r = call('delphi_workspace', {})
    check('D8 control: delphi_workspace contesta', isinstance(mc.como_json(r).get('roots'), list), r[:200])
    r = call('delphi_create', {'kind': 'project-console', 'name': 'Proy', 'dir': PROY})
    os.makedirs(PROY_CS)
    check('D9 (preparacion) el proyecto nace, con una subcarpeta que distingue',
          os.path.isfile(os.path.join(PROY, 'Proy.dproj')) and mc.distingue_mayusculas(PROY_CS), r[:200])
    r = call('delphi_build', {'project': os.path.join(PROY, 'Proy.dproj'), 'platform': 'Win64'}, t=300)
    check('D9 el build la niega (GUARD-049) y no compila (ROJO contra b3855afd: compilaba)',
          mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') and
          not os.path.isfile(os.path.join(PROY, 'Win64', 'Debug', 'Proy.exe')), r[:300])
finally:
    srv.mata()
    # se quita la marca antes de borrar (la hija primero: nacio con ella)
    mc.distingue_mayusculas(HIJA, False)
    mc.distingue_mayusculas(CS, False)
    if os.path.isdir(PROY_CS):
        mc.distingue_mayusculas(PROY_CS, False)
mc.borra(BASE)
mc.fin('carpetas que distinguen mayusculas dentro de las raices (W18 de la 1.35)')
