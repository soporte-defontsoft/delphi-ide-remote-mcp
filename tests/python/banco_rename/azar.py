# -*- coding: utf-8 -*-
"""Renombra DE VERDAD simbolos AL AZAR de un proyecto real, deja que el servidor lo compile antes y despues, y restaura los
ficheros. No es una bateria (tarda, y pide un proyecto): se pasa a mano antes de una candidata. Las baterias y el banco miden
formas que alguien penso; el 26-dic-2026, con la regresion entera en verde, 100 renombrados asi sobre el propio servidor
encontraron tres huecos que ninguna veia (test_rename_revisores_138, N19 y N20; E5).

Lo que hay que mirar: "aplicado DICHO" y "aplicado SIN COMPROBAR", uno a uno, y por que se niega lo que se niega. Aplicado y
roto sin decirlo tiene que ser CERO: el servidor compila despues, y lo que el diga de nuevo sale en compilerFindings.

NUNCA sobre el arbol en que se trabaja: CARPETA es una copia (un worktree aparte), y se escribe en ella.

Uso:  python tests/python/banco_rename/azar.py EXE CARPETA [N] [SEMILLA] [repetidos]
      repetidos: solo nombres que salen en cuatro unidades o mas y que no son una cadena entera (los dificiles)
"""
import collections
import json
import os
import random
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import mcp_cliente as mc

CLASES = {5: 'clase', 6: 'metodo', 7: 'propiedad', 8: 'campo', 9: 'constructor', 10: 'enum', 11: 'interfaz', 12: 'funcion',
          13: 'variable', 14: 'constante', 23: 'tipo'}
SE_RESTAURAN = ('.pas', '.dpr', '.dpk', '.inc', '.dfm', '.fmx', '.dproj')
UNIDADES = 26  # de cuantas unidades se sacan los simbolos


def lee(ruta):
    with open(ruta, 'rb') as f:
        return f.read()


def simbolos(nodos, seccion, unidad, vale):
    """(clase y seccion, unidad, linea, columna, nombre, texto) de lo que declara el arbol de delphi_symbols."""
    for n in nodos or []:
        k = n.get('kind')
        if k == 2:
            yield from simbolos(n.get('children'), n.get('ident', seccion), unidad, vale)
            continue
        if k not in CLASES:
            continue
        nombre = (n.get('ident') or '').split('.')[-1].split('<')[0]
        l, c = n['range']['start']['line'], n['range']['start']['character']
        texto = unidad[1][l] if l < len(unidad[1]) else ''
        i = texto.find(nombre, c if c < len(texto) else 0)
        i = texto.find(nombre) if i < 0 else i
        # (la cabecera de la implementacion de un metodo, no: ya sale por su declaracion)
        if nombre and i >= 0 and vale(nombre) and not (seccion.startswith('imple') and k == 6):
            yield (CLASES[k], seccion[:5]), unidad[0], l, i, nombre, texto.strip()[:70]
        yield from simbolos(n.get('children'), seccion, unidad, vale)


def arbol(s, ruta):
    r = s.call('delphi_symbols', {'path': ruta, 'mode': 'full'}, 200) or ''
    try:
        j = json.JSONDecoder(strict=False).raw_decode(r[r.index('['):])[0]
        return j if isinstance(j, list) else []
    except ValueError:
        return []


def main():
    exe, carpeta = sys.argv[1], os.path.abspath(sys.argv[2])
    cuantos = int(sys.argv[3]) if len(sys.argv) > 3 else 50
    semilla = int(sys.argv[4]) if len(sys.argv) > 4 else 1
    base = mc.carpeta('azar')
    s = mc.Stdio(mc.copia_exe(os.path.join(base, 'srv'), exe),
                 mc.entorno({'DELPHI_MCP_ROOTS': carpeta, 'LOCALAPPDATA': os.path.join(base, 'casa')}), nombre='azar', t=400)
    foto = {}
    for a, _, fs in os.walk(carpeta):
        if '__delphi' not in a:
            foto.update({os.path.join(a, f): lee(os.path.join(a, f)) for f in fs if f.lower().endswith(SE_RESTAURAN)})
    unidades = sorted(p for p in foto if p.lower().endswith('.pas'))
    vale = lambda nombre: True
    if 'repetidos' in sys.argv[5:]:
        en, cadenas = collections.Counter(), set()
        for p in unidades:
            t = foto[p].decode('utf-8-sig', 'replace').lower()
            en.update(set(re.findall(r'[a-z_]\w+', t)))
            cadenas.update(w for c in re.findall(r"'([\w.;, ]+)'", t) for w in re.split(r'[.;, ]+', c))
        vale = lambda nombre: en[nombre.lower()] >= 4 and nombre.lower() not in cadenas
    random.seed(semilla)
    random.shuffle(unidades)
    por_clase = collections.defaultdict(list)
    for p in unidades[:UNIDADES]:
        for clase, *resto in simbolos(arbol(s, p), '', (p, foto[p].decode('utf-8-sig', 'replace').split('\n')), vale):
            por_clase[clase].append(resto)
    print({k: len(v) for k, v in por_clase.items()}, flush=True)
    cuenta, clases = collections.Counter(), sorted(por_clase)
    try:
        for k in range(cuantos if clases else 0):
            clase = clases[k % len(clases)]
            p, l, c, nombre, texto = random.choice(por_clase[clase])
            t0 = time.time()
            r = s.call('delphi_rename_symbol', {'path': p, 'line': l, 'character': c, 'newname': 'Zq' + nombre, 'mode': 'apply'}, 400) or ''
            j = mc.como_json(r)
            dicho = j.get('compilerFindings') or []
            if j.get('applied'):
                que = 'aplicado' + ('' if j.get('compilerChecked') else ' SIN COMPROBAR') + (' DICHO' if dicho else '')
            else:
                que = 'negado ' + (','.join(sorted({b.split(' ')[0].strip('[]') for b in j.get('blockers', [])})) or r[:14])
            cuenta[que] += 1
            print('%-10s %-6s %-26s %s:%d  cambios %s  %.0f s | %s | %s' % (clase[0], clase[1], nombre[:26], os.path.basename(p), l + 1,
                  j.get('changesCount'), time.time() - t0, que, texto), flush=True)
            if dicho:
                print('      ', json.dumps(dicho, ensure_ascii=False)[:700], flush=True)
            if not j.get('applied'):
                for campo in ('unverified', 'lookalikes'):
                    if j.get(campo):
                        print('      ', campo, json.dumps(j[campo], ensure_ascii=False)[:500], flush=True)
            for f, b in foto.items():
                if lee(f) != b:
                    with open(f, 'wb') as g:
                        g.write(b)
    finally:
        s.cierra()
    print(dict(cuenta))


if __name__ == '__main__':
    main()
