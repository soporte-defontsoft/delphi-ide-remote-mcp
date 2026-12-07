"""Guardas de los lectores auditados: victima fuera, respuestas y bytes."""
import os
import mcp_cliente as mc
from mcp_cliente import check
BASE = mc.carpeta('jaula-lectores-guardas')
MINE, OUT = [os.path.join(BASE, n) for n in ('mio', 'victima')]
os.makedirs(MINE)
os.makedirs(OUT)
FILES = {
    'JaulaVictima.pas': "unit JaulaVictima;\ninterface\nimplementation\nStyleLookup := 'JaulaVictimaLookup';\nend.\n",
    'JaulaVictima.fmx': "object JaulaVictima: TForm\n StyleLookup = 'JaulaVictimaLookup'\nend\n",
    'copia.txt': 'privado',
    # la marca de dueno por SU nombrador (era '.by' a mano: si cambiaba la
    # extension, el cruce no se probaba y la ausencia pasaba; revisor de
    # baterias, 18-oct-2026)
    mc.marca_dueno('copia.txt'): 'JaulaVictimaDueno',
}
for n, t in FILES.items():
    open(os.path.join(OUT, n), 'w').write(t)
before = {n: open(os.path.join(OUT, n), 'rb').read() for n in FILES}
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': MINE}), nombre='jaula-lectores-guardas')
LINK = os.path.join(MINE, 'enlace')
check('fixture junction a victima de fuera', mc.junction(LINK, OUT))
try:
    STYLE = os.path.join(MINE, 'Local.style')
    open(STYLE, 'w').write("object Local: TLayout\n StyleName = 'local'\nend\n")
    # (revisor de baterias de la 1.27) el control: un form de DENTRO con un lookup que el estilo no tiene SI
    # sale en lookupsWithoutStyle; sin el, "no muestra nombres de fuera" pasaba con un lint que no miraba nada
    open(os.path.join(MINE, 'ULocalGuarda.fmx'), 'w', encoding='utf-8-sig', newline='').write(
        "object F: TForm\r\n  object B: TButton\r\n    StyleLookup = 'LocalGuardaLookup'\r\n  end\r\nend\r\n")
    r = srv.call('delphi_styles', {'command': 'lint', 'path': STYLE, 'project': MINE})
    check('Styles: filtro previo no muestra nombres de fuera, y si los de dentro', not mc.fallo(r) and
          not mc.sin_respuesta(r) and 'JaulaVictima' not in r and
          'LocalGuardaLookup' in str(mc.como_json(r).get('lookupsWithoutStyle')), r)
    DELETE = os.path.join(MINE, 'borrar')
    os.makedirs(DELETE)
    DLINK = os.path.join(DELETE, 'enlace')
    check('fixture junction en carpeta por borrar', mc.junction(DLINK, OUT))
    # un proyecto que LISTA la unit de detras del enlace: lo unico que nombra
    # algo de dentro al borrar es la nota de proyectos, y sin el la ausencia no
    # podia fallar; y el borrado OCURRE (revisor de baterias, 18-oct-2026)
    PDPR = os.path.join(MINE, 'P.dpr')
    open(PDPR, 'w').write("program P;\nuses\n  JaulaVictima in 'borrar\\enlace\\JaulaVictima.pas';\nbegin\nend.\n")
    _pdpr = open(PDPR, 'rb').read()
    try:
        r = srv.call('delphi_delete', {'path': DELETE})
        check('delete carpeta no muestra nombres de fuera, y borra (a la papelera)',
              mc.abre(r, 'SK_FILE_BORRADO_PAPELERA_FMT') and not os.path.exists(DELETE) and
              'JaulaVictima' not in r and open(PDPR, 'rb').read() == _pdpr, r)
    finally:
        if os.path.exists(DLINK):
            os.rmdir(DLINK)
    TRASH = os.path.join(MINE, mc.PAPELERA, '20990101', mc.CAJON_BORRADOS, 'carpeta')
    os.makedirs(TRASH)
    TLINK = os.path.join(TRASH, 'enlace')
    check('fixture junction en papelera propia', mc.junction(TLINK, OUT))
    # PROPIA: con la marca que el servidor escribio a este agente en la copia de 'borrar' (sin marca no la
    # purga ningun agente, K4 del cierre de la 1.32.0); la de fuera ('JaulaVictimaDueno') sigue tras el enlace
    reales = mc.copias(MINE, 'borrar', 'CAJON_BORRADOS')
    check('fixture la copia de borrar tiene su marca', len(reales) == 1 and os.path.isfile(mc.marca_dueno(reales[0])),
          reales)
    if reales:
        mc.marca_como(reales[0], TRASH)
    try:
        r = srv.call('delphi_delete', {'path': TRASH, 'purge': True})
        check('purge no lee ni anuncia el dueno de fuera, y purga',
              mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(TRASH) and 'JaulaVictima' not in r, r)
    finally:
        if os.path.exists(TLINK):
            os.rmdir(TLINK)
    check('victima conserva nombres y bytes', sorted(os.listdir(OUT)) == sorted(FILES) and
          all(open(os.path.join(OUT, n), 'rb').read() == t for n, t in before.items()))
finally:
    srv.cierra()
    os.rmdir(LINK)
mc.borra(BASE)
check('BASE eliminada con su copia del exe', not os.path.exists(BASE), BASE)
mc.fin('jaula lectores guardas')
